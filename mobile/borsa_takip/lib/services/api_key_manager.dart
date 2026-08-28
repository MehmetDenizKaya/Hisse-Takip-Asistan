import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import '../config.dart';

class ApiKeyManager {
  static late SharedPreferences _prefs;

  // ── Sunucu / Backend Adresi ──
  static String _backendUrl = '';

  // ── Bildirim ayarları ──
  static int _notificationInterval = 15;
  static bool _notifyOnUpdate = false;
  static bool _alertEnabled = false;
  static bool _alertOnRise = false;
  static bool _alertOnDrop = true;

  // ── Seçili AI Motoru / Provider ──
  // 'auto', 'gemini', 'groq', 'openrouter'
  static String _selectedAiProvider = 'auto';

  // ── API Key'ler (Kullanıcının girdiği özel anahtarlar) ──
  static String _geminiKey = '';
  static String _groqKey = '';
  static String _openRouterKey = '';

  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();

    // Backend URL'i yükle (yoksa config.dart'taki varsayılan)
    _backendUrl = _prefs.getString('backend_base_url') ?? kDefaultBackendBaseUrl;

    // Bildirim ayarları
    _notificationInterval = _prefs.getInt('notif_interval') ?? 15;
    _notifyOnUpdate = _prefs.getBool('notif_update') ?? false;
    _alertEnabled = _prefs.getBool('alert_enabled') ?? false;
    _alertOnRise = _prefs.getBool('alert_rise') ?? false;
    _alertOnDrop = _prefs.getBool('alert_drop') ?? true;

    // Seçili AI Motoru
    _selectedAiProvider = _prefs.getString('selected_ai_provider') ?? 'auto';

    // API key'leri yükle
    _geminiKey = _prefs.getString('api_key_gemini') ?? '';
    _groqKey = _prefs.getString('api_key_groq') ?? '';
    _openRouterKey = _prefs.getString('api_key_openrouter') ?? '';
  }

  // ── Backend URL Getter / Setter / Tester ──
  static String get backendBaseUrl {
    if (_backendUrl.isEmpty) {
      return kDefaultBackendBaseUrl;
    }
    return _backendUrl;
  }

  static Future<void> setBackendUrl(String url) async {
    var cleanUrl = url.trim();
    while (cleanUrl.endsWith('/')) {
      cleanUrl = cleanUrl.substring(0, cleanUrl.length - 1);
    }
    if (cleanUrl.isEmpty) {
      cleanUrl = kDefaultBackendBaseUrl;
    }
    _backendUrl = cleanUrl;
    await _prefs.setString('backend_base_url', _backendUrl);
  }

  /// Sunucu bağlantısını test eder ve yanıt süresini döndürür
  static Future<Map<String, dynamic>> testBackendConnection(String targetUrl) async {
    var cleanUrl = targetUrl.trim();
    while (cleanUrl.endsWith('/')) {
      cleanUrl = cleanUrl.substring(0, cleanUrl.length - 1);
    }
    if (cleanUrl.isEmpty) cleanUrl = kDefaultBackendBaseUrl;

    final stopwatch = Stopwatch()..start();
    try {
      final uri = Uri.parse('$cleanUrl/');
      final response = await http.get(uri).timeout(const Duration(seconds: 4));
      stopwatch.stop();

      if (response.statusCode == 200) {
        return {
          'success': true,
          'latencyMs': stopwatch.elapsedMilliseconds,
          'message': 'Bağlantı Başarılı (${stopwatch.elapsedMilliseconds} ms)',
        };
      } else {
        return {
          'success': false,
          'latencyMs': stopwatch.elapsedMilliseconds,
          'message': 'Sunucu yanıt verdi ama HTTP ${response.statusCode} döndü',
        };
      }
    } catch (e) {
      stopwatch.stop();
      return {
        'success': false,
        'latencyMs': stopwatch.elapsedMilliseconds,
        'message': 'Bağlantı kurulamadı: $e',
      };
    }
  }

  // ── Seçili AI Motoru Getter / Setter ──
  static String get selectedAiProvider => _selectedAiProvider;

  static Future<void> setSelectedAiProvider(String provider) async {
    _selectedAiProvider = provider.trim().toLowerCase();
    await _prefs.setString('selected_ai_provider', _selectedAiProvider);
  }

  // ── API Key Getter'lar ──
  static String get geminiKey => _geminiKey;
  static String get groqKey => _groqKey;
  static String get openRouterKey => _openRouterKey;

  /// En az bir özel AI key girilmiş mi?
  static bool get hasAnyKey =>
      _geminiKey.isNotEmpty || _groqKey.isNotEmpty || _openRouterKey.isNotEmpty;

  /// Belirli bir AI sağlayıcı için kullanıcının özel anahtarı var mı?
  static bool hasCustomKeyFor(String provider) {
    switch (provider.toLowerCase()) {
      case 'gemini':
        return _geminiKey.isNotEmpty;
      case 'groq':
        return _groqKey.isNotEmpty;
      case 'openrouter':
        return _openRouterKey.isNotEmpty;
      case 'auto':
        return hasAnyKey;
      default:
        return false;
    }
  }

  /// AI kullanılabilir mi?
  /// Backend sunucumuz hazır olduğu için her zaman kullanılabilir.
  static bool get isAiEnabled => true;

  /// Standalone modda mıyız?
  static bool get isStandalone => kAppMode == AppMode.standalone;

  // ── API Key Setter'lar ──
  static Future<void> setGeminiKey(String key) async {
    _geminiKey = key.trim();
    await _prefs.setString('api_key_gemini', _geminiKey);
  }

  static Future<void> setGroqKey(String key) async {
    _groqKey = key.trim();
    await _prefs.setString('api_key_groq', _groqKey);
  }

  static Future<void> setOpenRouterKey(String key) async {
    _openRouterKey = key.trim();
    await _prefs.setString('api_key_openrouter', _openRouterKey);
  }

  /// Tüm key'leri tek seferde kaydet
  static Future<void> saveAllKeys(String gemini, String groq, String openRouter) async {
    await setGeminiKey(gemini);
    await setGroqKey(groq);
    await setOpenRouterKey(openRouter);
  }

  /// Key'leri ve seçili AI modelini HTTP header map olarak döndür
  static Map<String, String> get aiKeyHeaders {
    final headers = <String, String>{};
    if (_geminiKey.isNotEmpty) headers['X-Gemini-Key'] = _geminiKey;
    if (_groqKey.isNotEmpty) headers['X-Groq-Key'] = _groqKey;
    if (_openRouterKey.isNotEmpty) headers['X-OpenRouter-Key'] = _openRouterKey;
    if (_selectedAiProvider.isNotEmpty) {
      headers['X-Selected-Provider'] = _selectedAiProvider;
    }
    return headers;
  }

  // ── Bildirim Ayarları ──
  static int get notificationInterval => _notificationInterval;
  static bool get notifyOnUpdate => _notifyOnUpdate;
  static bool get alertEnabled => _alertEnabled;
  static bool get alertOnRise => _alertOnRise;
  static bool get alertOnDrop => _alertOnDrop;

  static Future<void> setNotificationSettings(int interval, bool update, bool alertE, bool rise, bool drop) async {
    _notificationInterval = interval;
    _notifyOnUpdate = update;
    _alertEnabled = alertE;
    _alertOnRise = rise;
    _alertOnDrop = drop;

    await _prefs.setInt('notif_interval', interval);
    await _prefs.setBool('notif_update', update);
    await _prefs.setBool('alert_enabled', alertE);
    await _prefs.setBool('alert_rise', rise);
    await _prefs.setBool('alert_drop', drop);
  }
}
