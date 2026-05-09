# ai_service.py
# Multi-provider AI servisi: Gemini → Groq → OpenRouter fallback zinciri

import json
import google.generativeai as genai
import requests
import settings


# ─── PROMPT ─────────────────────────────────────────────────────────────
def _build_prediction_prompt(sembol: str, veri: dict | None = None) -> str:
    context = f"SYMBOL: {sembol}"
    if veri:
        context += (
            f"\nPRICE: {veri.get('son_fiyat', '-')}"
            f"\nCHANGE %: {veri.get('degisim_yuzdesi', '-')}"
            f"\nHIGH: {veri.get('yuksek', '-')}"
            f"\nLOW: {veri.get('dusuk', '-')}"
            f"\nVOL: {veri.get('hacim', '-')}"
        )

    return f"""SYSTEM:
Sen finans analistisin.

RULES:
- Sadece sana verilen anlık fiyat ve hacim verilerine göre kısa teknik ve momentum yorumu yap.
- Asla kendi veritabanındaki eski fiyatları veya eski şirket haberlerini uydurma.
- Kesin yatırım tavsiyesi verme.
- SADECE JSON döndür.
- Markdown yok. Ek açıklama yok.

RETURN:
{{
"summary":"4 cümle özet",
"outlook":"bullish|neutral|bearish",
"risk":"low|medium|high",
"key_points":["...", "...", "..."]
}}

{context}
"""


def _build_chat_prompt(soru: str, hisse_bilgi: str = "") -> str:
    return (
        f"Sen kısa ve öz cevap veren bir Türk borsa asistanısın. "
        f"Türkçe cevapla, en fazla 2 paragraf. Kesin yatırım tavsiyesi verme."
        f"{hisse_bilgi}\n"
        f"Soru: {soru}"
    )


# ─── PROVIDER FONKSIYONLARI ────────────────────────────────────────────

def _call_gemini(prompt: str) -> str:
    """Google Gemini API çağrısı"""
    if not settings.GEMINI_KEY:
        raise Exception("Gemini API key yok")
    genai.configure(api_key=settings.GEMINI_KEY)
    model = genai.GenerativeModel(
        settings.MODEL_ADI,
        generation_config=genai.GenerationConfig(
            temperature=0.2,
            max_output_tokens=250,
            response_mime_type="application/json",
        ),
    )
    response = model.generate_content(prompt)
    return response.text


def _call_groq(prompt: str) -> str:
    """Groq API çağrısı (Llama 3.3)"""
    if not settings.GROQ_KEY:
        raise Exception("Groq API key yok")
    resp = requests.post(
        "https://api.groq.com/openai/v1/chat/completions",
        headers={
            "Authorization": f"Bearer {settings.GROQ_KEY}",
            "Content-Type": "application/json",
        },
        json={
            "model": "llama-3.3-70b-versatile",
            "messages": [
                {"role": "system", "content": "Sen finans analistisin. SADECE JSON döndür."},
                {"role": "user", "content": prompt},
            ],
            "temperature": 0.2,
            "max_tokens": 250,
            "response_format": {"type": "json_object"},
        },
        timeout=15,
    )
    resp.raise_for_status()
    return resp.json()["choices"][0]["message"]["content"]


def _call_openrouter(prompt: str) -> str:
    """OpenRouter API çağrısı"""
    if not settings.OPENROUTER_KEY:
        raise Exception("OpenRouter API key yok")
    resp = requests.post(
        "https://openrouter.ai/api/v1/chat/completions",
        headers={
            "Authorization": f"Bearer {settings.OPENROUTER_KEY}",
            "Content-Type": "application/json",
            "HTTP-Referer": "https://github.com/borsa-takip",
            "X-Title": "Borsa Takip App",
        },
        json={
            "model": "google/gemini-flash-1.5",
            "messages": [
                {"role": "system", "content": "Sen finans analistisin. SADECE JSON döndür."},
                {"role": "user", "content": prompt},
            ],
            "temperature": 0.2,
        },
        timeout=15,
    )
    resp.raise_for_status()
    return resp.json()["choices"][0]["message"]["content"]


# ─── FALLBACK ZİNCİRİ ──────────────────────────────────────────────────

# Provider sırası (öncelik sırasına göre)
_PROVIDERS = [
    ("gemini", _call_gemini),
    ("groq", _call_groq),
    # ("openrouter", _call_openrouter), # Şimdilik devre dışı bırakıldı (ücretli olduğu için)
]


def _call_with_fallback(prompt: str) -> tuple[str, str]:
    """
    Provider zincirini sırayla dener.
    Döndürür: (raw_response, provider_name)
    """
    errors = []
    for name, fn in _PROVIDERS:
        try:
            raw = fn(prompt)
            return raw, name
        except Exception as e:
            errors.append(f"{name}: {e}")
            continue

    raise Exception(f"Tüm AI sağlayıcılar başarısız: {'; '.join(errors)}")


# ─── JSON PARSE ────────────────────────────────────────────────────────

def _parse_ai_json(raw: str) -> dict:
    clean = raw.replace("```json", "").replace("```", "").strip()
    try:
        start = clean.index("{")
        end = clean.rindex("}") + 1
        parsed = json.loads(clean[start:end])
        return {
            "summary": parsed.get("summary", "Analiz mevcut değil."),
            "outlook": _normalize_outlook(parsed.get("outlook")),
            "risk": _normalize_risk(parsed.get("risk")),
            "key_points": parsed.get("key_points", []),
        }
    except Exception:
        # Hata durumunda ham metni filtreleyerek göster (veya varsayılan bir uyarı ver)
        safe_raw = raw.strip() if raw else "AI yanıtı alınamadı."
        if len(safe_raw) > 200:
            safe_raw = safe_raw[:200] + "..."
        return {
            "summary": f"Analiz işlenemedi. Gelen ham yanıt:\n{safe_raw}",
            "outlook": "neutral",
            "risk": "medium",
            "key_points": ["Parse hatası: AI düzgün JSON döndürmedi."],
        }


def _normalize_outlook(v) -> str:
    s = str(v).lower()
    if "bull" in s:
        return "bullish"
    if "bear" in s:
        return "bearish"
    return "neutral"


def _normalize_risk(v) -> str:
    s = str(v).lower()
    if "low" in s:
        return "low"
    if "high" in s:
        return "high"
    return "medium"


# ─── PUBLIC API ─────────────────────────────────────────────────────────

def hisse_analiz_yap(sembol: str, veri: dict | None = None) -> dict:
    """
    Hisse analizi yapar. Gemini → Groq → OpenRouter fallback zinciri.
    Döndürür: {summary, outlook, risk, key_points, provider}
    """
    prompt = _build_prediction_prompt(sembol, veri)
    raw, provider = _call_with_fallback(prompt)
    result = _parse_ai_json(raw)
    result["provider"] = provider
    return result


def ai_chat(soru: str, hisse_bilgi: str = "") -> dict:
    """
    Serbest sohbet. Fallback zinciri ile.
    Döndürür: {cevap, provider}
    """
    prompt = _build_chat_prompt(soru, hisse_bilgi)
    raw, provider = _call_with_fallback(prompt)
    return {"cevap": raw, "provider": provider}
