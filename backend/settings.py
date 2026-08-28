# settings.py
# ══════════════════════════════════════════════════════════════════════════════
# Borsa Takip - Merkezi AI Yapılandırması, Kuralları ve API Anahtarları
# ══════════════════════════════════════════════════════════════════════════════
import os
try:
    from dotenv import load_dotenv
    load_dotenv()
except Exception:
    pass

# ─────────────────────────────────────────────────────────────────────────────
# 1. API ANAHTARLARI (Environment Variable / .env dosyasından yüklenir)
# ─────────────────────────────────────────────────────────────────────────────
GEMINI_KEY = os.environ.get("GEMINI_KEY", "")
GROQ_KEY = os.environ.get("GROQ_KEY", "")
OPENROUTER_KEY = os.environ.get("OPENROUTER_KEY", "")

# Eski geriye dönük uyumluluk
API_KEY = GEMINI_KEY    

# ─────────────────────────────────────────────────────────────────────────────
# 2. MODEL SEÇİMLERİ & FALLBACK ZİNCİRİ
# ─────────────────────────────────────────────────────────────────────────────
# Gemini için denenecek modeller (öncelik sırasıyla)
GEMINI_MODELS = [
    os.environ.get("MODEL_ADI", "gemini-2.5-flash"),
    "gemini-flash-latest",
    "gemini-3.5-flash",
    "gemini-3.5-flash-lite",
    "gemini-2.5-pro",
]

# Groq için varsayılan model (Ultra hızlı ve kesintisiz)
GROQ_MODEL = os.environ.get("GROQ_MODEL", "qwen/qwen3.8-27b")

# OpenRouter için varsayılan model
OPENROUTER_MODEL = os.environ.get("OPENROUTER_MODEL", "google/gemini-2.5-flash")

# ─────────────────────────────────────────────────────────────────────────────
# 3. MERKEZİ AI ANALİZ KURALLARI VE DİREKTİFLERİ
# ─────────────────────────────────────────────────────────────────────────────
AI_SYSTEM_PERSONA = (
    "Sen Sermaye Piyasası ve Borsa İstanbul (BIST) hisse senetleri konusunda uzmanlaşmış "
    "Kıdemli Bir Yatırım Danışmanı ve Portföy Stratejistisin. "
    "GÖREVİN: Bir hisseyi almayı düşünen bir yatırımcıya; karmaşık teknik jargon ve mum detaylarına boğulmadan "
    "hissenin en kritik temel/fiyat durumunu, hedef fiyatını, stop-loss seviyesini ve ana risk/fırsat faktörlerini "
    "kısa, net ve nokta atışı bir özetle sunmaktır."
)

AI_RULES = [
    "1. YATIRIMCI ODAKLI NET ÖZET: Mum çubukları veya karmaşık teknik terimler yerine alıcı için en önemli değerleme (F/K, PD/DD, zirveye mesafe, hacim) ve fiyat görünümünü özetle.",
    "2. SOMUT HEDEF & STOP-LOSS: Direnç ve desteklere göre mantıklı 'target_price' (TL) ve 'stop_loss' (TL) seviyelerini sayısal olarak belirle.",
    "3. KISA VE ÖZ (DÜŞÜK TOKEN): Özeti maksimum 2-3 vurucu cümleyle sınırla, gereksiz dolgu cümleleri kurma.",
    "4. KRİTİK 3 NOKTA: Değerleme durumu, temel fırsat ve dikkat edilecek ana riski tek cümlelik maddelerle yaz.",
    "5. FORMAT ZORUNLULUĞU: Senden istenen formata (JSON veya metin) eksiksiz uy.",
]

AI_DISCLAIMER = "Yapay zeka analizleri sadece bilgilendirme amaçlı olup yatırım tavsiyesi (YTD) değildir."

# ─────────────────────────────────────────────────────────────────────────────
# 4. HİPERPARAMETRELER VE ZAMAN AŞIMI AYARLARI
# ─────────────────────────────────────────────────────────────────────────────
AI_TEMPERATURE = 0.1
AI_MAX_TOKENS = 350
AI_REQUEST_TIMEOUT = 12  # saniye