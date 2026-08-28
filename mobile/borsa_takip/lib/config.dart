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
const AppMode kAppMode = AppMode.standalone;

/// 1. Geliştirme (Lokal Wi-Fi IP - Gerçek Telefon için)
const String kLocalDevUrl = 'http://192.168.1.7:8000';

/// 2. Android Emülatör Adresi
const String kEmulatorDevUrl = 'http://10.0.2.2:8000';

/// 3. Canlı Sunucu (Production - Render, VPS, Nginx veya Cloudflare URL)
const String kProductionBaseUrl = 'https://api.borsatakip.com';

/// Varsayılan Backend Adresi (Release modda canlı sunucu, Debug modda lokal Wi-Fi IP)
String get kDefaultBackendBaseUrl => kReleaseMode ? kProductionBaseUrl : kLocalDevUrl;

/// Geriye dönük uyumluluk sabiti
const String kBackendBaseUrl = kLocalDevUrl;

