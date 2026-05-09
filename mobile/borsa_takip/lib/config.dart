/// Backend proxy sunucusunun adresi.
/// Geliştirme: PC'nin yerel IP'si (adb veya Wi-Fi üzerinden)
/// Üretim: domain veya ngrok URL'si
/// 
/// NOT: Android emülatör için: http://10.0.2.2:8000
///       Gerçek telefon için: http://192.168.X.X:8000 (PC'nin Wi-Fi IP'si)
const String kBackendBaseUrl = 'http://192.168.1.11:8000';
