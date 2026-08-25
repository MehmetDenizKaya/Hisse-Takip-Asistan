# settings.py
# Tüm AI sağlayıcıların API anahtarları burada tutulur.
# Environment variable veya .env dosyasından okunabilir.
import os

GEMINI_KEY = os.environ.get("GEMINI_KEY", "")
GROQ_KEY = os.environ.get("GROQ_KEY", "")           # https://console.groq.com/keys
OPENROUTER_KEY = os.environ.get("OPENROUTER_KEY", "")     # https://openrouter.ai/keys

MODEL_ADI = os.environ.get("MODEL_ADI", "gemini-3.5-flash")

# Eski uyumluluk
API_KEY = GEMINI_KEY