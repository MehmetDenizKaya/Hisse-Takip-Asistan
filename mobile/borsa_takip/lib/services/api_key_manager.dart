import 'package:shared_preferences/shared_preferences.dart';

class ApiKeyManager {
  static late SharedPreferences _prefs;

  static int _notificationInterval = 15;
  static bool _notifyOnUpdate = false;
  static bool _alertEnabled = false;
  static bool _alertOnRise = false;
  static bool _alertOnDrop = true;

  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _notificationInterval = _prefs.getInt('notif_interval') ?? 15;
    _notifyOnUpdate = _prefs.getBool('notif_update') ?? false;
    _alertEnabled = _prefs.getBool('alert_enabled') ?? false;
    _alertOnRise = _prefs.getBool('alert_rise') ?? false;
    _alertOnDrop = _prefs.getBool('alert_drop') ?? true;
  }

  // Artık API Key'ler backend'de tutulduğu için bu hep true döner
  // Backend hata verirse uygulama bunu gösterir.
  static bool get isAiEnabled => true;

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
