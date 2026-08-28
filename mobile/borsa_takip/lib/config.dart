import 'package:flutter/foundation.dart';

/// Uygulama çalışma modu
enum AppMode {
  /// Kullanıcı kendi API key'lerini ayarlardan girer.
  /// Key'ler HTTP header ile backend'e gönderilir.
  standalone,

  /// Backend'de sabit API key kullanılır.
  /// Kullanıcı key giriş alanlarını görmez.
  server,
}

/// ────────────────────────────────────────────────
/// BUILD-TIME AYARLARI
/// ────────────────────────────────────────────────

/// Aktif uygulama modu.
/// Standalone: kullanıcılar kendi key'lerini girer.
/// Server: backend'deki sabit key kullanılır.
const AppMode kAppMode = AppMode.server;

/// 1. Geliştirme (Lokal Wi-Fi IP - Gerçek Telefon için)
const String kLocalDevUrl = 'https://hisse-takip-asistan.onrender.com';

/// 2. Android Emülatör Adresi
const String kEmulatorDevUrl = 'https://hisse-takip-asistan.onrender.com';

/// 3. Canlı Sunucu (Production - Render, VPS, Nginx veya Cloudflare URL)
const String kProductionBaseUrl = 'https://hisse-takip-asistan.onrender.com';

/// Varsayılan Backend Adresi (Release modda canlı sunucu, Debug modda lokal Wi-Fi IP)
String get kDefaultBackendBaseUrl =>
    kReleaseMode ? kProductionBaseUrl : kLocalDevUrl;

/// Geriye dönük uyumluluk sabiti
const String kBackendBaseUrl = kLocalDevUrl;
