# 📈 Borsa Takip

BIST (Borsa İstanbul) hisselerini anlık takip edebileceğiniz, kişisel portföyünüzü yönetebileceğiniz ve **Çoklu Yapay Zeka Desteği (Gemini, Groq Llama 3.3, OpenRouter)** ile hisse analizi ve serbest sohbet yapabileceğiniz modern bir borsa takip uygulamasıdır.

## 🚀 Özellikler

- **Portföy Yönetimi** — Hisse ekle, maliyet/adet güncelle, sil ve anlık kâr/zarar durumunu net olarak takip et.
- **Çoklu AI Destekli Analiz & Sohbet** — Google Gemini, Groq (Llama 3.3) ve OpenRouter entegrasyonu ile akıllı hisse tahminleri, momentum analizleri ve soru-cevap.
- **Hisse Detay & Grafik** — İnteraktif zaman aralığı (1G, 7G, 1A, 6A, 1Y), net fiyat grafiği, Açılış/En Yüksek/En Düşük metrik kartları.
- **Detaylı Veri Tablosu** — Seçilen zaman aralığındaki tüm fiyat hareketlerini (Tarih, Fiyat, Değişim %, Hacim) içeren kronolojik veri tablosu.
- **Piyasa Ekranı & Tarama** — 600+ BIST hissesi, En Çok Kazandıranlar, En Çok Kaybettirenler ve anlık arama.
- **Akıllı Fallback Mimarisi** — Backend kapalı olsa dahi uygulama doğrudan TradingView Scanner API'sine bağlanarak kesintisiz veri sunar.

## 🛠️ Teknolojiler

- **Mobil:** Flutter (Dart)
- **Backend:** FastAPI (Python) & Uvicorn
- **Veri Kaynakları:** TradingView Scanner API & Yahoo Finance (yfinance)
- **Yapay Zeka:** Gemini 2.5 Flash / Groq Llama 3.3 70B / OpenRouter

## 📂 Proje Yapısı

```
├── backend/                  # FastAPI Backend Sunucusu
│   ├── main.py               # API endpoint'leri ve piyasa tarayıcısı
│   ├── ai_service.py         # Gemini, Groq, OpenRouter fallback servisi
│   ├── settings.py           # Sunucu ayarları ve varsayılan anahtarlar
│   ├── bist_hisseler.json    # BIST hisse sembol listesi
│   └── requirements.txt      # Python bağımlılıkları
│
└── mobile/borsa_takip/       # Flutter Mobil Uygulaması
    └── lib/
        ├── config.dart       # Uygulama ve backend konfigürasyonu
        ├── data/             # Veri sağlayıcıları (TradingView, Yahoo)
        ├── screens/          # Ekranlar (Ana Sayfa, Piyasa, Hisse Detay, Ayarlar)
        └── services/         # API ve anahtar yönetim servisleri
```

## ⚡ Kurulum ve Çalıştırma

### 1. Backend Sunucusu
```bash
cd backend
pip install -r requirements.txt
python -m uvicorn main:app --host 0.0.0.0 --port 8000 --reload
```

### 2. Flutter Mobil Uygulaması
```bash
cd mobile/borsa_takip
flutter pub get
flutter run
```

> **Not:** Kullanıcılar isterse Ayarlar ekranından kendi ücretsiz Gemini, Groq veya OpenRouter API anahtarlarını girebilir ya da doğrudan sunucu üzerindeki hazır AI altyapısını kullanabilirler.

## 📄 Lisans
MIT
