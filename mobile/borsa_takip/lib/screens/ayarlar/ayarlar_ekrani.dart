import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:workmanager/workmanager.dart';
import '../../services/api_key_manager.dart';
import '../../config.dart';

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

  // Seçili AI Motoru
  String _selectedAi = 'auto';

  // API Key controller'ları
  final _geminiCtrl = TextEditingController();
  final _groqCtrl = TextEditingController();
  final _openRouterCtrl = TextEditingController();
  bool _keysObscured = true;
  bool _keysSaving = false;

  // Sunucu / Backend controller
  final _backendUrlCtrl = TextEditingController();
  bool _isTestingConnection = false;
  Map<String, dynamic>? _connectionTestResult;

  Timer? _periyodikTimer;

  @override
  void initState() {
    super.initState();
    _seciliAralik = ApiKeyManager.notificationInterval;
    _guncellemeBildirimi = ApiKeyManager.notifyOnUpdate;
    _alertEnabled = ApiKeyManager.alertEnabled;
    _alertOnRise = ApiKeyManager.alertOnRise;
    _alertOnDrop = ApiKeyManager.alertOnDrop;

    // AI ayarları
    _selectedAi = ApiKeyManager.selectedAiProvider;

    // Mevcut key'leri yükle
    _geminiCtrl.text = ApiKeyManager.geminiKey;
    _groqCtrl.text = ApiKeyManager.groqKey;
    _openRouterCtrl.text = ApiKeyManager.openRouterKey;

    // Backend URL'i yükle
    _backendUrlCtrl.text = ApiKeyManager.backendBaseUrl;

    _initNotifications();
    _updatePeriodicTimer();
  }

  @override
  void dispose() {
    _periyodikTimer?.cancel();
    ApiKeyManager.saveAllKeys(
      _geminiCtrl.text,
      _groqCtrl.text,
      _openRouterCtrl.text,
    );
    _geminiCtrl.dispose();
    _groqCtrl.dispose();
    _openRouterCtrl.dispose();
    _backendUrlCtrl.dispose();
    super.dispose();
  }

  Future<void> _initNotifications() async {
    try {
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const initSettings = InitializationSettings(android: androidInit);
      await _notifPlugin.initialize(settings: initSettings);
    } catch (_) {}
  }

  void _updatePeriodicTimer() {
    _periyodikTimer?.cancel();
    _periyodikTimer = null;
    if (_guncellemeBildirimi) {
      _periyodikTimer = Timer.periodic(
        Duration(minutes: _seciliAralik),
        (_) => _showPeriodicNotification(),
      );
      try {
        Workmanager().registerPeriodicTask(
          'bildirim_gorevi_unique',
          'bildirim_gorevi',
          frequency: Duration(minutes: _seciliAralik < 15 ? 15 : _seciliAralik),
          existingWorkPolicy: ExistingWorkPolicy.replace,
          constraints: Constraints(networkType: NetworkType.not_required),
        );
      } catch (_) {}
    } else {
      try {
        Workmanager().cancelByUniqueName('bildirim_gorevi_unique');
      } catch (_) {}
    }
  }

  Future<void> _showPeriodicNotification() async {
    if (Platform.isAndroid) {
      final androidPlugin = _notifPlugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) await androidPlugin.requestNotificationsPermission();
    }
    const androidDetails = AndroidNotificationDetails(
      'borsa_takip_periyodik',
      'Periyodik Güncelleme',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    );
    const details = NotificationDetails(android: androidDetails);
    await _notifPlugin.show(
      id: 1,
      title: 'Borsa Takip 📈',
      body: 'Portföyünüzü güncel tutmayı unutmayın!',
      notificationDetails: details,
    );
  }

  Future<void> _kaydet() async {
    await ApiKeyManager.setNotificationSettings(
      _seciliAralik,
      _guncellemeBildirimi,
      _alertEnabled,
      _alertOnRise,
      _alertOnDrop,
    );
    _updatePeriodicTimer();
  }

  Future<void> _saveApiKeys() async {
    setState(() => _keysSaving = true);
    await ApiKeyManager.saveAllKeys(
      _geminiCtrl.text,
      _groqCtrl.text,
      _openRouterCtrl.text,
    );
    if (mounted) {
      setState(() => _keysSaving = false);
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              Icon(Icons.check_circle, color: Colors.white, size: 18),
              SizedBox(width: 8),
              Text('API anahtarları başarıyla kaydedildi'),
            ],
          ),
          backgroundColor: Color(0xFF00D4AA),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _testServerConnection() async {
    final targetUrl = _backendUrlCtrl.text.trim();
    if (targetUrl.isEmpty) return;

    setState(() {
      _isTestingConnection = true;
      _connectionTestResult = null;
    });

    final res = await ApiKeyManager.testBackendConnection(targetUrl);

    if (mounted) {
      setState(() {
        _isTestingConnection = false;
        _connectionTestResult = res;
      });
    }
  }

  Future<void> _saveServerUrl() async {
    final targetUrl = _backendUrlCtrl.text.trim();
    await ApiKeyManager.setBackendUrl(targetUrl);
    if (mounted) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Text('Sunucu adresi kaydedildi: ${ApiKeyManager.backendBaseUrl}'),
            ],
          ),
          backgroundColor: const Color(0xFF00D4AA),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _onAiProviderChanged(String? newValue) async {
    if (newValue == null) return;
    setState(() => _selectedAi = newValue);
    await ApiKeyManager.setSelectedAiProvider(newValue);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D1117),
      appBar: AppBar(
        title: const Text('Ayarlar', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFF161B22),
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── 1. EN ÜSTTE: PREMIUM PLAN & AI MOTORU KUTUCUĞU ──
          _buildPremiumAiSection(),
          const SizedBox(height: 24),

          // ── 2. SUNUCU / BACKEND BAĞLANTISI KUTUCUĞU ──
          _buildServerSection(),
          const SizedBox(height: 24),

          // ── 3. ÖZEL API ANAHTARLARI KUTUCUĞU (İsteğe Bağlı) ──
          _buildApiKeySection(),
          const SizedBox(height: 32),

          // ── 4. BİLDİRİM AYARLARI ──
          _buildHeading('Bildirim Ayarları'),
          _buildSwitchTile(
            'Her Güncellemede Bilgi Ver',
            'Uygulama açıkken periyodik bilgi bildirimi.',
            _guncellemeBildirimi,
            (v) {
              setState(() => _guncellemeBildirimi = v);
              _kaydet();
            },
          ),
          _buildIntervalPicker(),

          const SizedBox(height: 32),

          // ── 5. FİYAT UYARILARI ──
          _buildHeading('Fiyat Uyarıları'),
          _buildSwitchTile(
            'Fiyat Uyarılarını Etkinleştir',
            'Hisse değişimlerinde anlık uyarı alın.',
            _alertEnabled,
            (v) {
              setState(() => _alertEnabled = v);
              _kaydet();
            },
          ),
          if (_alertEnabled) ...[
            _buildSwitchTile(
              'Fiyat Artışında Uyar',
              'Yükselişlerde bildirim gönder.',
              _alertOnRise,
              (v) {
                setState(() => _alertOnRise = v);
                _kaydet();
              },
            ),
            _buildSwitchTile(
              'Fiyat Düşüşünde Uyar',
              'Düşüşlerde bildirim gönder.',
              _alertOnDrop,
              (v) {
                setState(() => _alertOnDrop = v);
                _kaydet();
              },
            ),
          ],
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // ── 1. PREMIUM PLAN & AI SEÇİM KUTUCUĞU ──────────────────────
  // ─────────────────────────────────────────────────────────────
  Widget _buildPremiumAiSection() {
    final bool hasCustomKeyForCurrent = ApiKeyManager.hasCustomKeyFor(_selectedAi);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF1E1B4B).withAlpha(180),
            const Color(0xFF161B22),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF8B5CF6).withAlpha(100),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF8B5CF6).withAlpha(25),
            blurRadius: 16,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Üst Başlık & Premium Rozeti
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF8B5CF6).withAlpha(40),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.workspace_premium, color: Color(0xFFFBBF24), size: 22),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Premium AI Planı & Motor Ayarları',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'Analiz ve sohbet için tercih edilen yapay zeka',
                      style: TextStyle(fontSize: 11, color: Colors.white54),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF00D4AA).withAlpha(30),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF00D4AA).withAlpha(80)),
                ),
                child: const Text(
                  'PRO AKTİF',
                  style: TextStyle(
                    color: Color(0xFF00D4AA),
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Dropdown Seçim Başlığı
          const Text(
            'Kullanılacak AI Sağlayıcı:',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 8),

          // Dropdown Seçim Kutusu
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFF0D1117),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF30363D)),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedAi,
                isExpanded: true,
                dropdownColor: const Color(0xFF161B22),
                icon: const Icon(Icons.keyboard_arrow_down, color: Color(0xFF8B5CF6)),
                items: const [
                  DropdownMenuItem(
                    value: 'auto',
                    child: Row(
                      children: [
                        Icon(Icons.auto_awesome, color: Color(0xFFFBBF24), size: 18),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Otomatik (Akıllı Seçim / En Hızlı)',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'gemini',
                    child: Row(
                      children: [
                        Icon(Icons.stars, color: Color(0xFF4285F4), size: 18),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Google Gemini 2.5 Flash',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'groq',
                    child: Row(
                      children: [
                        Icon(Icons.bolt, color: Color(0xFFF97316), size: 18),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Groq (Llama 3.3 70B - Ultra Hızlı)',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'openrouter',
                    child: Row(
                      children: [
                        Icon(Icons.hub, color: Color(0xFF8B5CF6), size: 18),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'OpenRouter (Çoklu Model Ağı)',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                onChanged: _onAiProviderChanged,
              ),
            ),
          ),

          const SizedBox(height: 14),

          // Dinamik Bilgilendirme Kartı (Özel Key mi yoksa Sunucu Backend mi?)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: hasCustomKeyForCurrent
                  ? const Color(0xFF00D4AA).withAlpha(15)
                  : const Color(0xFF38BDF8).withAlpha(15),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: hasCustomKeyForCurrent
                    ? const Color(0xFF00D4AA).withAlpha(50)
                    : const Color(0xFF38BDF8).withAlpha(50),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  hasCustomKeyForCurrent ? Icons.vpn_key : Icons.cloud_done,
                  color: hasCustomKeyForCurrent
                      ? const Color(0xFF00D4AA)
                      : const Color(0xFF38BDF8),
                  size: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    hasCustomKeyForCurrent
                        ? 'Özel API Anahtarınız devrede. Sorularınız doğrudan kendi anahtarınızla çalıştırılacak.'
                        : 'Sunucu Servisi devrede. Sorularınız backend sunucumuzdaki hazır AI altyapısıyla yanıtlanacak.',
                    style: TextStyle(
                      fontSize: 12,
                      color: hasCustomKeyForCurrent
                          ? const Color(0xFF00D4AA)
                          : const Color(0xFF38BDF8),
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // ── 2. ÖZEL API KEY BÖLÜMÜ ──────────────────────────────────
  // ─────────────────────────────────────────────────────────────
  Widget _buildApiKeySection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF161B22),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF30363D)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.key, color: Color(0xFFFBBF24), size: 20),
              const SizedBox(width: 8),
              const Text(
                'Özel API Anahtarları (İsteğe Bağlı)',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const Spacer(),
              IconButton(
                icon: Icon(
                  _keysObscured ? Icons.visibility_off : Icons.visibility,
                  color: Colors.white38,
                  size: 20,
                ),
                onPressed: () => setState(() => _keysObscured = !_keysObscured),
                tooltip: _keysObscured ? 'Göster' : 'Gizle',
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Kendi API anahtarınızı girerseniz ilgili modelde sizin anahtarınız kullanılır. Boş bırakırsanız sunucu anahtarları devreye girer.',
            style: TextStyle(fontSize: 12, color: Colors.white38, height: 1.3),
          ),
          const SizedBox(height: 16),

          _buildKeyField(
            controller: _geminiCtrl,
            label: 'Gemini API Key',
            hint: 'AIzaSy...',
            icon: Icons.stars,
            color: const Color(0xFF4285F4),
          ),
          const SizedBox(height: 12),

          _buildKeyField(
            controller: _groqCtrl,
            label: 'Groq API Key',
            hint: 'gsk_...',
            icon: Icons.bolt,
            color: const Color(0xFFF97316),
          ),
          const SizedBox(height: 12),

          _buildKeyField(
            controller: _openRouterCtrl,
            label: 'OpenRouter API Key',
            hint: 'sk-or-...',
            icon: Icons.hub,
            color: const Color(0xFF8B5CF6),
          ),
          const SizedBox(height: 16),

          // Kaydet butonu
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _keysSaving ? null : _saveApiKeys,
              icon: _keysSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.black,
                      ),
                    )
                  : const Icon(Icons.save, size: 18, color: Colors.black),
              label: Text(
                _keysSaving ? 'Kaydediliyor...' : 'Anahtarları Kaydet',
                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00D4AA),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKeyField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required Color color,
  }) {
    final hasKey = controller.text.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: controller,
          obscureText: _keysObscured,
          onChanged: (_) => setState(() {}),
          style: const TextStyle(fontSize: 13, fontFamily: 'monospace'),
          decoration: InputDecoration(
            labelText: label,
            labelStyle: TextStyle(fontSize: 13, color: color),
            hintText: hint,
            hintStyle: const TextStyle(color: Colors.white12, fontSize: 12),
            prefixIcon: Icon(icon, color: color, size: 18),
            suffixIcon: hasKey
                ? IconButton(
                    icon: const Icon(Icons.clear, size: 16, color: Colors.white24),
                    onPressed: () => setState(() => controller.clear()),
                  )
                : null,
            filled: true,
            fillColor: const Color(0xFF0D1117),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: color.withAlpha(60)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: color.withAlpha(40)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: color, width: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Icon(
              hasKey ? Icons.check_circle_outline : Icons.cloud_queue,
              size: 12,
              color: hasKey ? const Color(0xFF00D4AA) : Colors.white30,
            ),
            const SizedBox(width: 4),
            Text(
              hasKey ? 'Özel anahtar tanımlı' : 'Sunucu varsayılanı devrede',
              style: TextStyle(
                fontSize: 11,
                color: hasKey ? const Color(0xFF00D4AA) : Colors.white30,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildHeading(String title) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
      );

  Widget _buildSwitchTile(
    String title,
    String sub,
    bool val,
    Function(bool) onChanged,
  ) =>
      SwitchListTile(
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
            items: [5, 15, 30, 60]
                .map((v) => DropdownMenuItem(value: v, child: Text('$v Dakika')))
                .toList(),
            onChanged: (v) {
              setState(() => _seciliAralik = v ?? 15);
              _kaydet();
            },
          ),
        ],
      );

  // ─────────────────────────────────────────────────────────────
  // ── 2. SUNUCU / BACKEND BAĞLANTISI KUTUCUĞU ──────────────────
  // ─────────────────────────────────────────────────────────────
  Widget _buildServerSection() {
    final bool isSuccess = _connectionTestResult?['success'] == true;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF161B22),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF30363D)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Başlık
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF38BDF8).withAlpha(30),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.dns_rounded, color: Color(0xFF38BDF8), size: 20),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sunucu & Backend Bağlantısı',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.white),
                    ),
                    Text(
                      'API, grafik ve yapay zeka sunucunuz',
                      style: TextStyle(fontSize: 11, color: Colors.white54),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // URL Giriş Alanı
          TextField(
            controller: _backendUrlCtrl,
            style: const TextStyle(fontSize: 13, color: Colors.white, fontFamily: 'monospace'),
            decoration: InputDecoration(
              labelText: 'Backend Sunucu Adresi (Base URL)',
              labelStyle: const TextStyle(fontSize: 12, color: Color(0xFF38BDF8)),
              hintText: 'http://192.168.1.7:8000',
              hintStyle: const TextStyle(color: Colors.white24, fontSize: 12),
              prefixIcon: const Icon(Icons.link_rounded, color: Color(0xFF38BDF8), size: 18),
              suffixIcon: IconButton(
                icon: const Icon(Icons.clear, size: 16, color: Colors.white30),
                onPressed: () => setState(() => _backendUrlCtrl.clear()),
              ),
              filled: true,
              fillColor: const Color(0xFF0D1117),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFF30363D)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFF30363D)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFF38BDF8), width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Hızlı Ön Ayarlar (Presets)
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _buildPresetChip('Wi-Fi PC (${kLocalDevUrl.replaceAll("http://", "")})', kLocalDevUrl),
              _buildPresetChip('Emülatör (${kEmulatorDevUrl.replaceAll("http://", "")})', kEmulatorDevUrl),
              _buildPresetChip('Canlı (${kProductionBaseUrl.replaceAll("https://", "")})', kProductionBaseUrl),
            ],
          ),
          const SizedBox(height: 16),

          // Test & Kaydet Butonları
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isTestingConnection ? null : _testServerConnection,
                  icon: _isTestingConnection
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF38BDF8)),
                        )
                      : const Icon(Icons.network_check_rounded, size: 16),
                  label: Text(_isTestingConnection ? 'Test Ediliyor...' : 'Bağlantıyı Test Et'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF38BDF8),
                    side: const BorderSide(color: Color(0xFF38BDF8)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton.icon(
                onPressed: _saveServerUrl,
                icon: const Icon(Icons.save_rounded, size: 16),
                label: const Text('Kaydet'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00D4AA),
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
            ],
          ),

          // Test Sonucu Bildirimi
          if (_connectionTestResult != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isSuccess ? const Color(0xFF00D4AA).withAlpha(25) : const Color(0xFFFF4B4B).withAlpha(25),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isSuccess ? const Color(0xFF00D4AA).withAlpha(80) : const Color(0xFFFF4B4B).withAlpha(80),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    isSuccess ? Icons.check_circle_rounded : Icons.error_outline_rounded,
                    color: isSuccess ? const Color(0xFF00D4AA) : const Color(0xFFFF4B4B),
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _connectionTestResult!['message']?.toString() ?? '',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: isSuccess ? const Color(0xFF00D4AA) : const Color(0xFFFF4B4B),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPresetChip(String label, String url) {
    final bool isSelected = _backendUrlCtrl.text.trim() == url;
    return ActionChip(
      label: Text(label, style: TextStyle(fontSize: 10, color: isSelected ? Colors.black : Colors.white70)),
      backgroundColor: isSelected ? const Color(0xFF38BDF8) : const Color(0xFF0D1117),
      side: BorderSide(color: isSelected ? const Color(0xFF38BDF8) : const Color(0xFF30363D)),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
      onPressed: () {
        setState(() {
          _backendUrlCtrl.text = url;
          _connectionTestResult = null;
        });
      },
    );
  }
}

