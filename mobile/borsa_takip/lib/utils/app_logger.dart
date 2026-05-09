import 'package:flutter/foundation.dart';

/// Merkezi debug loglama sınıfı.
/// Sadece debug modda çalışır, release'de sıfır maliyet.
class AppLogger {
  static const String _tag = '📊 BorsaTakip';

  static void info(String message) {
    if (kDebugMode) debugPrint('$_tag [INFO] $message');
  }

  static void data(String label, dynamic value) {
    if (kDebugMode) debugPrint('$_tag [DATA] $label: $value');
  }

  static void ai(String message) {
    if (kDebugMode) debugPrint('$_tag [AI] $message');
  }

  static void network(String message) {
    if (kDebugMode) debugPrint('$_tag [NET] $message');
  }

  static void error(String message, [dynamic err]) {
    if (kDebugMode) debugPrint('$_tag [ERROR] $message ${err ?? ''}');
  }

  /// Detaylı hisse bilgisi logla
  static void stockDetail(Map<String, dynamic> detay) {
    if (!kDebugMode) return;
    debugPrint('$_tag [STOCK] ─────────────────────────');
    debugPrint('$_tag [STOCK] Sembol: ${detay['sembol']}');
    debugPrint('$_tag [STOCK] İsim: ${detay['isim']}');
    debugPrint('$_tag [STOCK] Fiyat: ₺${detay['son_fiyat']}');
    debugPrint('$_tag [STOCK] Değişim: %${detay['degisim_yuzdesi']}');
    debugPrint('$_tag [STOCK] Açılış: ₺${detay['acilis']} | Yüksek: ₺${detay['yuksek']} | Düşük: ₺${detay['dusuk']}');
    debugPrint('$_tag [STOCK] Hacim: ${detay['hacim']}');
    final grafik = detay['grafik_verileri'];
    debugPrint('$_tag [STOCK] Grafik veri noktası: ${grafik is List ? grafik.length : 0}');
    debugPrint('$_tag [STOCK] ─────────────────────────');
  }

  /// AI cevabını logla
  static void aiResponse(Map<String, dynamic> response) {
    if (!kDebugMode) return;
    debugPrint('$_tag [AI] ═══════════════════════════');
    debugPrint('$_tag [AI] Özet: ${response['summary']}');
    debugPrint('$_tag [AI] Görünüm: ${response['outlook']}');
    debugPrint('$_tag [AI] Risk: ${response['risk']}');
    debugPrint('$_tag [AI] Key Points: ${response['key_points']}');
    debugPrint('$_tag [AI] ═══════════════════════════');
  }
}
