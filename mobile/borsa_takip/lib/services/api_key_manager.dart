import 'package:shared_preferences/shared_preferences.dart';
import '../config.dart';

class ApiKeyManager {
  static late SharedPreferences _prefs;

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
