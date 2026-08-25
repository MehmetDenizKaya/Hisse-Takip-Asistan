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

/// Backend proxy sunucusunun adresi.
/// Geliştirme: PC'nin yerel IP'si (adb veya Wi-Fi üzerinden)
/// Üretim: domain veya ngrok URL'si
///
/// NOT: Android emülatör için: http://10.0.2.2:8000
///       Gerçek telefon için:  http://192.168.1.5:8000 (PC'nizin mevcut IP'si)
const String kBackendBaseUrl = 'http://10.0.2.2:8000';
