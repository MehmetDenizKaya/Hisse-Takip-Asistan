# indicators.py
# ══════════════════════════════════════════════════════════════════════════════
# BIST Kantitatif Teknik Analiz & Mum Formasyonları Hesaplama Motoru
# ══════════════════════════════════════════════════════════════════════════════

import math
import pandas as pd
import numpy as np


def _clean(val, default=0.0):
    if val is None or (isinstance(val, float) and (math.isnan(val) or math.isinf(val))):
        return default
    return round(float(val), 2)


def hesapla_rsi(closes: pd.Series, period: int = 14) -> float:
    """14 periyotluk RSI (Relative Strength Index) hesaplar."""
    if len(closes) < period + 1:
        return 50.0
    delta = closes.diff()
    gain = (delta.where(delta > 0, 0)).rolling(window=period).mean()
    loss = (-delta.where(delta < 0, 0)).rolling(window=period).mean()

    rs = gain / loss.replace(0, np.nan)
    rsi = 100 - (100 / (1 + rs))
    last_rsi = rsi.iloc[-1]
    if pd.isna(last_rsi):
        return 50.0
    return _clean(last_rsi, 50.0)


def hesapla_macd(closes: pd.Series, fast: int = 12, slow: int = 26, signal: int = 9) -> dict:
    """MACD Hattı, Sinyal Hattı ve Histogram hesaplar."""
    if len(closes) < slow + signal:
        return {"macd": 0.0, "signal": 0.0, "histogram": 0.0, "kesisim": "Nötr"}

    ema_fast = closes.ewm(span=fast, adjust=False).mean()
    ema_slow = closes.ewm(span=slow, adjust=False).mean()
    macd_line = ema_fast - ema_slow
    signal_line = macd_line.ewm(span=signal, adjust=False).mean()
    histogram = macd_line - signal_line

    m = _clean(macd_line.iloc[-1])
    s = _clean(signal_line.iloc[-1])
    h = _clean(histogram.iloc[-1])

    if h > 0 and (len(histogram) > 1 and histogram.iloc[-2] <= 0):
        kesisim = "Güçlü Boğa Kesişimi (Alım Sinyali)"
    elif h < 0 and (len(histogram) > 1 and histogram.iloc[-2] >= 0):
        kesisim = "Ayı Kesişimi (Satış Sinyali)"
    elif h > 0:
        kesisim = "Pozitif Momentum (Boğa Bölgesi)"
    else:
        kesisim = "Negatif Momentum (Ayı Bölgesi)"

    return {
        "macd": m,
        "signal": s,
        "histogram": h,
        "kesisim": kesisim,
    }


def hesapla_bollinger(closes: pd.Series, period: int = 20, num_std: float = 2.0) -> dict:
    """Bollinger Bantları (Üst, Orta, Alt) ve Bant Genişliği hesaplar."""
    if len(closes) < period:
        last = _clean(closes.iloc[-1]) if len(closes) > 0 else 0.0
        return {"ust": last, "orta": last, "alt": last, "bant_genisligi": 0.0, "durum": "Normal"}

    sma = closes.rolling(window=period).mean()
    std = closes.rolling(window=period).std()
    upper = sma + (std * num_std)
    lower = sma - (std * num_std)

    u = _clean(upper.iloc[-1])
    m = _clean(sma.iloc[-1])
    l = _clean(lower.iloc[-1])
    last_price = _clean(closes.iloc[-1])

    bandwidth = _clean(((u - l) / m) * 100) if m > 0 else 0.0

    if last_price >= u:
        durum = "Üst Bant Test Ediliyor (Aşırı Alım / Güçlü Trend)"
    elif last_price <= l:
        durum = "Alt Bant Test Ediliyor (Aşırı Satım / Tepki Bölgesi)"
    else:
        durum = "Bant İçi Normal Salınım"

    return {
        "ust": u,
        "orta": m,
        "alt": l,
        "bant_genisligi": bandwidth,
        "durum": durum,
    }


def hesapla_hareketli_ortalamalar(closes: pd.Series) -> dict:
    """SMA 20, SMA 50 ve SMA 200 hesaplar ve trend yönünü belirler."""
    last_price = _clean(closes.iloc[-1]) if len(closes) > 0 else 0.0
    sma20 = _clean(closes.rolling(window=20).mean().iloc[-1]) if len(closes) >= 20 else last_price
    sma50 = _clean(closes.rolling(window=50).mean().iloc[-1]) if len(closes) >= 50 else last_price
    sma200 = _clean(closes.rolling(window=200).mean().iloc[-1]) if len(closes) >= 200 else last_price

    # Trend skoru
    trend = "Nötr"
    if last_price > sma20 > sma50:
        trend = "Güçlü Yükseliş Trendi (Boğa)"
    elif last_price < sma20 < sma50:
        trend = "Düşüş Trendi (Ayı)"
    elif last_price > sma20:
        trend = "Kısa Vadeli Toparlanma"
    elif last_price < sma20:
        trend = "Kısa Vadeli Düzeltme"

    return {
        "sma20": sma20,
        "sma50": sma50,
        "sma200": sma200,
        "trend": trend,
    }


def tespit_et_mum_formasyonlari(df: pd.DataFrame) -> list[str]:
    """
    Son 1-3 mum çubuğunu analiz ederek mum formasyonlarını tespit eder.
    df kolonları: Open, High, Low, Close, Volume
    """
    if len(df) < 3 or "Open" not in df.columns or "Close" not in df.columns:
        return ["Veri yetersizliğinden ötürü standart mum formasyonu izleniyor."]

    son_mum = df.iloc[-1]
    onceki_mum = df.iloc[-2]
    ilk_mum = df.iloc[-3]

    open1, high1, low1, close1 = son_mum["Open"], son_mum["High"], son_mum["Low"], son_mum["Close"]
    open2, high2, low2, close2 = onceki_mum["Open"], onceki_mum["High"], onceki_mum["Low"], onceki_mum["Close"]

    body1 = abs(close1 - open1)
    range1 = high1 - low1 if (high1 - low1) > 0 else 0.0001
    body2 = abs(close2 - open2)
    range2 = high2 - low2 if (high2 - low2) > 0 else 0.0001

    is_green1 = close1 >= open1
    is_green2 = close2 >= open2

    upper_shadow1 = high1 - max(open1, close1)
    lower_shadow1 = min(open1, close1) - low1

    formasyonlar = []

    # 1. Doji (Gövde toplam aralığın %10'undan küçükse)
    if (body1 / range1) <= 0.10:
        if lower_shadow1 > (range1 * 0.6):
            formasyonlar.append("Yusufçuk Doji (Dragonfly Doji - Güçlü Dip Dönüş Sinyali)")
        elif upper_shadow1 > (range1 * 0.6):
            formasyonlar.append("Mezar Taşı Doji (Gravestone Doji - Tepe Dönüş Riski)")
        else:
            formasyonlar.append("Klasik Doji (Piyasada Kararsızlık / Yön Arayışı)")

    # 2. Çekiç (Hammer) ve Kayan Yıldız (Shooting Star)
    elif lower_shadow1 >= (2.0 * body1) and upper_shadow1 <= (0.2 * body1):
        if not is_green2:
            formasyonlar.append("Çekiç (Hammer - Düşüş Sonrası Güçlü Alım Tepkisi)")
        else:
            formasyonlar.append("Asılı Adam (Hanging Man - Tepe Bölgesinde Zayıflama)")

    elif upper_shadow1 >= (2.0 * body1) and lower_shadow1 <= (0.2 * body1):
        if is_green2:
            formasyonlar.append("Kayan Yıldız (Shooting Star - Tepeden Sert Satış Baskısı)")
        else:
            formasyonlar.append("Ters Çekiç (Inverted Hammer - Dipte Alıcıların Güçlenmesi)")

    # 3. Yutan Boğa (Bullish Engulfing) & Yutan Ayı (Bearish Engulfing)
    if not is_green2 and is_green1 and (open1 <= close2) and (close1 >= open2) and (body1 > body2):
        formasyonlar.append("Yutan Boğa (Bullish Engulfing - Ayıları Yutan Sert Alıcı Dalgası)")
    elif is_green2 and not is_green1 and (open1 >= close2) and (close1 <= open2) and (body1 > body2):
        formasyonlar.append("Yutan Ayı (Bearish Engulfing - Boğaları Yutan Sert Satış Dalgası)")

    # 4. Marubozu (Gölgesiz devasa mum)
    if (body1 / range1) >= 0.85:
        if is_green1:
            formasyonlar.append("Boğa Marubozu (Kesintisiz Alıcı Baskısı ve Güçlü İvme)")
        else:
            formasyonlar.append("Ayı Marubozu (Kesintisiz Satıcı Hakimiyeti)")

    if not formasyonlar:
        if is_green1:
            formasyonlar.append("Pozitif Yeşil Mum (Alıcıların Kontrolünde Seans)")
        else:
            formasyonlar.append("Negatif Kırmızı Mum (Satıcıların Kontrolünde Seans)")

    return formasyonlar


def hesapla_pivot_ve_seviyeler(high: float, low: float, close: float) -> dict:
    """Klasik Pivot Noktası, Destek (S1, S2, S3) ve Direnç (R1, R2, R3) hesaplar."""
    if high <= 0 or low <= 0 or close <= 0:
        return {}

    pivot = (high + low + close) / 3.0
    r1 = (2.0 * pivot) - low
    s1 = (2.0 * pivot) - high
    r2 = pivot + (high - low)
    s2 = pivot - (high - low)
    r3 = high + 2.0 * (pivot - low)
    s3 = low - 2.0 * (high - pivot)

    return {
        "pivot": _clean(pivot),
        "r1_direnc": _clean(r1),
        "r2_direnc": _clean(r2),
        "r3_direnc": _clean(r3),
        "s1_destek": _clean(s1),
        "s2_destek": _clean(s2),
        "s3_destek": _clean(s3),
    }


def full_teknik_analiz_yap(history: pd.DataFrame, son_fiyat: float | None = None) -> dict:
    """
    Tüm göstergeleri tek bir nesnede toplayıp RAG sistemine beslenecek zengin veri üretir.
    """
    if history is None or history.empty:
        return {
            "rsi": 50.0,
            "macd": {"macd": 0.0, "signal": 0.0, "histogram": 0.0, "kesisim": "Nötr"},
            "bollinger": {"ust": 0.0, "orta": 0.0, "alt": 0.0, "bant_genisligi": 0.0, "durum": "Nötr"},
            "hareketli_ortalamalar": {"sma20": 0.0, "sma50": 0.0, "sma200": 0.0, "trend": "Nötr"},
            "mum_formasyonlari": ["Veri bekleniyor..."],
            "pivotlar": {},
        }

    closes = history["Close"].dropna()
    last_p = son_fiyat or (_clean(closes.iloc[-1]) if len(closes) > 0 else 0.0)

    # İndikatörler
    rsi_val = hesapla_rsi(closes, period=14)
    macd_res = hesapla_macd(closes)
    bollinger_res = hesapla_bollinger(closes)
    sma_res = hesapla_hareketli_ortalamalar(closes)
    mum_res = tespit_et_mum_formasyonlari(history)

    # Pivotlar (Son günün High, Low, Close üzerinden)
    h_val = _clean(history["High"].max()) if "High" in history.columns else last_p
    l_val = _clean(history["Low"].min()) if "Low" in history.columns else last_p
    c_val = last_p
    pivot_res = hesapla_pivot_ve_seviyeler(h_val, l_val, c_val)

    return {
        "son_fiyat": last_p,
        "rsi": rsi_val,
        "macd": macd_res,
        "bollinger": bollinger_res,
        "hareketli_ortalamalar": sma_res,
        "mum_formasyonlari": mum_res,
        "pivotlar": pivot_res,
    }
