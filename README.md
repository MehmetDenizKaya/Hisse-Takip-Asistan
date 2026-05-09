# 📈 Borsa Takip

BIST (Borsa İstanbul) hisselerini anlık takip edebileceğiniz, kişisel portföyünüzü yönetebileceğiniz ve **Google Gemini AI** ile hisse analizi yapabileceğiniz bir mobil uygulamadır.

## Özellikler

- **Portföy Yönetimi** — Hisse ekle, sil ve anlık kâr/zarar durumunu takip et
- **AI Destekli Analiz** — Gemini AI ile hisse hakkında soru sor, teknik analiz al
- **Hisse Detay Sayfası** — 1 aylık fiyat grafiği, günlük değişim, hacim bilgisi
- **Piyasa Ekranı** — Günün en çok kazandıran hisseleri ve hisse arama
- **Anlık Veriler** — Yahoo Finance üzerinden gerçek zamanlı BIST verileri

## Teknolojiler

- **Mobil:** Flutter (Dart)
- **Backend:** FastAPI (Python)
- **Veri Kaynağı:** Yahoo Finance
- **Yapay Zeka:** Google Gemini 2.5 Flash

## Proje Yapısı

```
├── backend/             # FastAPI sunucusu
│   ├── main.py          # API endpoint'leri
│   └── gemini_service.py# Gemini AI servisi
│
└── mobile/borsa_takip/  # Flutter uygulaması
    └── lib/
        ├── screens/     # Ekranlar (Ana sayfa, Piyasa, Hisse Detay)
        └── services/    # API bağlantı katmanı
```

## Nasıl Çalışır

1. Backend, Yahoo Finance'den BIST hisse verilerini çeker
2. Flutter uygulaması bu verileri backend API üzerinden alır
3. Kullanıcı portföyüne hisse ekleyip kâr/zarar takibi yapar
4. AI asistan, Gemini API üzerinden hisse analizi ve borsa sorularını yanıtlar

## Kurulum

**Backend:**
```bash
cd backend
pip install -r requirements.txt
python -m uvicorn main:app --host 0.0.0.0 --port 8000
```

**Flutter:**
```bash
cd mobile/borsa_takip
flutter pub get
flutter run
```

> Gemini AI özelliği için `gemini_service.py` içine kendi API anahtarınızı eklemeniz gerekir.

## Lisans

MIT
