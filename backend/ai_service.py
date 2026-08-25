# ai_service.py
# Multi-provider AI servisi: Gemini → Groq → OpenRouter fallback zinciri
# Header'dan gelen key'ler varsa onları kullanır, yoksa settings.py'deki default'lara döner.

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


# ─── KEY ÇÖZÜCÜ ────────────────────────────────────────────────────────

def _resolve_key(provider: str, keys: dict | None = None) -> str:
    """
    Verilen provider için aktif key'i döndürür.
    Öncelik: header'dan gelen key > settings.py'deki default key
    """
    if keys:
        header_key = keys.get(provider, "")
        if header_key:
            return header_key

    # Fallback: settings.py
    if provider == "gemini":
        return settings.GEMINI_KEY
    elif provider == "groq":
        return settings.GROQ_KEY
    elif provider == "openrouter":
        return settings.OPENROUTER_KEY
    return ""


# ─── PROVIDER FONKSIYONLARI ────────────────────────────────────────────

def _call_gemini(prompt: str, keys: dict | None = None) -> str:
    """Google Gemini API çağrısı (model fallback desteği ile)"""
    api_key = _resolve_key("gemini", keys)
    if not api_key:
        raise Exception("Gemini API key yok")
    genai.configure(api_key=api_key)
    
    models_to_try = [
        settings.MODEL_ADI,
        "gemini-3.5-flash-lite",
        "gemini-3.5-flash",
        "gemini-flash-latest",
    ]
    # Tekrarları kaldır ama sırayı koru
    unique_models = list(dict.fromkeys(models_to_try))
    
    last_err = None
    for m in unique_models:
        try:
            model = genai.GenerativeModel(
                m,
                generation_config=genai.GenerationConfig(
                    temperature=0.2,
                ),
            )
            response = model.generate_content(prompt)
            if response.text and len(response.text.strip()) > 10:
                return response.text
        except Exception as e:
            last_err = e
            continue
            
    raise last_err or Exception("Gemini çağrısı başarısız oldu")


def _call_groq(prompt: str, keys: dict | None = None) -> str:
    """Groq API çağrısı (Llama 3.3)"""
    api_key = _resolve_key("groq", keys)
    if not api_key:
        raise Exception("Groq API key yok")
    resp = requests.post(
        "https://api.groq.com/openai/v1/chat/completions",
        headers={
            "Authorization": f"Bearer {api_key}",
            "Content-Type": "application/json",
        },
        json={
            "model": "llama-3.3-70b-versatile",
            "messages": [
                {"role": "system", "content": "Sen finans analistisin. SADECE JSON döndür."},
                {"role": "user", "content": prompt},
            ],
            "temperature": 0.2,
            "max_tokens": 500,
            "response_format": {"type": "json_object"},
        },
        timeout=15,
    )
    resp.raise_for_status()
    return resp.json()["choices"][0]["message"]["content"]


def _call_openrouter(prompt: str, keys: dict | None = None) -> str:
    """OpenRouter API çağrısı"""
    api_key = _resolve_key("openrouter", keys)
    if not api_key:
        raise Exception("OpenRouter API key yok")
    resp = requests.post(
        "https://openrouter.ai/api/v1/chat/completions",
        headers={
            "Authorization": f"Bearer {api_key}",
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
_PROVIDER_NAMES = ["gemini", "groq", "openrouter"]
_PROVIDER_FNS = {
    "gemini": _call_gemini,
    "groq": _call_groq,
    "openrouter": _call_openrouter,
}


def _call_with_fallback(prompt: str, keys: dict | None = None, preferred_provider: str | None = None) -> tuple[str, str]:
    """
    Provider zincirini dener.
    Eğer preferred_provider belirtilmişse ve 'auto' değilse onu ilk sıraya alır.
    Sadece key'i olan (kullanıcı veya settings.py) provider'ları dener.
    Döndürür: (raw_response, provider_name)
    """
    errors = []

    # Öncelik sırasını ayarla
    provider_order = list(_PROVIDER_NAMES)
    if preferred_provider and preferred_provider.lower() in _PROVIDER_NAMES:
        pref = preferred_provider.lower()
        provider_order.remove(pref)
        provider_order.insert(0, pref)

    # Hangi provider'ları deneyeceğimizi belirle
    providers_to_try = []
    for name in provider_order:
        resolved_key = _resolve_key(name, keys)
        if resolved_key:
            providers_to_try.append(name)

    if not providers_to_try:
        raise Exception("Kullanılabilir AI sağlayıcı yok. API key giriniz veya sunucu ayarlarını kontrol ediniz.")

    for name in providers_to_try:
        fn = _PROVIDER_FNS[name]
        try:
            raw = fn(prompt, keys)
            return raw, name
        except Exception as e:
            errors.append(f"{name}: {e}")
            continue

    raise Exception(f"Tüm AI sağlayıcılar başarısız: {'; '.join(errors)}")


# ─── JSON PARSE ────────────────────────────────────────────────────────

def _parse_ai_json(raw: str) -> dict:
    import re
    clean = raw.replace("```json", "").replace("```", "").strip()
    try:
        # JSON bloğunu bul
        match = re.search(r"\{.*\}", clean, re.DOTALL)
        if match:
            clean = match.group(0)
        parsed = json.loads(clean)
        return {
            "summary": parsed.get("summary", "Analiz mevcut değil."),
            "outlook": _normalize_outlook(parsed.get("outlook")),
            "risk": _normalize_risk(parsed.get("risk")),
            "key_points": parsed.get("key_points", []),
        }
    except Exception:
        safe_raw = raw.strip() if raw else "AI yanıtı alınamadı."
        if len(safe_raw) > 300:
            safe_raw = safe_raw[:300] + "..."
        return {
            "summary": safe_raw,
            "outlook": "neutral",
            "risk": "medium",
            "key_points": ["Detaylı teknik analiz özetlendi."],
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

def hisse_analiz_yap(sembol: str, veri: dict | None = None, keys: dict | None = None, preferred_provider: str | None = None) -> dict:
    """
    Hisse analizi yapar. Gemini → Groq → OpenRouter fallback zinciri.
    keys: header'dan gelen opsiyonel API key'leri {"gemini": "...", "groq": "...", "openrouter": "..."}
    preferred_provider: öncelikli çalıştırılması istenen model ("gemini", "groq", "openrouter", "auto")
    Döndürür: {summary, outlook, risk, key_points, provider}
    """
    prompt = _build_prediction_prompt(sembol, veri)
    raw, provider = _call_with_fallback(prompt, keys, preferred_provider=preferred_provider)
    result = _parse_ai_json(raw)
    result["provider"] = provider
    return result


def ai_chat(soru: str, hisse_bilgi: str = "", keys: dict | None = None, preferred_provider: str | None = None) -> dict:
    """
    Serbest sohbet. Fallback zinciri ile.
    keys: header'dan gelen opsiyonel API key'leri
    preferred_provider: öncelikli çalıştırılması istenen model
    Döndürür: {cevap, provider}
    """
    prompt = _build_chat_prompt(soru, hisse_bilgi)
    raw, provider = _call_with_fallback(prompt, keys, preferred_provider=preferred_provider)
    return {"cevap": raw, "provider": provider}
