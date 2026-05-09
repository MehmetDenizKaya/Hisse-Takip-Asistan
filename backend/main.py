"""
Borsa Takip - FastAPI Backend
Çalıştırmak için: uvicorn main:app --host 0.0.0.0 --port 8000 --reload
"""

from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel
import requests
import yfinance as yf
import json
import os
import datetime
import ai_service as ai

app = FastAPI(title="Borsa Takip API", version="1.0.0")

# Flutter uygulamasının bağlanabilmesi için CORS izni
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

# --- Portföy Veri Depolama (Basit JSON dosyası) ---
PORTFOLIO_FILE = "portfolio.json"

def portfolio_oku():
    if not os.path.exists(PORTFOLIO_FILE):
        return []
    try:
        with open(PORTFOLIO_FILE, "r", encoding="utf-8") as f:
            data = json.load(f)
            # Otomatik .IS ekleme ve sembol temizleme
            if isinstance(data, list):
                for item in data:
                    if isinstance(item, dict) and "sembol" in item:
                        s = item["sembol"].upper().strip()
                        if not s.endswith(".IS"):
                            item["sembol"] = s + ".IS"
            return data
    except:
        return []

def portfolio_yaz(data):
    with open(PORTFOLIO_FILE, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)

# --- Modeller ---
class HisseEkle(BaseModel):
    sembol: str       # Örn: "SAHOL.IS"
    adet: float
    maliyet: float    # Hisse başı alış fiyatı (TL)
    isim: str = ""    # İsteğe bağlı: "Sabancı Holding"

class HisseSil(BaseModel):
    sembol: str

# --- TradingView Scanner ---
TV_CACHE = {"data": None, "time": None}

def tum_market_verisini_getir():
    """TradingView kullanarak tüm BIST hisselerini saniyesinde çeker"""
    global TV_CACHE
    now = datetime.datetime.now()
    if TV_CACHE["data"] and TV_CACHE["time"]:
        if (now - TV_CACHE["time"]).total_seconds() < 2:
            return TV_CACHE["data"]
            
    url = "https://scanner.tradingview.com/turkey/scan"
    payload = {
        "columns": ["name", "description", "close", "change"],
        "filter": [{"left": "type", "operation": "equal", "right": "stock"}],
        "sort": {"sortBy": "change", "sortOrder": "desc"},
        "options": {"lang": "tr"}
    }
    
    try:
        resp = requests.post(url, json=payload, timeout=10)
        data = resp.json().get("data", [])
        sonuc = {}
        for item in data:
            d = item.get("d", [])
            if len(d) >= 4:
                sembol = d[0] + ".IS"
                isim = d[1]
                fiyat = float(d[2]) if d[2] is not None else 0.0
                degisim = float(d[3]) if d[3] is not None else 0.0
                
                sonuc[sembol] = {
                    "sembol": sembol,
                    "isim": isim,
                    "son_fiyat": round(fiyat, 2),
                    "degisim_yuzdesi": round(degisim, 2)
                }
                
        TV_CACHE["data"] = sonuc
        TV_CACHE["time"] = now
        return sonuc
    except Exception as e:
        print("TradingView Hatası:", e)
        return TV_CACHE["data"] or {}

# --- Yardımcı Fonksiyon (Detay ve Grafik İçin YFinance) ---
def hisse_verisi_getir(sembol: str, range_val: str = "1mo", interval_val: str = "1d"):
    """Yahoo Finance'den veri çek (hata payını minimize eder)"""
    try:
        # Ticker objesi oluştur but info'yu hemen çağırma (yavaş ve riskli)
        ticker = yf.Ticker(sembol)
        # Belirtilen aralık ve frekansta veri çek
        history = ticker.history(period=range_val, interval=interval_val)

        if history.empty and range_val == "1d":
            # Haftasonu veya tatil günlerinde yfinance 1d için boş dönebiliyor.
            history = ticker.history(period="5d", interval=interval_val)
            if not history.empty:
                # Sadece son işlem gününün verilerini al
                son_gun = history.index[-1].date()
                history = history[history.index.date == son_gun]

        if history.empty:
            return None

        # Son kapanış ve bir önceki kapanış
        son_fiyat = round(history["Close"].iloc[-1], 2)
        if len(history) > 1:
            onceki_kapanis = history["Close"].iloc[-2]
            degisim_yuzdesi = round(((son_fiyat - onceki_kapanis) / onceki_kapanis) * 100, 2)
        else:
            degisim_yuzdesi = 0.0

        # longName bazen hata veriyor, try-except içinde alalım
        try:
            isim = ticker.info.get("longName", sembol.replace(".IS", ""))
        except:
            isim = sembol.replace(".IS", "")

        return {
            "sembol": sembol,
            "isim": isim,
            "son_fiyat": son_fiyat,
            "degisim_yuzdesi": degisim_yuzdesi,
            "acilis": round(history["Open"].iloc[-1], 2),
            "yuksek": round(history["High"].iloc[-1], 2),
            "dusuk": round(history["Low"].iloc[-1], 2),
            "hacim": int(history["Volume"].iloc[-1]) if "Volume" in history.columns else 0,
            "grafik_verileri": [
                {"tarih": str(idx), "fiyat": round(row["Close"], 2)}
                for idx, row in history.iterrows()
            ],
            "grafik_timestamps": [
                int(idx.timestamp())
                for idx, row in history.iterrows()
            ]
        }
    except Exception as e:
        print(f"Hisse Veri Hatası ({sembol}): {e}")
        return None

# ==================== ENDPOINTS ====================

@app.get("/")
def root():
    return {"durum": "Borsa Takip API çalışıyor ✅", "zaman": str(datetime.datetime.now())}

# --- PORTFÖY ---

@app.get("/portfolio")
def portfolio_listele():
    """Portföydeki tüm hisseleri anlık fiyatlarıyla listele"""
    portfoy = portfolio_oku()
    sonuc = []
    toplam_deger = 0
    toplam_maliyet = 0
    
    market_data = tum_market_verisini_getir()

    for hisse in portfoy:
        sembol = hisse["sembol"]
        veri = market_data.get(sembol)
        
        # Eğer TradingView'da bulamazsak yfinance fallback at
        if not veri:
            veri = hisse_verisi_getir(sembol)
            
        if veri:
            anlık_deger = veri["son_fiyat"] * hisse["adet"]
            maliyet_toplam = hisse["maliyet"] * hisse["adet"]
            kar_zarar = anlık_deger - maliyet_toplam
            kar_zarar_yuzde = round((kar_zarar / maliyet_toplam) * 100, 2) if maliyet_toplam > 0 else 0

            toplam_deger += anlık_deger
            toplam_maliyet += maliyet_toplam

            sonuc.append({
                **hisse,
                "son_fiyat": veri["son_fiyat"],
                "degisim_yuzdesi": veri["degisim_yuzdesi"],
                "anlık_deger": round(anlık_deger, 2),
                "kar_zarar": round(kar_zarar, 2),
                "kar_zarar_yuzde": kar_zarar_yuzde,
                "isim": veri["isim"],
            })

    return {
        "hisseler": sonuc,
        "toplam_deger": round(toplam_deger, 2),
        "toplam_maliyet": round(toplam_maliyet, 2),
        "toplam_kar_zarar": round(toplam_deger - toplam_maliyet, 2),
        "toplam_kar_zarar_yuzde": round(((toplam_deger - toplam_maliyet) / toplam_maliyet * 100), 2) if toplam_maliyet > 0 else 0
    }

@app.post("/portfolio/ekle")
def portfolio_hisse_ekle(hisse: HisseEkle):
    """Portföye yeni hisse ekle"""
    sembol = hisse.sembol.upper().strip()
    if not sembol.endswith(".IS"):
        sembol += ".IS"
    
    portfoy = portfolio_oku()
    # Aynı sembol varsa güncelle
    for p in portfoy:
        if p["sembol"] == sembol:
            p["adet"] = hisse.adet
            p["maliyet"] = hisse.maliyet
            portfolio_yaz(portfoy)
            return {"durum": "güncellendi", "sembol": sembol}

    portfoy.append({
        "sembol": sembol,
        "adet": hisse.adet,
        "maliyet": hisse.maliyet,
        "isim": hisse.isim,
    })
    portfolio_yaz(portfoy)
    return {"durum": "eklendi", "sembol": sembol}

@app.delete("/portfolio/sil")
def portfolio_hisse_sil(hisse: HisseSil):
    """Portföyden hisse sil"""
    portfoy = portfolio_oku()
    yeni = [p for p in portfoy if p["sembol"] != hisse.sembol.upper()]
    if len(yeni) == len(portfoy):
        raise HTTPException(status_code=404, detail="Hisse bulunamadı")
    portfolio_yaz(yeni)
    return {"durum": "silindi", "sembol": hisse.sembol.upper()}

# --- BIST HİSSE LİSTESİ (bist_hisseler.json dosyasından yüklenir) ---

def _bist_listesi_yukle():
    json_dosya = os.path.join(os.path.dirname(__file__), "bist_hisseler.json")
    try:
        with open(json_dosya, "r", encoding="utf-8") as f:
            data = json.load(f)
            return [h["sembol"] for h in data]
    except Exception:
        # Fallback: dosya yoksa temel liste
        return [
            "THYAO.IS", "SAHOL.IS", "ASELS.IS", "BIMAS.IS", "EREGL.IS",
            "GARAN.IS", "ISCTR.IS", "KCHOL.IS", "TCELL.IS", "AKBNK.IS",
        ]

BIST_HISSELER = _bist_listesi_yukle()

# --- PİYASA ---

@app.get("/market")
def piyasa_listele():
    """Tüm BIST hisselerinin anlık listesi (TradingView üzerinden)"""
    market_data = tum_market_verisini_getir()
    
    sonuc = list(market_data.values())
    return {"hisseler": sonuc, "adet": len(sonuc)}

@app.get("/market/search")
def piyasa_ara(q: str = ""):
    """Hisse arama — yazılan harflere göre en yakın 10 hisse döner (ANINDA, fiyat çekmez)"""
    if not q.strip():
        return {"sonuclar": []}
    
    q = q.upper().strip()
    sonuclar = []
    for sembol in BIST_HISSELER:
        kisa = sembol.replace(".IS", "")
        if kisa.startswith(q) or q in kisa:
            sonuclar.append({
                "sembol": sembol,
                "kisa": kisa,
            })
        if len(sonuclar) >= 10:
            break
    
    return {"sonuclar": sonuclar}

@app.get("/market/top-gainers")
def en_cok_kazandiranlar():
    """Günlük en çok yükselen 20 hisse"""
    market_data = tum_market_verisini_getir()
    
    tum_veriler = list(market_data.values())
    # Sadece belli bir hacmi/fiyatı olan geçerli hisseleri alalım
    tum_veriler = [v for v in tum_veriler if v["son_fiyat"] > 0]
    
    # Değişim yüzdesine göre sırala (en yüksek önce)
    tum_veriler.sort(key=lambda x: x["degisim_yuzdesi"], reverse=True)
    return {"hisseler": tum_veriler[:20]}

# --- HİSSE DETAY ---

@app.get("/stock/{sembol}")
def hisse_detay(sembol: str, range: str = "1mo", interval: str = "1d"):
    """Belirli bir hissenin detayını ve grafik verisini getir"""
    sembol = sembol.upper()
    if not sembol.endswith(".IS"):
        sembol += ".IS"

    veri = hisse_verisi_getir(sembol, range_val=range, interval_val=interval)
    if not veri:
        raise HTTPException(status_code=404, detail=f"{sembol} bulunamadı veya veri çekilemedi")
    return veri

# --- YAPAY ZEKA TAHMİNİ (Multi-provider) ---

@app.get("/ai-prediction/{sembol}")
def ai_tahmini(sembol: str):
    """AI hisse analizi — Gemini → Groq → OpenRouter fallback"""
    sembol = sembol.upper()
    if not sembol.endswith(".IS"):
        sembol += ".IS"

    veri = hisse_verisi_getir(sembol)
    if not veri:
        raise HTTPException(status_code=404, detail=f"{sembol} bulunamadı")

    tarih = datetime.datetime.now().strftime('%Y-%m-%d %H:%M')

    try:
        analiz = ai.hisse_analiz_yap(sembol, veri)
    except Exception as e:
        raise HTTPException(status_code=502, detail=f"AI hatası: {e}")

    return {
        "sembol": sembol,
        "isim": veri["isim"],
        "son_fiyat": veri["son_fiyat"],
        **analiz,
        "olusturulma_zamani": tarih
    }

# --- AI CHAT (Multi-provider) ---

class AiChatIstek(BaseModel):
    soru: str
    sembol: str = ""

@app.post("/ai-chat")
def ai_sohbet(istek: AiChatIstek):
    """Serbest soru — Gemini → Groq → OpenRouter fallback"""
    tarih = datetime.datetime.now().strftime('%Y-%m-%d %H:%M')

    hisse_bilgi = ""
    if istek.sembol.strip():
        sembol = istek.sembol.upper()
        if not sembol.endswith(".IS"):
            sembol += ".IS"
        veri = hisse_verisi_getir(sembol)
        if veri:
            hisse_bilgi = (
                f"\nHisse: {veri['isim']} ({sembol})"
                f" | Fiyat: {veri['son_fiyat']} TL"
                f" | Değişim: %{veri['degisim_yuzdesi']}"
            )

    try:
        result = ai.ai_chat(istek.soru, hisse_bilgi)
    except Exception as e:
        raise HTTPException(status_code=502, detail=f"AI hatası: {e}")

    return {
        **result,
        "sembol": istek.sembol.upper() if istek.sembol else None,
        "zaman": tarih
    }

