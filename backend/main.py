"""
Borsa Takip - FastAPI Backend
Çalıştırmak için: uvicorn main:app --host 0.0.0.0 --port 8000 --reload
"""

from fastapi import FastAPI, HTTPException, Request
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
    """TradingView kullanarak tüm BIST hisselerini saniyesinde çeker (15s önbellekli)"""
    global TV_CACHE
    now = datetime.datetime.now()
    if TV_CACHE["data"] and TV_CACHE["time"]:
        if (now - TV_CACHE["time"]).total_seconds() < 15:
            return TV_CACHE["data"]
            
    url = "https://scanner.tradingview.com/turkey/scan"
    payload = {
        "columns": ["name", "description", "close", "change"],
        "filter": [{"left": "type", "operation": "equal", "right": "stock"}],
        "sort": {"sortBy": "change", "sortOrder": "desc"},
        "options": {"lang": "tr"}
    }
    headers = {
        "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
    }
    
    try:
        resp = requests.post(url, json=payload, headers=headers, timeout=8)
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
def _clean_num(val, default=0.0):
    import math
    try:
        if val is None or math.isnan(val) or math.isinf(val):
            return default
        return round(float(val), 2)
    except:
        return default

def hisse_verisi_getir(sembol: str, range_val: str = "1mo", interval_val: str = "1d"):
    """Yahoo Finance'den veri çek (NaN korumalı ve TradingView fallback'li)"""
    market_data = tum_market_verisini_getir()
    tv_info = market_data.get(sembol, {})

    try:
        ticker = yf.Ticker(sembol)
        history = ticker.history(period=range_val, interval=interval_val)

        if history.empty and range_val in ["1d", "5d", "7d"]:
            history = ticker.history(period="1mo", interval=interval_val)

        # NaN içeren satırları temizle
        if not history.empty and "Close" in history.columns:
            history = history.dropna(subset=["Close"])

        if history.empty:
            # Sadece TradingView verisi varsa temel veriyi dön
            if tv_info:
                return {
                    "sembol": sembol,
                    "isim": tv_info.get("isim", sembol.replace(".IS", "")),
                    "son_fiyat": _clean_num(tv_info.get("son_fiyat")),
                    "degisim_yuzdesi": _clean_num(tv_info.get("degisim_yuzdesi")),
                    "acilis": _clean_num(tv_info.get("son_fiyat")),
                    "yuksek": _clean_num(tv_info.get("son_fiyat")),
                    "dusuk": _clean_num(tv_info.get("son_fiyat")),
                    "hacim": 0,
                    "grafik_verileri": [],
                    "grafik_timestamps": []
                }
            return None

        # Son kapanış ve bir önceki kapanış
        last_close = _clean_num(history["Close"].iloc[-1])
        son_fiyat = _clean_num(tv_info.get("son_fiyat", last_close))
        if son_fiyat == 0.0:
            son_fiyat = last_close

        if len(history) > 1:
            prev_close = _clean_num(history["Close"].iloc[-2])
            if prev_close > 0:
                degisim_yuzdesi = _clean_num(((son_fiyat - prev_close) / prev_close) * 100)
            else:
                degisim_yuzdesi = _clean_num(tv_info.get("degisim_yuzdesi", 0.0))
        else:
            degisim_yuzdesi = _clean_num(tv_info.get("degisim_yuzdesi", 0.0))

        try:
            isim = ticker.info.get("longName") or tv_info.get("isim") or sembol.replace(".IS", "")
        except:
            isim = tv_info.get("isim") or sembol.replace(".IS", "")

        last_open = _clean_num(history["Open"].iloc[-1]) if "Open" in history.columns else son_fiyat
        last_high = _clean_num(history["High"].iloc[-1]) if "High" in history.columns else son_fiyat
        last_low = _clean_num(history["Low"].iloc[-1]) if "Low" in history.columns else son_fiyat
        last_vol = int(history["Volume"].iloc[-1]) if "Volume" in history.columns and not math.isnan(history["Volume"].iloc[-1]) else 0

        grafik_verileri = []
        grafik_timestamps = []
        tablo_verileri = []
        prev_fiyat = None

        for idx, row in history.iterrows():
            fiyat = _clean_num(row["Close"])
            if fiyat > 0:
                grafik_verileri.append({"tarih": str(idx), "fiyat": fiyat})
                ts = int(idx.timestamp())
                grafik_timestamps.append(ts)

                o = _clean_num(row["Open"]) if "Open" in history.columns else fiyat
                h = _clean_num(row["High"]) if "High" in history.columns else fiyat
                l = _clean_num(row["Low"]) if "Low" in history.columns else fiyat
                v = int(row["Volume"]) if "Volume" in history.columns and not math.isnan(row["Volume"]) else 0

                if prev_fiyat is not None and prev_fiyat > 0:
                    deg = _clean_num(((fiyat - prev_fiyat) / prev_fiyat) * 100)
                elif o > 0:
                    deg = _clean_num(((fiyat - o) / o) * 100)
                else:
                    deg = 0.0
                prev_fiyat = fiyat

                try:
                    dt = datetime.datetime.fromtimestamp(ts)
                    if range_val == "1d":
                        t_str = dt.strftime("%H:%M")
                    elif range_val in ["5d", "7d"]:
                        t_str = dt.strftime("%d.%m %H:%M")
                    else:
                        t_str = dt.strftime("%d.%m.%Y")
                except:
                    t_str = str(idx)

                tablo_verileri.append({
                    "tarih": t_str,
                    "timestamp": ts,
                    "fiyat": fiyat,
                    "acilis": o,
                    "yuksek": h,
                    "dusuk": l,
                    "hacim": v,
                    "degisim": deg
                })

        return {
            "sembol": sembol,
            "isim": isim,
            "son_fiyat": son_fiyat,
            "degisim_yuzdesi": degisim_yuzdesi,
            "acilis": last_open,
            "yuksek": last_high,
            "dusuk": last_low,
            "hacim": last_vol,
            "grafik_verileri": grafik_verileri,
            "grafik_timestamps": grafik_timestamps,
            "tablo_verileri": tablo_verileri
        }
    except Exception as e:
        print(f"Hisse Veri Hatası ({sembol}): {e}")
        if tv_info:
            return {
                "sembol": sembol,
                "isim": tv_info.get("isim", sembol.replace(".IS", "")),
                "son_fiyat": _clean_num(tv_info.get("son_fiyat")),
                "degisim_yuzdesi": _clean_num(tv_info.get("degisim_yuzdesi")),
                "acilis": _clean_num(tv_info.get("son_fiyat")),
                "yuksek": _clean_num(tv_info.get("son_fiyat")),
                "dusuk": _clean_num(tv_info.get("son_fiyat")),
                "hacim": 0,
                "grafik_verileri": [],
                "grafik_timestamps": [],
                "tablo_verileri": []
            }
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

# --- YARDIMCI: Header'dan key'leri ve seçili sağlayıcıyı çıkar ---

def _extract_keys(request: Request) -> tuple[dict, str]:
    """İstek header'larından API key'leri ve seçilen AI modelini çıkarır."""
    keys = {}
    gemini = request.headers.get("x-gemini-key", "")
    groq = request.headers.get("x-groq-key", "")
    openrouter = request.headers.get("x-openrouter-key", "")
    provider = request.headers.get("x-selected-provider", "") or request.headers.get("x-provider", "")
    if gemini:
        keys["gemini"] = gemini
    if groq:
        keys["groq"] = groq
    if openrouter:
        keys["openrouter"] = openrouter
    return keys, provider.lower().strip()

# --- YAPAY ZEKA TAHMİNİ (Multi-provider) ---

@app.get("/ai-prediction/{sembol}")
def ai_tahmini(sembol: str, request: Request, provider: str | None = None):
    """AI hisse analizi — Gemini → Groq → OpenRouter fallback"""
    sembol = sembol.upper()
    if not sembol.endswith(".IS"):
        sembol += ".IS"

    veri = hisse_verisi_getir(sembol)
    if not veri:
        raise HTTPException(status_code=404, detail=f"{sembol} bulunamadı")

    tarih = datetime.datetime.now().strftime('%Y-%m-%d %H:%M')
    keys, header_provider = _extract_keys(request)
    active_provider = provider or header_provider or None

    try:
        analiz = ai.hisse_analiz_yap(sembol, veri, keys=keys, preferred_provider=active_provider)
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
    provider: str | None = None

@app.post("/ai-chat")
def ai_sohbet(istek: AiChatIstek, request: Request):
    """Serbest soru — Gemini → Groq → OpenRouter fallback"""
    tarih = datetime.datetime.now().strftime('%Y-%m-%d %H:%M')
    keys, header_provider = _extract_keys(request)
    active_provider = istek.provider or header_provider or None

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
        result = ai.ai_chat(istek.soru, hisse_bilgi, keys=keys, preferred_provider=active_provider)
    except Exception as e:
        raise HTTPException(status_code=502, detail=f"AI hatası: {e}")

    return {
        **result,
        "sembol": istek.sembol.upper() if istek.sembol else None,
        "zaman": tarih
    }

