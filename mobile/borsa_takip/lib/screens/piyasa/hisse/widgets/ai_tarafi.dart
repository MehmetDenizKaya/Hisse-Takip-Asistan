import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../services/api_key_manager.dart';

class AiContent extends StatefulWidget {
  final String sembol;
  final bool aiYukleniyor;
  final Map<String, dynamic>? aiTahmini;
  final String? aiHata;
  final VoidCallback onRefresh;

  const AiContent({
    super.key,
    required this.sembol,
    required this.aiYukleniyor,
    required this.aiTahmini,
    required this.aiHata,
    required this.onRefresh,
  });

  @override
  State<AiContent> createState() => _AiContentState();
}

class _AiContentState extends State<AiContent> {
  static const _ipuclari = [
    'Yapay zeka modeli hisseyi değerlendiriyor... Onu bu hisse için fikir oluşturması adına tahminler üretmesi için eğittik. Yapay zekanın verdiği tavsiyeler yatırım tavsiyesi değildir.',
    'Unutmayın! AI analizleri yatırım tavsiyesi değildir. Biz sadece elimizdeki verilerden yola çıkarak tahmini bir sonuç üretmeye çalışan yapay zeka geliştirdik.',
    'Piyasa koşulları anlık değişebilir, güncel verilere dikkat edin. Ve unutmayın, yapay zeka sadece tahmin üretiyor, hissede işlem yapmak tamamen sizin elinizde.',
    'Yapay zeka, kısa vadeli momentum ve hacim trendlerini analiz ediyor... Biraz zaman alabilir. Büyük yatırım kararları için her zaman uzman görüşü alın.',
  ];

  int _ipucuIndex = 0;
  Timer? _timer;
  Timer? _timeoutTimer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (mounted) setState(() => _ipucuIndex = (_ipucuIndex + 1) % _ipuclari.length);
    });
    // Widget zaten yükleniyorken mount olduysa (normal akış) hemen sayacı başlat
    if (widget.aiYukleniyor) _startTimeout();
  }

  @override
  void didUpdateWidget(covariant AiContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Analiz başladıysa 30 saniyelik timeout başlat
    if (widget.aiYukleniyor && !oldWidget.aiYukleniyor) {
      _startTimeout();
    }
    // Analiz bittiyse timeout'u iptal et
    if (!widget.aiYukleniyor && oldWidget.aiYukleniyor) {
      _timeoutTimer?.cancel();
      _timeoutTimer = null;
    }
  }

  void _startTimeout() {
    _timeoutTimer?.cancel();
    _timeoutTimer = Timer(const Duration(seconds: 30), () {
      if (!mounted) return;
      // Hisse detay sayfasından çık
      final nav = Navigator.of(context);
      if (nav.canPop()) nav.pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Yapay zeka analizi başarısız :(',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          backgroundColor: Color(0xFFFF4B4B),
          duration: Duration(seconds: 4),
        ),
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _timeoutTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!ApiKeyManager.isAiEnabled) return _buildDisabled();

    if (widget.aiYukleniyor) {
      return _buildLoading();
    }
    if (widget.aiHata != null) return _buildError();
    if (widget.aiTahmini == null) return _buildEmpty();

    final outlook =
        widget.aiTahmini!['outlook']?.toString().toLowerCase() ?? 'neutral';

    String outlookText = 'NÖTR';
    Color outlookColor = Colors.orangeAccent;
    IconData outlookIcon = Icons.trending_flat;

    if (outlook == 'bullish') {
      outlookText = 'POZİTİF';
      outlookColor = Colors.greenAccent;
      outlookIcon = Icons.trending_up;
    } else if (outlook == 'bearish') {
      outlookText = 'NEGATİF';
      outlookColor = Colors.redAccent;
      outlookIcon = Icons.trending_down;
    }

    String riskText =
        widget.aiTahmini!['risk']?.toString().toLowerCase() ?? 'medium';
    if (riskText == 'low') {
      riskText = 'DÜŞÜK RİSK';
    } else if (riskText == 'high') {
      riskText = 'YÜKSEK RİSK';
    } else {
      riskText = 'ORTA RİSK';
    }

    final provider = widget.aiTahmini!['provider']?.toString() ?? '';

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _buildStatusCard(outlookText, outlookIcon, outlookColor, riskText),
        const SizedBox(height: 20),
        const Text(
          'YAPAY ZEKA ÖZETİ',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white54,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          widget.aiTahmini!['summary'] ?? '',
          style: const TextStyle(fontSize: 15, height: 1.5),
        ),
        const SizedBox(height: 24),
        const Text(
          'KRİTİK NOKTALAR',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white54,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 12),
        ...((widget.aiTahmini!['key_points'] as List? ?? []).map(
          (p) => _buildKeyPoint(p),
        )),
        if (provider.isNotEmpty) ...[
          const SizedBox(height: 24),
          _buildProviderBadge(provider),
        ],
      ],
    );
  }

  Widget _buildLoading() {
    final sembolTemiz = widget.sembol.replaceAll('.IS', '').toUpperCase();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 48),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Spinner + hisse adı ──────────────────────────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(
                width: 40,
                height: 40,
                child: CircularProgressIndicator(
                  color: Color(0xFF00D4AA),
                  strokeWidth: 3,
                ),
              ),
              const SizedBox(width: 18),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    sembolTemiz,
                    style: const TextStyle(
                      color: Color(0xFF00D4AA),
                      fontWeight: FontWeight.bold,
                      fontSize: 22,
                      letterSpacing: 1.5,
                    ),
                  ),
                  const Text(
                    'Yapay Zeka Analiz Ediyor...',
                    style: TextStyle(
                      color: Color(0xFF00D4AA),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ],
          ),
          // ── İpucu ──────────────────────────────────────────────────
          const SizedBox(height: 28),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 600),
            transitionBuilder: (child, anim) =>
                FadeTransition(opacity: anim, child: child),
            child: Text(
              _ipuclari[_ipucuIndex],
              key: ValueKey(_ipucuIndex),
              style: const TextStyle(
                color: Colors.white38,
                fontSize: 13,
                height: 1.6,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusCard(
    String text,
    IconData icon,
    Color color,
    String risk,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withAlpha(20),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withAlpha(40)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 32),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  text,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                const Text(
                  'AI PİYASA GÖRÜNÜMÜ',
                  style: TextStyle(color: Colors.white38, fontSize: 10),
                ),
              ],
            ),
          ),
          Text(
            risk.toUpperCase(),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildKeyPoint(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.bolt, color: Color(0xFF00D4AA), size: 18),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 13, color: Colors.white70),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProviderBadge(String provider) {
    final Map<String, Map<String, dynamic>> providerInfo = {
      'gemini': {'label': 'Gemini ile analiz edildi', 'icon': Icons.auto_awesome, 'color': const Color(0xFF4285F4)},
      'groq': {'label': 'Groq ile analiz edildi', 'icon': Icons.bolt, 'color': const Color(0xFFF55036)},
      'openrouter': {'label': 'OpenRouter ile analiz edildi', 'icon': Icons.route, 'color': const Color(0xFF8B5CF6)},
    };

    final info = providerInfo[provider.toLowerCase()] ?? {
      'label': '$provider ile analiz edildi',
      'icon': Icons.smart_toy,
      'color': const Color(0xFF00D4AA),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: (info['color'] as Color).withAlpha(15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: (info['color'] as Color).withAlpha(40)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(info['icon'] as IconData, color: info['color'] as Color, size: 16),
          const SizedBox(width: 8),
          Text(
            info['label'] as String,
            style: TextStyle(
              color: info['color'] as Color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDisabled() => Center(
    child: Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.lock_outline, size: 64, color: Colors.white10),
          const SizedBox(height: 16),
          const Text(
            'Yapay Zeka Devre Dışı',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          const SizedBox(height: 12),
          const Text(
            'Bu özelliği kullanmak için ayarlardan Gemini API anahtarı eklemelisiniz.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white24, fontSize: 14),
          ),
        ],
      ),
    ),
  );

  Widget _buildEmpty() => Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.auto_awesome, size: 64, color: Colors.white10),
        const SizedBox(height: 16),
        const Text(
          'Henüz analiz yapılmadı',
          style: TextStyle(color: Colors.white24),
        ),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: widget.onRefresh,
          child: const Text('ANALİZİ BAŞLAT'),
        ),
      ],
    ),
  );

  Widget _buildError() {
    final err = widget.aiHata ?? '';
    final isKeyError = err.toLowerCase().contains('api key') ||
        err.toLowerCase().contains('leaked') ||
        err.toLowerCase().contains('403') ||
        err.toLowerCase().contains('anahtar');

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Color(0xFFFF4B4B)),
            const SizedBox(height: 16),
            const Text(
              'Yapay zeka analizi yapılamadı',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: Color(0xFFFF4B4B),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isKeyError
                  ? 'AI API anahtarı geçersiz veya tanımlanmamış. Lütfen Ayarlar sayfasından kendi ücretsiz Gemini veya Groq anahtarınızı girin.'
                  : err,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white60, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton.icon(
                  onPressed: widget.onRefresh,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Tekrar Dene'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF161B22),
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Color(0xFF30363D)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
