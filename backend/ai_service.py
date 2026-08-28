# ai_service.py
# ══════════════════════════════════════════════════════════════════════════════
# Multi-Provider AI Servisi: Gemini → Groq → OpenRouter Fallback Zinciri
# Header'dan gelen özel key'leri önceliklendirir, yoksa settings.py default'larına döner.
# ══════════════════════════════════════════════════════════════════════════════

import json
import google.generativeai as genai
import requests
import settings


# ─── PROMPT OLUŞTURUCULAR ───────────────────────────────────────────────────

def _build_prediction_prompt(sembol: str, veri: dict | None = None) -> str:
    """Yatırımcı odaklı, düşük token tüketimli ve net hisse analiz promptu."""
    context_lines = [f"HISSE: {sembol}"]
    if veri:
        if veri.get("isim"):
            context_lines.append(f"Şirket: {veri.get('isim')}")
        if veri.get("son_fiyat"):
            context_lines.append(f"Fiyat: {veri.get('son_fiyat')} TL (Günlük Değişim: %{veri.get('degisim_yuzdesi', 0)})")
        if veri.get("dusuk") and veri.get("yuksek"):
            context_lines.append(f"Gün İçi: {veri.get('dusuk')} - {veri.get('yuksek')} TL")
        if veri.get("hafta_52_en_yuksek") and veri.get("hafta_52_en_dusuk"):
            context_lines.append(f"52H Zirve/Dip: {veri.get('hafta_52_en_dusuk')} - {veri.get('hafta_52_en_yuksek')} TL")
        if veri.get("fk_orani"):
            context_lines.append(f"F/K: {veri.get('fk_orani')} | PD/DD: {veri.get('pddd_orani')}")
        if veri.get("hacim"):
            context_lines.append(f"Hacim: {veri.get('hacim')}")
        if veri.get("sektor"):
            context_lines.append(f"Sektör: {veri.get('sektor')}")

        teknik = veri.get("teknik_analiz")
        if teknik and isinstance(teknik, dict):
            pivotlar = teknik.get("pivotlar") or {}
            mumlar = teknik.get("mum_formasyonlari") or []
            mum_str = ", ".join(mumlar) if mumlar else "Standart Seans Kapanışı"
            macd = teknik.get("macd") or {}
            macd_durum = macd.get("kesisim", "Nötr")
            context_lines.append(f"Teknik İndikatörler: RSI={teknik.get('rsi', 50)} | MACD={macd_durum} | Destek(S1)={pivotlar.get('s1_destek')} TL | Direnç(R1)={pivotlar.get('r1_direnc')} TL")
            context_lines.append(f"Son Seans Mum Yapısı: {mum_str}")

    context_text = "\n".join(context_lines)
    rules_text = "\n".join(settings.AI_RULES)

    return f"""SYSTEM:
{settings.AI_SYSTEM_PERSONA}

KURALLAR:
{rules_text}
- Son seans mum yapısını ve alıcı/satıcı gücünü hedef fiyat ile stop-loss seviyelerini belirlerken dikkate al.
- Kullanıcı özetinde teknik jargon (marubozu, doji vb.) kullanmak yerine piyasanın yönünü ('alıcılar güçlü', 'dipten tepki geldi' gibi) sade Türkçeyle açıkla.

CIKTI FORMATI (SADECE GECERLI JSON DONDUR):
{{
  "summary": "Alıcı için en kritik 2-3 cümlelik net yatırım özeti. Mum yapısını ve fiyat cazibesini sade Türkçeyle özetle.",
  "outlook": "bullish|neutral|bearish",
  "risk": "low|medium|high",
  "target_price": 0.0,
  "stop_loss": 0.0,
  "risk_reward_ratio": "1:X.X",
  "key_points": [
    "Değerleme ve Fiyat Seviyesi (F/K, PD/DD veya 52H Zirveye mesafe)",
    "Ana Büyüme & Fırsat Faktörü",
    "Dikkat Edilmesi Gereken Ana Risk"
  ]
}}

HISSE VERİLERİ:
{context_text}
"""


def _build_chat_prompt(soru: str, hisse_bilgi: str = "") -> str:
    """Zengin RAG bağlamıyla serbest AI asistan sohbet promptu."""
    rules_text = "\n".join(settings.AI_RULES)
    return f"""SYSTEM:
{settings.AI_SYSTEM_PERSONA}

KURALLAR:
{rules_text}
- Kullanıcının doğrudan sorduğu soruya odaklan.
- Gereksiz dolgu cümleleri kurma, sorulan konuyu net, anlaşılır ve doğrudan açıkla.
- Verilen finansal/teknik bilgileri soruyu cevaplarken gerekliyse referans al.

HİSSE & PİYASA VERİSİ:
{hisse_bilgi if hisse_bilgi else "Genel Borsa Sorgusu"}

KULLANICI SORUSU:
{soru}
"""


# ─── KEY ÇÖZÜCÜ ────────────────────────────────────────────────────────────

def _resolve_key(provider: str, keys: dict | str | None = None) -> str:
    """
    Verilen provider için aktif key'i döndürür.
    Öncelik: header'dan gelen key > settings.py'deki default key
    """
    if isinstance(keys, dict):
        header_key = keys.get(provider, "")
        if header_key:
            return header_key
    elif isinstance(keys, str) and keys.strip():
        return keys.strip()

    # Fallback: settings.py
    if provider == "gemini":
        return settings.GEMINI_KEY
    elif provider == "groq":
        return settings.GROQ_KEY
    elif provider == "openrouter":
        return settings.OPENROUTER_KEY
    return ""


# ─── PROVIDER ÇAĞRILARI ───────────────────────────────────────────────────

def _call_gemini(prompt: str, keys: dict | str | None = None) -> tuple[str, str]:
    """Google Gemini REST API çağrısı (Hızlı, 8s timeout, kota aşımında anında fallback)"""
    api_key = _resolve_key("gemini", keys)
    if not api_key:
        raise Exception("Gemini API key yok")

    models = settings.GEMINI_MODELS

    is_json = "CIKTI FORMATI" in prompt or "SADECE GECERLI JSON" in prompt
    last_err = None

    for m in models:
        try:
            url = f"https://generativelanguage.googleapis.com/v1beta/models/{m}:generateContent?key={api_key}"
            payload = {
                "contents": [{"parts": [{"text": prompt}]}],
                "generationConfig": {
                    "temperature": settings.AI_TEMPERATURE,
                    "maxOutputTokens": settings.AI_MAX_TOKENS,
                    "thinkingConfig": {"thinkingBudget": 0},
                },
            }
            if is_json:
                payload["generationConfig"]["responseMimeType"] = "application/json"

            resp = requests.post(url, json=payload, timeout=settings.AI_REQUEST_TIMEOUT)
            if resp.status_code == 200:
                data = resp.json()
                candidates = data.get("candidates", [])
                if candidates:
                    parts = candidates[0].get("content", {}).get("parts", [])
                    if parts and "text" in parts[0]:
                        return parts[0]["text"], "Aktif (Ücretsiz Kota)"
            elif resp.status_code == 429:
                raise Exception("Gemini günlük ücretsiz kota limiti (429) aşıldı.")
            else:
                last_err = Exception(f"Gemini {m} HTTP {resp.status_code}")
                continue
        except Exception as e:
            last_err = e
            if "429" in str(e) or "kota" in str(e).lower():
                raise e
            continue

    raise last_err or Exception("Gemini çağrısı başarısız oldu")


def _call_groq(prompt: str, keys: dict | str | None = None) -> tuple[str, str]:
    """Groq API çağrısı (Hızlı model fallback zinciri)"""
    api_key = _resolve_key("groq", keys)
    if not api_key:
        raise Exception("Groq API key yok")

    models = [
        settings.GROQ_MODEL,
        "qwen/qwen3.8-27b",
        "openai/gpt-oss-20b",
        "openai/gpt-oss-120b",
        "groq/compound",
    ]

    is_json = "CIKTI FORMATI" in prompt or "SADECE GECERLI JSON" in prompt
    token_limit = settings.AI_MAX_TOKENS if is_json else 600
    last_err = None

    for m in models:
        try:
            body = {
                "model": m,
                "messages": [
                    {"role": "system", "content": f"{settings.AI_SYSTEM_PERSONA}" + (" SADECE JSON döndür." if is_json else "")},
                    {"role": "user", "content": prompt},
                ],
                "temperature": settings.AI_TEMPERATURE,
                "max_tokens": token_limit,
            }
            if is_json:
                body["response_format"] = {"type": "json_object"}

            resp = requests.post(
                "https://api.groq.com/openai/v1/chat/completions",
                headers={
                    "Authorization": f"Bearer {api_key}",
                    "Content-Type": "application/json",
                },
                json=body,
                timeout=settings.AI_REQUEST_TIMEOUT,
            )
            if resp.status_code == 200:
                rem_req = resp.headers.get("x-ratelimit-remaining-requests")
                lim_req = resp.headers.get("x-ratelimit-limit-requests")
                if rem_req and lim_req:
                    quota_info = f"{rem_req} / {lim_req} istek"
                elif rem_req:
                    quota_info = f"{rem_req} istek kaldı"
                else:
                    quota_info = "Aktif (Yüksek Kota)"
                return resp.json()["choices"][0]["message"]["content"], quota_info
            else:
                last_err = Exception(f"Groq {m} HTTP {resp.status_code}: {resp.text}")
        except Exception as e:
            last_err = e
            continue

    raise last_err or Exception("Groq çağrısı başarısız oldu")


def _call_openrouter(prompt: str, keys: dict | None = None) -> tuple[str, str]:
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
            "model": settings.OPENROUTER_MODEL,
            "messages": [
                {"role": "system", "content": f"{settings.AI_SYSTEM_PERSONA} SADECE JSON döndür."},
                {"role": "user", "content": prompt},
            ],
            "temperature": settings.AI_TEMPERATURE,
        },
        timeout=settings.AI_REQUEST_TIMEOUT,
    )
    resp.raise_for_status()
    return resp.json()["choices"][0]["message"]["content"], "Aktif"


# ─── FALLBACK ZİNCİRİ ──────────────────────────────────────────────────────

_PROVIDER_NAMES = ["gemini", "groq", "openrouter"]
_PROVIDER_FNS = {
    "gemini": _call_gemini,
    "groq": _call_groq,
    "openrouter": _call_openrouter,
}


def _call_with_fallback(
    prompt: str,
    keys: dict | None = None,
    preferred_provider: str | None = None,
) -> tuple[str, str, str]:
    """
    Provider zincirini dener.
    Döndürür: (raw_response, provider_name, remaining_quota)
    """
    errors = []
    provider_order = list(_PROVIDER_NAMES)

    if preferred_provider and preferred_provider.lower() in _PROVIDER_NAMES:
        pref = preferred_provider.lower()
        provider_order.remove(pref)
        provider_order.insert(0, pref)

    providers_to_try = []
    for name in provider_order:
        resolved_key = _resolve_key(name, keys)
        if resolved_key:
            providers_to_try.append(name)

    if not providers_to_try:
        raise Exception(
            "Kullanılabilir AI sağlayıcı bulunamadı. "
            "Lütfen Ayarlar sayfasından API key giriniz veya sunucu ortam değişkenlerini kontrol ediniz."
        )

    for name in providers_to_try:
        fn = _PROVIDER_FNS[name]
        try:
            raw, quota = fn(prompt, keys)
            return raw, name, quota
        except Exception as e:
            errors.append(f"{name}: {e}")
            continue

    raise Exception(f"Tüm AI sağlayıcılar başarısız oldu: {'; '.join(errors)}")


# ─── JSON PARSE ────────────────────────────────────────────────────────────

def _clean_float(v) -> float:
    if v is None:
        return 0.0
    try:
        s = str(v).replace("TL", "").replace("₺", "").replace("%", "").strip()
        return round(float(s), 2)
    except Exception:
        return 0.0


def _parse_ai_json(raw: str) -> dict:
    """Yapay zekanın ürettiği JSON yanıtını ayrıştırır."""
    clean = raw.strip()
    if clean.startswith("```"):
        clean = clean.split("\n", 1)[-1]
        clean = clean.rsplit("```", 1)[0]
    clean = clean.strip()

    try:
        import re
        match = re.search(r"\{.*\}", clean, re.DOTALL)
        if match:
            clean = match.group(0)
        parsed = json.loads(clean)
        return {
            "summary": parsed.get("summary", "Analiz özeti oluşturuldu."),
            "outlook": _normalize_outlook(parsed.get("outlook")),
            "risk": _normalize_risk(parsed.get("risk")),
            "target_price": _clean_float(parsed.get("target_price")),
            "stop_loss": _clean_float(parsed.get("stop_loss")),
            "risk_reward_ratio": str(parsed.get("risk_reward_ratio", "")).strip(),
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
            "target_price": 0.0,
            "stop_loss": 0.0,
            "risk_reward_ratio": "",
            "key_points": ["Temel ve fiyat göstergeleri değerlendirildi."],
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


# ─── PUBLIC API ─────────────────────────────────────────────────────────────

def hisse_analiz_yap(
    sembol: str,
    veri: dict | None = None,
    keys: dict | None = None,
    preferred_provider: str | None = None,
) -> dict:
    """
    Hisse analizi yapar. Gemini → Groq → OpenRouter fallback zinciri.
    """
    prompt = _build_prediction_prompt(sembol, veri)
    raw, provider, quota = _call_with_fallback(prompt, keys, preferred_provider=preferred_provider)
    result = _parse_ai_json(raw)
    result["provider"] = provider
    result["remaining_quota"] = quota
    return result


def ai_chat(
    soru: str,
    hisse_bilgi: str = "",
    keys: dict | None = None,
    preferred_provider: str | None = None,
) -> dict:
    """
    Serbest sohbet. Fallback zinciri ile.
    """
    prompt = _build_chat_prompt(soru, hisse_bilgi)
    raw, provider, quota = _call_with_fallback(prompt, keys, preferred_provider=preferred_provider)
    return {"cevap": raw, "provider": provider, "remaining_quota": quota}
