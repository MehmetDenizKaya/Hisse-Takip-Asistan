import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:workmanager/workmanager.dart';
import '../../services/api_key_manager.dart';

final FlutterLocalNotificationsPlugin _notifPlugin = FlutterLocalNotificationsPlugin();

class AyarlarEkrani extends StatefulWidget {
  const AyarlarEkrani({super.key});
  @override
  State<AyarlarEkrani> createState() => _AyarlarEkraniState();
}

class _AyarlarEkraniState extends State<AyarlarEkrani> {
  int _seciliAralik = 15;
  bool _guncellemeBildirimi = false;
  bool _alertEnabled = false;
  bool _alertOnRise = false;
  bool _alertOnDrop = true;

  Timer? _periyodikTimer;

  @override
  void initState() {
    super.initState();
    _seciliAralik = ApiKeyManager.notificationInterval;
    _guncellemeBildirimi = ApiKeyManager.notifyOnUpdate;
    _alertEnabled = ApiKeyManager.alertEnabled;
    _alertOnRise = ApiKeyManager.alertOnRise;
    _alertOnDrop = ApiKeyManager.alertOnDrop;
    _initNotifications();
    _updatePeriodicTimer();
  }

  @override
  void dispose() {
    _periyodikTimer?.cancel();
    super.dispose();
  }

  Future<void> _initNotifications() async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);
    await _notifPlugin.initialize(settings: initSettings);
  }

  void _updatePeriodicTimer() {
    _periyodikTimer?.cancel();
    _periyodikTimer = null;
    if (_guncellemeBildirimi) {
      _periyodikTimer = Timer.periodic(Duration(minutes: _seciliAralik), (_) => _showPeriodicNotification());
      Workmanager().registerPeriodicTask(
        'bildirim_gorevi_unique',
        'bildirim_gorevi',
        frequency: Duration(minutes: _seciliAralik < 15 ? 15 : _seciliAralik),
        existingWorkPolicy: ExistingWorkPolicy.replace,
        constraints: Constraints(networkType: NetworkType.not_required),
      );
    } else {
      Workmanager().cancelByUniqueName('bildirim_gorevi_unique');
    }
  }

  Future<void> _showPeriodicNotification() async {
    if (Platform.isAndroid) {
      final androidPlugin = _notifPlugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) await androidPlugin.requestNotificationsPermission();
    }
    const androidDetails = AndroidNotificationDetails('borsa_takip_periyodik', 'Periyodik Güncelleme', importance: Importance.defaultImportance, priority: Priority.defaultPriority);
    const details = NotificationDetails(android: androidDetails);
    await _notifPlugin.show(
      id: 1,
      title: 'Borsa Takip 📈',
      body: 'Portföyünüzü güncel tutmayı unutmayın!',
      notificationDetails: details,
    );
  }



  Future<void> _kaydet() async {
    await ApiKeyManager.setNotificationSettings(_seciliAralik, _guncellemeBildirimi, _alertEnabled, _alertOnRise, _alertOnDrop);
    _updatePeriodicTimer();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D1117),
      appBar: AppBar(title: const Text('Ayarlar', style: TextStyle(fontWeight: FontWeight.bold))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildHeading('Bildirim Ayarları'),
          _buildSwitchTile('Her Güncellemede Bilgi Ver', 'Uygulama açıkken periyodik bilgi bildirimi.', _guncellemeBildirimi, (v) { setState(() => _guncellemeBildirimi = v); _kaydet(); }),
          _buildIntervalPicker(),

          const SizedBox(height: 32),
          _buildHeading('Fiyat Uyarıları'),
          _buildSwitchTile('Fiyat Uyarılarını Etkinleştir', 'Hisse değişimlerinde anlık uyarı alın.', _alertEnabled, (v) { setState(() => _alertEnabled = v); _kaydet(); }),
          if (_alertEnabled) ...[
            _buildSwitchTile('Fiyat Artışında Uyar', 'Yükselişlerde bildirim gönder.', _alertOnRise, (v) { setState(() => _alertOnRise = v); _kaydet(); }),
            _buildSwitchTile('Fiyat Düşüşünde Uyar', 'Düşüşlerde bildirim gönder.', _alertOnDrop, (v) { setState(() => _alertOnDrop = v); _kaydet(); }),
          ],
        ],
      ),
    );
  }

  Widget _buildHeading(String title) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)));

  Widget _buildSwitchTile(String title, String sub, bool val, Function(bool) onChanged) => SwitchListTile(
    title: Text(title, style: const TextStyle(fontSize: 14)),
    subtitle: Text(sub, style: const TextStyle(fontSize: 11, color: Colors.white38)),
    value: val,
    activeThumbColor: const Color(0xFF00D4AA),
    onChanged: onChanged,
    contentPadding: EdgeInsets.zero,
  );

  Widget _buildIntervalPicker() => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      const Text('Kontrol Aralığı', style: TextStyle(fontSize: 14)),
      DropdownButton<int>(
        value: _seciliAralik,
        dropdownColor: const Color(0xFF161B22),
        items: [5, 15, 30, 60].map((v) => DropdownMenuItem(value: v, child: Text('$v Dakika'))).toList(),
        onChanged: (v) { setState(() => _seciliAralik = v ?? 15); _kaydet(); },
      ),
    ],
  );
}
