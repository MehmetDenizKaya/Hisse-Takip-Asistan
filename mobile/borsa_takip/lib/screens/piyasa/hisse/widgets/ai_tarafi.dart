import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../services/api_key_manager.dart';
import 'detay_icerik.dart';

class AiContent extends StatefulWidget {
  final String sembol;
  final Map<String, dynamic>? detay;
  final bool aiYukleniyor;
  final Map<String, dynamic>? aiTahmini;
  final String? aiHata;
  final VoidCallback onRefresh;

  const AiContent({
    super.key,
    required this.sembol,
    this.detay,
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

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (mounted) setState(() => _ipucuIndex = (_ipucuIndex + 1) % _ipuclari.length);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!ApiKeyManager.isAiEnabled) return _buildDisabled();

    final outlook =
        widget.aiTahmini?['outlook']?.toString().toLowerCase() ?? 'neutral';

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
        widget.aiTahmini?['risk']?.toString().toLowerCase() ?? 'medium';
    if (riskText == 'low') {
      riskText = 'DÜŞÜK RİSK';
    } else if (riskText == 'high') {
      riskText = 'YÜKSEK RİSK';
    } else {
      riskText = 'ORTA RİSK';
    }

    final provider = widget.aiTahmini?['provider']?.toString() ?? '';
    final double sonFiyat = (widget.detay?['son_fiyat'] as num?)?.toDouble() ??
        (widget.aiTahmini?['son_fiyat'] as num?)?.toDouble() ?? 0.0;
    final double targetPrice = (widget.aiTahmini?['target_price'] as num?)?.toDouble() ?? 0.0;
    final double stopLoss = (widget.aiTahmini?['stop_loss'] as num?)?.toDouble() ?? 0.0;
    final String riskReward = widget.aiTahmini?['risk_reward_ratio']?.toString() ?? '';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // 1. EN ÜSTTE: [SEMBOL] YARDIM (Soru Sorma Yeri)
        HisseAiAsistaniSection(
          detay: widget.detay ?? {'sembol': widget.sembol},
          isAnalyzing: widget.aiYukleniyor,
        ),
        const SizedBox(height: 16),

        // 2. AŞAĞIDA: AI ANALİZ GÖVDESİ (Yükleniyor, Hata veya Kartlar)
        if (widget.aiYukleniyor) ...[
          _buildLoading(),
        ] else if (widget.aiHata != null) ...[
          _buildError(),
        ] else if (widget.aiTahmini == null) ...[
          _buildEmpty(),
        ] else ...[
          // Piyasa Görünümü & Risk Rozeti
          _buildStatusCard(outlookText, outlookIcon, outlookColor, riskText),
          const SizedBox(height: 14),

          // Hedef Fiyat & Stop-Loss Strateji Kartı
          if (targetPrice > 0 || stopLoss > 0 || riskReward.isNotEmpty) ...[
            _buildTargetStrategyCard(targetPrice, stopLoss, riskReward, sonFiyat),
            const SizedBox(height: 14),
          ],

          // Yatırımcı ve Alıcı Özeti
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF161B22),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF30363D)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.auto_awesome_rounded, color: Color(0xFF00D4AA), size: 16),
                    SizedBox(width: 8),
                    Text(
                      'YATIRIMCI İÇGÖRÜSÜ & ÖZET',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.white54,
                        fontSize: 11,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  widget.aiTahmini!['summary'] ?? '',
                  style: const TextStyle(fontSize: 14, height: 1.5, color: Colors.white),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Kritik Noktalar
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF161B22),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF30363D)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.bolt, color: Color(0xFF00D4AA), size: 18),
                    SizedBox(width: 8),
                    Text(
                      'KRİTİK NOKTALAR & FIRSATLAR',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.white54,
                        fontSize: 11,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ...((widget.aiTahmini!['key_points'] as List? ?? []).map(
                  (p) => _buildKeyPoint(p),
                )),
              ],
            ),
          ),

          if (provider.isNotEmpty) ...[
            const SizedBox(height: 14),
            _buildProviderBadge(
              provider,
              widget.aiTahmini?['remaining_quota']?.toString(),
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildTargetStrategyCard(
    double targetPrice,
    double stopLoss,
    String riskReward,
    double sonFiyat,
  ) {
    double targetPercent = 0.0;
    if (sonFiyat > 0 && targetPrice > 0) {
      targetPercent = ((targetPrice - sonFiyat) / sonFiyat) * 100;
    }
    double stopPercent = 0.0;
    if (sonFiyat > 0 && stopLoss > 0) {
      stopPercent = ((stopLoss - sonFiyat) / sonFiyat) * 100;
    }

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
          const Row(
            children: [
              Icon(Icons.flag_rounded, color: Color(0xFF00D4AA), size: 18),
              SizedBox(width: 8),
              Text(
                'STRATEJİK HEDEF & RİSK SEVİYELERİ',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              if (targetPrice > 0)
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00D4AA).withAlpha(20),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF00D4AA).withAlpha(50)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('HEDEF FİYAT', style: TextStyle(fontSize: 9, color: Colors.white38, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        Text('₺${targetPrice.toStringAsFixed(2)}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF00D4AA))),
                        if (targetPercent != 0)
                          Text(
                            '${targetPercent >= 0 ? '+' : ''}${targetPercent.toStringAsFixed(1)}%',
                            style: const TextStyle(fontSize: 10, color: Color(0xFF00D4AA), fontWeight: FontWeight.w600),
                          ),
                      ],
                    ),
                  ),
                ),
              if (targetPrice > 0 && stopLoss > 0) const SizedBox(width: 8),
              if (stopLoss > 0)
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF4B4B).withAlpha(20),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFF4B4B).withAlpha(50)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('STOP-LOSS', style: TextStyle(fontSize: 9, color: Colors.white38, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        Text('₺${stopLoss.toStringAsFixed(2)}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFFFF4B4B))),
                        if (stopPercent != 0)
                          Text(
                            '${stopPercent.toStringAsFixed(1)}%',
                            style: const TextStyle(fontSize: 10, color: Color(0xFFFF4B4B), fontWeight: FontWeight.w600),
                          ),
                      ],
                    ),
                  ),
                ),
              if (riskReward.isNotEmpty) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF21262D),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF30363D)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Text('R/R ORANI', style: TextStyle(fontSize: 9, color: Colors.white38, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(riskReward, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white)),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLoading() {
    final sembolTemiz = widget.sembol.replaceAll('.IS', '').toUpperCase();

    return Container(
      padding: const EdgeInsets.all(20),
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
              const SizedBox(
                width: 32,
                height: 32,
                child: CircularProgressIndicator(
                  color: Color(0xFF00D4AA),
                  strokeWidth: 2.5,
                ),
              ),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    sembolTemiz,
                    style: const TextStyle(
                      color: Color(0xFF00D4AA),
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const Text(
                    'Genel Analiz Çıkarılıyor...',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 600),
            transitionBuilder: (child, anim) =>
                FadeTransition(opacity: anim, child: child),
            child: Text(
              _ipuclari[_ipucuIndex],
              key: ValueKey(_ipucuIndex),
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 12,
                height: 1.5,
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

  Widget _buildProviderBadge(String provider, [String? remainingQuota]) {
    final Map<String, Map<String, dynamic>> providerInfo = {
      'gemini': {'label': 'Gemini AI', 'icon': Icons.auto_awesome, 'color': const Color(0xFF4285F4)},
      'groq': {'label': 'Groq (LPU Hızlı)', 'icon': Icons.bolt, 'color': const Color(0xFFF55036)},
      'openrouter': {'label': 'OpenRouter AI', 'icon': Icons.route, 'color': const Color(0xFF8B5CF6)},
    };

    final info = providerInfo[provider.toLowerCase()] ?? {
      'label': '$provider AI',
      'icon': Icons.smart_toy,
      'color': const Color(0xFF00D4AA),
    };

    final color = info['color'] as Color;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withAlpha(15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withAlpha(40)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(info['icon'] as IconData, color: color, size: 16),
              const SizedBox(width: 8),
              Text(
                info['label'] as String,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          if (remainingQuota != null && remainingQuota.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFF0D1117),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: color.withAlpha(50)),
              ),
              child: Row(
                children: [
                  Icon(Icons.speed_rounded, size: 12, color: color.withAlpha(200)),
                  const SizedBox(width: 5),
                  Text(
                    'Kalan: $remainingQuota',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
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

  Widget _buildEmpty() => Container(
    padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
    decoration: BoxDecoration(
      color: const Color(0xFF161B22),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFF30363D)),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.auto_awesome, size: 48, color: Colors.white24),
        const SizedBox(height: 14),
        const Text(
          'Henüz analiz yapılmadı',
          style: TextStyle(color: Colors.white38, fontSize: 13),
        ),
        const SizedBox(height: 18),
        ElevatedButton.icon(
          onPressed: widget.onRefresh,
          icon: const Icon(Icons.play_arrow_rounded, size: 18),
          label: const Text('ANALİZİ BAŞLAT'),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF00D4AA),
            foregroundColor: Colors.black,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      ],
    ),
  );

  Widget _buildError() {
    final err = widget.aiHata ?? '';
    final isKeyError = err.toLowerCase().contains('api key') ||
        err.toLowerCase().contains('leaked') ||
        err.toLowerCase().contains('403') ||
        err.toLowerCase().contains('anahtar') ||
        err.toLowerCase().contains('429') ||
        err.toLowerCase().contains('kota');

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF161B22),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFF4B4B).withAlpha(50)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, size: 42, color: Color(0xFFFF4B4B)),
          const SizedBox(height: 12),
          const Text(
            'Yapay zeka analizi yapılamadı',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 15,
              color: Color(0xFFFF4B4B),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            isKeyError
                ? 'AI API anahtarı kota limitine (429) ulaştı veya tanımlanmadı. Lütfen Ayarlar sayfasından kendi ücretsiz Gemini veya Groq anahtarınızı girin.'
                : err,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white60, fontSize: 12, height: 1.4),
          ),
          const SizedBox(height: 18),
          ElevatedButton.icon(
            onPressed: widget.onRefresh,
            icon: const Icon(Icons.refresh, size: 16),
            label: const Text('Tekrar Dene'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF21262D),
              foregroundColor: Colors.white,
              side: const BorderSide(color: Color(0xFF30363D)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }
}
