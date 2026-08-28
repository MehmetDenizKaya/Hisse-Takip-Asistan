import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'dart:math';
import 'dart:async';
import '../../../../services/api_service.dart';

class DetayIcerik extends StatelessWidget {
  final Map<String, dynamic> detay;
  final VoidCallback onRefresh;

  // Hangi aralıkta olduğumuzu etiket formatı için alıyoruz
  final String? selectedRange;

  const DetayIcerik({
    super.key,
    required this.detay,
    required this.onRefresh,
    this.selectedRange = '1d',
  });

  @override
  Widget build(BuildContext context) {
    final List<num> prices = List<num>.from(detay['grafik_verileri'] ?? []);

    return ListView(
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
      children: [
        // 1. Üst Fiyat & Değişim Başlığı (Seçili Döneme Göre Dinamik Değişim)
        _buildPriceHeader(prices),
        const SizedBox(height: 14),

        // 2. İnteraktif Fiyat Grafiği (Aşağıdan Yukarıya Animasyonlu)
        _buildChart(prices),
        const SizedBox(height: 14),

        // 3. Dönemsel / Anlık Veri Akışı
        _buildAnlikVeriSection(prices),
        const SizedBox(height: 16),

        // 4. Finansal İstatistik Kartları (Soru İşareti & Tooltip Açıklamalı)
        _buildDetailedStatisticsSection(prices),
        const SizedBox(height: 20),

        // 6. Saatlik / Günlük Geçmiş Veri Tablosu
        _buildDataTable(prices),
        const SizedBox(height: 20),

        // 7. Verileri Tazele Butonu
        ElevatedButton.icon(
          onPressed: onRefresh,
          icon: const Icon(Icons.refresh, size: 18),
          label: const Text('VERİLERİ TAZELE', style: TextStyle(fontWeight: FontWeight.bold)),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF00D4AA),
            foregroundColor: Colors.black,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            minimumSize: const Size(double.infinity, 50),
          ),
        ),
      ],
    );
  }

  // ──────────────────────────────────────────────────────────
  // 1. ÜST FİYAT & DEĞİŞİM BAŞLIĞI
  // ──────────────────────────────────────────────────────────
  Widget _buildPriceHeader(List<num> prices) {
    final double sonFiyat = (detay['son_fiyat'] as num?)?.toDouble() ?? 0.0;
    final double rawDegisim = (detay['degisim_yuzdesi'] as num?)?.toDouble() ?? 0.0;
    final double oncekiKapanis = (detay['onceki_kapanis'] as num?)?.toDouble() ?? 0.0;

    double degisim = 0.0;
    double fark = 0.0;

    if (selectedRange == '1d' || prices.isEmpty) {
      degisim = rawDegisim;
      if (oncekiKapanis > 0 && (sonFiyat - oncekiKapanis).abs() > 0.001) {
        fark = sonFiyat - oncekiKapanis;
      } else if (degisim != 0 && sonFiyat > 0) {
        final double prev = sonFiyat / (1.0 + (degisim / 100.0));
        fark = sonFiyat - prev;
      } else {
        fark = 0.0;
      }
    } else {
      // Çoklu gün aralıklarında (7G, 1A, 6A, 1Y)
      if (prices.isNotEmpty) {
        final double basePrice = prices.first.toDouble();
        fark = sonFiyat - basePrice;
        degisim = basePrice > 0 ? (fark / basePrice) * 100.0 : 0.0;
      } else {
        degisim = rawDegisim;
        fark = 0.0;
      }
    }

    final bool isPos = degisim >= 0;
    final Color badgeColor = isPos ? const Color(0xFF00D4AA) : const Color(0xFFFF4B4B);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF161B22),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF30363D)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '₺${sonFiyat.toStringAsFixed(2)}',
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Icon(
                isPos ? Icons.trending_up : Icons.trending_down,
                color: badgeColor,
                size: 16,
              ),
              const SizedBox(width: 4),
              Text(
                '${isPos ? '+' : '-'}₺${fark.abs().toStringAsFixed(2)} (${isPos ? '+' : ''}${degisim.toStringAsFixed(2)}%)',
                style: TextStyle(
                  color: badgeColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────────────
  // 2. İNTERAKTİF FİYAT GRAFİĞİ (AŞAĞIDAN YUKARIYA ANİMASYONLU)
  // ──────────────────────────────────────────────────────────
  Widget _buildChart(List<num> prices) {
    final List<dynamic> tsRaw = detay['grafik_timestamps'] ?? [];
    final List<Map<String, dynamic>> tableRows = _extractTableRows(prices);
    final String range = selectedRange ?? '1d';
    final String chartKey = '${range}_${prices.length}_${prices.isNotEmpty ? prices.first : 0}_${prices.isNotEmpty ? prices.last : 0}';

    final double degisimYuzdesi = (detay['degisim_yuzdesi'] as num?)?.toDouble() ?? 0.0;
    final double sonFiyat = (detay['son_fiyat'] as num?)?.toDouble() ?? 0.0;
    final double oncekiKapanis = (detay['onceki_kapanis'] as num?)?.toDouble() ?? sonFiyat;
    final bool isPositive = range == '1d'
        ? (degisimYuzdesi >= 0 || (oncekiKapanis > 0 && sonFiyat >= oncekiKapanis))
        : (prices.length >= 2 ? prices.last >= prices.first : true);

    return AnimatedPriceChart(
      key: ValueKey(chartKey),
      prices: prices,
      tsRaw: tsRaw,
      tableRows: tableRows,
      selectedRange: range,
      isPositive: isPositive,
    );
  }
}

// ──────────────────────────────────────────────────────────
// ANİMASYONLU FİYAT GRAFİĞİ BİLEŞENİ
// ──────────────────────────────────────────────────────────
class AnimatedPriceChart extends StatefulWidget {
  final List<num> prices;
  final List<dynamic> tsRaw;
  final List<Map<String, dynamic>> tableRows;
  final String selectedRange;
  final bool isPositive;

  const AnimatedPriceChart({
    super.key,
    required this.prices,
    required this.tsRaw,
    required this.tableRows,
    required this.selectedRange,
    required this.isPositive,
  });

  @override
  State<AnimatedPriceChart> createState() => _AnimatedPriceChartState();
}

class _AnimatedPriceChartState extends State<AnimatedPriceChart>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _animation = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    );
    _animController.forward();
  }

  @override
  void didUpdateWidget(covariant AnimatedPriceChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedRange != widget.selectedRange) {
      _animController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prices = widget.prices;
    if (prices.isEmpty) {
      return Container(
        height: 200,
        decoration: BoxDecoration(
          color: const Color(0xFF161B22),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF30363D)),
        ),
        child: const Center(
          child: Text('Grafik verisi yüklenemedi', style: TextStyle(color: Colors.white38)),
        ),
      );
    }

    final double minY = prices.reduce((a, b) => a < b ? a : b).toDouble();
    final double maxY = prices.reduce((a, b) => a > b ? a : b).toDouble();

    final isUp = widget.selectedRange == '1d'
        ? widget.isPositive
        : (prices.length >= 2 ? prices.last >= prices.first : true);
    final chartColor = isUp ? const Color(0xFF00D4AA) : const Color(0xFFFF4B4B);

    final List<dynamic> tsRaw = widget.tsRaw;
    final int count = prices.length;

    double diff = maxY - minY;
    if (diff <= 0.0001) diff = 1.0;
    // 5 eşit aralıklı seviye: minY, 25%, 50%, 75%, maxY
    final double step = diff / 4.0;

    int intervalStep = max(1, (count / 5).floor());
    if (widget.selectedRange == '1d' && count <= 9) {
      intervalStep = 1;
    }

    const aylar = ['Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'];
    const gunler = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];

    final tableRows = widget.tableRows;

    return AnimatedBuilder(
      animation: _animation,
      builder: (context, _) {
        final double progress = _animation.value;

        // Spotları aşağıdan yukarıya doğru animasyonla yükselt
        final List<FlSpot> animatedSpots = [];
        for (int i = 0; i < prices.length; i++) {
          final double targetY = prices[i].toDouble();
          final double animatedY = minY + (targetY - minY) * progress;
          animatedSpots.add(FlSpot(i.toDouble(), animatedY));
        }

        return Container(
          padding: const EdgeInsets.fromLTRB(10, 14, 12, 10),
          height: 255,
          decoration: BoxDecoration(
            color: const Color(0xFF161B22),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFF30363D)),
          ),
          child: LineChart(
            LineChartData(
              minX: 0,
              maxX: max(0, prices.length - 1).toDouble(),
              minY: minY,
              maxY: maxY,
              lineTouchData: LineTouchData(
                getTouchedSpotIndicator: (LineChartBarData barData, List<int> spotIndexes) {
                  return spotIndexes.map((spotIndex) {
                    return TouchedSpotIndicatorData(
                      FlLine(
                        color: chartColor.withAlpha(90),
                        strokeWidth: 0.8,
                        dashArray: [4, 4],
                      ),
                      const FlDotData(show: false),
                    );
                  }).toList();
                },
                touchTooltipData: LineTouchTooltipData(
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  getTooltipColor: (_) => const Color(0xFF0D1117),
                  tooltipBorder: BorderSide(color: chartColor.withAlpha(120)),
                  getTooltipItems: (touchedSpots) {
                    return touchedSpots.map((spot) {
                      final idx = spot.x.toInt();
                      String timeStr = '';
                      if (widget.selectedRange == '1d') {
                        if (idx >= 0 && idx < tableRows.length) {
                          timeStr = ' (${tableRows[idx]['tarih']})';
                        } else if (idx >= 0 && idx < tsRaw.length && tsRaw[idx] is num) {
                          final dt = DateTime.fromMillisecondsSinceEpoch((tsRaw[idx] as num).toInt() * 1000);
                          timeStr = ' (${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')})';
                        }
                      } else if (idx >= 0 && idx < tsRaw.length && tsRaw[idx] is num) {
                        final dt = DateTime.fromMillisecondsSinceEpoch((tsRaw[idx] as num).toInt() * 1000);
                        timeStr = ' (${dt.day}/${dt.month})';
                      }
                      final realY = (idx >= 0 && idx < prices.length) ? prices[idx].toDouble() : spot.y;
                      return LineTooltipItem(
                        '₺${realY.toStringAsFixed(2)}$timeStr',
                        const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                      );
                    }).toList();
                  },
                ),
              ),
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                horizontalInterval: step > 0 ? step : 1.0,
                getDrawingHorizontalLine: (val) {
                  return FlLine(
                    color: const Color(0xFF30363D).withAlpha(50),
                    strokeWidth: 1.0,
                    dashArray: [5, 5],
                  );
                },
              ),
              titlesData: FlTitlesData(
                show: true,
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 52,
                    interval: step > 0 ? step : 1.0,
                    getTitlesWidget: (val, _) {
                      // 5 ana seviyeyi (minY, 25%, 50%, 75%, maxY) göster
                      if (val < minY - 0.001 || val > maxY + 0.001) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Text(
                          val.toStringAsFixed(2),
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.white54,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 26,
                    interval: intervalStep.toDouble(),
                    getTitlesWidget: (val, _) {
                      final idx = val.round();
                      if ((val - idx).abs() > 0.05) return const SizedBox.shrink();
                      if (idx < 0 || idx >= count) return const SizedBox.shrink();

                      String label = '';
                      if (widget.selectedRange == '1d') {
                        if (idx < tableRows.length) {
                          label = tableRows[idx]['tarih']?.toString() ?? '';
                        } else if (idx < tsRaw.length && tsRaw[idx] is num) {
                          final dt = DateTime.fromMillisecondsSinceEpoch((tsRaw[idx] as num).toInt() * 1000);
                          label = '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
                        } else {
                          label = '${(10 + idx).clamp(10, 18).toString().padLeft(2, '0')}:30';
                        }
                      } else if (widget.selectedRange == '5d' || widget.selectedRange == '7d') {
                        if (idx < tsRaw.length && tsRaw[idx] is num) {
                          final date = DateTime.fromMillisecondsSinceEpoch((tsRaw[idx] as num).toInt() * 1000);
                          label = gunler[date.weekday - 1];
                        }
                      } else if (widget.selectedRange == '1mo' || widget.selectedRange == '6mo') {
                        if (idx < tsRaw.length && tsRaw[idx] is num) {
                          final date = DateTime.fromMillisecondsSinceEpoch((tsRaw[idx] as num).toInt() * 1000);
                          label = '${date.day} ${aylar[date.month - 1]}';
                        }
                      } else if (widget.selectedRange == '1y') {
                        if (idx < tsRaw.length && tsRaw[idx] is num) {
                          final date = DateTime.fromMillisecondsSinceEpoch((tsRaw[idx] as num).toInt() * 1000);
                          label = aylar[date.month - 1];
                        }
                      } else {
                        if (idx < tsRaw.length && tsRaw[idx] is num) {
                          final date = DateTime.fromMillisecondsSinceEpoch((tsRaw[idx] as num).toInt() * 1000);
                          label = '${date.day}/${date.month}';
                        }
                      }

                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          label,
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.white54,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              borderData: FlBorderData(show: false),
              lineBarsData: [
                LineChartBarData(
                  spots: animatedSpots,
                  isCurved: true,
                  curveSmoothness: 0.25,
                  color: chartColor,
                  barWidth: 2.2,
                  isStrokeCapRound: true,
                  dotData: const FlDotData(show: false),
                  belowBarData: BarAreaData(
                    show: true,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        chartColor.withAlpha(50),
                        chartColor.withAlpha(0),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

extension on DetayIcerik {

  // ──────────────────────────────────────────────────────────
  // 3. GRAFİK ALTI DÖNEMSEL / ANLIK VERİ AKIŞI
  // ──────────────────────────────────────────────────────────
  Widget _buildAnlikVeriSection(List<num> prices) {
    final double sonFiyat = (detay['son_fiyat'] as num?)?.toDouble() ?? 0.0;
    final double acilis = (detay['acilis'] as num?)?.toDouble() ?? sonFiyat;

    String startTitle = 'BUGÜN AÇILIŞ';
    String endTitle = 'AÇILIŞTAN';
    double startPrice = acilis;

    if (selectedRange == '1d' || prices.isEmpty) {
      startTitle = 'BUGÜN AÇILIŞ';
      endTitle = 'AÇILIŞTAN';
      startPrice = acilis;
    } else if (selectedRange == '5d' || selectedRange == '7d') {
      startTitle = 'HAFTA BAŞI';
      endTitle = 'HAFTALIK FARK';
      startPrice = prices.first.toDouble();
    } else if (selectedRange == '1mo') {
      startTitle = 'AY BAŞI';
      endTitle = 'AYLIK FARK';
      startPrice = prices.first.toDouble();
    } else if (selectedRange == '6mo') {
      startTitle = '6 AY ÖNCE';
      endTitle = '6 AYLIK FARK';
      startPrice = prices.first.toDouble();
    } else if (selectedRange == '1y') {
      startTitle = 'YIL BAŞI';
      endTitle = 'YILLIK FARK';
      startPrice = prices.first.toDouble();
    }

    // Seçili dönemin başlangıcına göre net değişim
    final double fark = sonFiyat - startPrice;
    final double yuzde = startPrice > 0 ? (fark / startPrice) * 100 : 0.0;
    final bool isPos = fark >= 0;
    final Color seansColor = isPos ? const Color(0xFF00D4AA) : const Color(0xFFFF4B4B);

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
              const Icon(Icons.sensors_rounded, color: Color(0xFF00D4AA), size: 17),
              const SizedBox(width: 6),
              Text(
                selectedRange == '1d' ? 'ANLIK VERİ' : 'DÖNEMSEL FİYAT AKIŞI',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 3 Kare Düzeni: 1. Başlangıç Fiyatı → 2. Anlık Fiyat → 3. Net Dönem Farkı
          Row(
            children: [
              Expanded(
                child: _flowItem(
                  title: startTitle,
                  value: '₺${startPrice.toStringAsFixed(2)}',
                  subtitle: '',
                  color: const Color(0xFFE6EDF3),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Icon(Icons.arrow_forward_ios, size: 12, color: Colors.white24),
              ),
              Expanded(
                child: _flowItem(
                  title: 'ANLIK FİYAT',
                  value: '₺${sonFiyat.toStringAsFixed(2)}',
                  subtitle: '',
                  color: Colors.white,
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Icon(Icons.arrow_forward_ios, size: 12, color: Colors.white24),
              ),
              Expanded(
                child: _flowItem(
                  title: endTitle,
                  value: '${isPos ? '+' : '-'}₺${fark.abs().toStringAsFixed(2)}',
                  subtitle: '${isPos ? '+' : ''}${yuzde.toStringAsFixed(2)}%',
                  color: seansColor,
                  isHighlighted: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _flowItem({
    required String title,
    required String value,
    required String subtitle,
    required Color color,
    bool isHighlighted = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: isHighlighted ? color.withAlpha(15) : const Color(0xFF0D1117),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isHighlighted ? color.withAlpha(60) : const Color(0xFF30363D),
          width: isHighlighted ? 1.0 : 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 9, color: Colors.white38, fontWeight: FontWeight.bold),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: color,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 9, color: Colors.white38),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────────────
  // 5. TÜM FİNANSAL İSTATİSTİK BARLARI (SORU İŞARETİ AÇIKLAMALI)
  // ──────────────────────────────────────────────────────────
  Widget _buildDetailedStatisticsSection(List<num> prices) {
    final bool is1D = selectedRange == '1d';
    final double sonFiyat = (detay['son_fiyat'] as num?)?.toDouble() ?? 0.0;
    final double acilis = (detay['acilis'] as num?)?.toDouble() ?? sonFiyat;
    final double oncekiKapanis = (detay['onceki_kapanis'] as num?)?.toDouble() ?? sonFiyat;

    final double enYuksek = prices.isNotEmpty
        ? prices.reduce((a, b) => a > b ? a : b).toDouble()
        : ((detay['yuksek'] as num?)?.toDouble() ?? sonFiyat);
    final double enDusuk = prices.isNotEmpty
        ? prices.reduce((a, b) => a < b ? a : b).toDouble()
        : ((detay['dusuk'] as num?)?.toDouble() ?? sonFiyat);

    final dynamic hacim = detay['hacim'];
    final dynamic ortHacim = detay['ortalama_hacim'];
    final double piyasaDegeri = (detay['piyasa_degeri'] as num?)?.toDouble() ?? 0.0;
    final double fk = (detay['fk_orani'] as num?)?.toDouble() ?? 0.0;
    final double pddd = (detay['pddd_orani'] as num?)?.toDouble() ?? 0.0;
    final double eps = (detay['hisse_basi_kar'] as num?)?.toDouble() ?? 0.0;
    final double temettu = (detay['temettu_verimi'] as num?)?.toDouble() ?? 0.0;

    String hacimLabel = 'Günlük Hacim';
    if (selectedRange == '5d' || selectedRange == '7d') {
      hacimLabel = 'Haftalık Hacim';
    } else if (selectedRange == '1mo') {
      hacimLabel = 'Aylık Hacim';
    } else if (selectedRange == '6mo') {
      hacimLabel = '6 Aylık Hacim';
    } else if (selectedRange == '1y') {
      hacimLabel = 'Yıllık Hacim';
    }

    final String fkDisplay;
    if (fk > 0) {
      fkDisplay = fk.toStringAsFixed(2);
    } else if (eps < 0) {
      fkDisplay = 'Zararda';
    } else {
      fkDisplay = '-';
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
          Row(
            children: [
              const Icon(Icons.dashboard_outlined, color: Color(0xFF00D4AA), size: 18),
              const SizedBox(width: 8),
              const Text(
                'FİNANSAL & TEKNİK İSTATİSTİKLER',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                  color: Colors.white,
                ),
              ),
              const Spacer(),
              const Text(
                '? basılı tut',
                style: TextStyle(fontSize: 10, color: Colors.white38),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 1D ise Günlük Açılış/Kapanış/Yüksek/Düşük, Değilse Dönem Yüksek/Düşük
          if (is1D) ...[
            // 1. Satır: Açılış & Önceki Kapanış
            Row(
              children: [
                Expanded(
                  child: _statTileWithTooltip(
                    label: 'Açılış',
                    value: '₺${acilis.toStringAsFixed(2)}',
                    accentColor: const Color(0xFFE6EDF3),
                    description: 'Günün ilk gerçekleşen işlem fiyatıdır.',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _statTileWithTooltip(
                    label: 'Önceki Kapanış',
                    value: '₺${oncekiKapanis.toStringAsFixed(2)}',
                    accentColor: const Color(0xFF8B949E),
                    description: 'Bir önceki seans gününün son kapanış fiyatıdır. Günlük % değişim bu fiyata göre hesaplanır.',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // 2. Satır: Gün İçi Yüksek & Düşük
            Row(
              children: [
                Expanded(
                  child: _statTileWithTooltip(
                    label: 'Gün İçi Yüksek',
                    value: '₺${enYuksek.toStringAsFixed(2)}',
                    accentColor: const Color(0xFF00D4AA),
                    description: 'Hissenin gün içinde ulaştığı en yüksek zirve fiyattır.',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _statTileWithTooltip(
                    label: 'Gün İçi Düşük',
                    value: '₺${enDusuk.toStringAsFixed(2)}',
                    accentColor: const Color(0xFFFF4B4B),
                    description: 'Hissenin gün içinde gördüğü en düşük dip fiyattır.',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ] else ...[
            // 1D Değilse: Dönem En Yüksek & Dönem En Düşük
            Row(
              children: [
                Expanded(
                  child: _statTileWithTooltip(
                    label: 'Dönem En Yüksek',
                    value: '₺${enYuksek.toStringAsFixed(2)}',
                    accentColor: const Color(0xFF00D4AA),
                    description: 'Seçili zaman aralığında hissenin ulaştığı en yüksek zirve fiyattır.',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _statTileWithTooltip(
                    label: 'Dönem En Düşük',
                    value: '₺${enDusuk.toStringAsFixed(2)}',
                    accentColor: const Color(0xFFFF4B4B),
                    description: 'Seçili zaman aralığında hissenin gördüğü en düşük dip fiyattır.',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],

          // 3. Satır: Hacim & Ortalama Hacim (Filtreye göre dinamik başlık)
          Row(
            children: [
              Expanded(
                child: _statTileWithTooltip(
                  label: hacimLabel,
                  value: _formatVolume(hacim),
                  accentColor: const Color(0xFF38BDF8),
                  description: 'Seçili periyotta el değiştiren toplam hisse adedidir. Yüksek hacim piyasa ilgisini ve likiditeyi gösterir.',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _statTileWithTooltip(
                  label: '10G Ort. Hacim',
                  value: _formatVolume(ortHacim),
                  accentColor: const Color(0xFF818CF8),
                  description: 'Son 10 seans günündeki günlük ortalama işlem hacmidir. Günlük hacimle kıyaslanarak olağandışı hareketler tespit edilir.',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // 4. Satır: Piyasa Değeri & F/K Oranı
          Row(
            children: [
              Expanded(
                child: _statTileWithTooltip(
                  label: 'Piyasa Değeri',
                  value: _formatMarketCap(piyasaDegeri),
                  accentColor: const Color(0xFFFBBF24),
                  description: 'Şirketin tüm hisselerinin toplam piyasa değeridir (Hisse Fiyatı x Toplam Hisse Adedi). Şirket büyüklüğünü belirtir.',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _statTileWithTooltip(
                  label: 'F/K Oranı (P/E)',
                  value: fkDisplay,
                  accentColor: const Color(0xFFA78BFA),
                  description: 'Fiyat / Kazanç oranıdır. Şirket son 12 ayda net zarar ettiyse F/K hesaplanamaz ve "Zararda" olarak görünür.',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // 5. Satır: PD/DD & Hisse Başı Kâr
          Row(
            children: [
              Expanded(
                child: _statTileWithTooltip(
                  label: 'PD/DD Oranı',
                  value: pddd > 0 ? pddd.toStringAsFixed(2) : '-',
                  accentColor: const Color(0xFF34D399),
                  description: 'Piyasa Değeri / Defter Değeri oranıdır. Şirket piyasa değerinin özkaynaklarına oranını gösterir. 1.0 altı defter değerinin altında fiyatlandığını gösterir.',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _statTileWithTooltip(
                  label: 'Hisse Başı Kâr (EPS)',
                  value: eps != 0 ? '₺${eps.toStringAsFixed(2)}' : '-',
                  accentColor: eps < 0 ? const Color(0xFFFF4B4B) : const Color(0xFFF472B6),
                  description: 'Şirketin son 12 ayda her 1 hisse senedi için ürettiği net kâr (veya zarar) miktarıdır.',
                ),
              ),
            ],
          ),
          if (temettu > 0) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _statTileWithTooltip(
                    label: 'Temettü Verimi',
                    value: '%${temettu.toStringAsFixed(2)}',
                    accentColor: const Color(0xFF00D4AA),
                    description: 'Hisse başına dağıtılan yıllık net temettünün güncel hisse fiyatına oranıdır.',
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _statTileWithTooltip({
    required String label,
    required String value,
    required Color accentColor,
    required String description,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1117),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF30363D), width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(fontSize: 10, color: Colors.white38, fontWeight: FontWeight.w500),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Tooltip(
                message: description,
                preferBelow: false,
                verticalOffset: 12,
                triggerMode: TooltipTriggerMode.tap,
                showDuration: const Duration(seconds: 4),
                margin: const EdgeInsets.symmetric(horizontal: 24),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E2633),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFF00D4AA).withAlpha(100), width: 1),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(180),
                      blurRadius: 10,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                textStyle: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  height: 1.35,
                ),
                child: const Padding(
                  padding: EdgeInsets.only(left: 4),
                  child: Icon(
                    Icons.help_outline_rounded,
                    size: 14,
                    color: Color(0xFF00D4AA),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: accentColor,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }



  // ──────────────────────────────────────────────────────────
  // 7. SAATLİK / GÜNLÜK GEÇMİŞ VERİ TABLOSU
  // ──────────────────────────────────────────────────────────
  List<Map<String, dynamic>> _extractTableRows(List<num> prices) {
    final rawTablo = detay['tablo_verileri'];
    if (rawTablo is List && rawTablo.isNotEmpty) {
      final List<Map<String, dynamic>> result = [];
      for (final item in rawTablo) {
        if (item is Map) {
          result.add(Map<String, dynamic>.from(item));
        }
      }
      if (result.isNotEmpty) {
        if (selectedRange == '1d') {
          return _normalize1DTableRows(result, prices);
        }
        return result.reversed.toList();
      }
    }

    final List<dynamic> tsRaw = detay['grafik_timestamps'] ?? [];
    final List<Map<String, dynamic>> rows = [];
    const aylar = ['Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'];

    for (int i = 0; i < prices.length; i++) {
      final double price = prices[i].toDouble();
      double degisim = 0.0;
      if (i > 0) {
        final prev = prices[i - 1].toDouble();
        if (prev > 0) {
          degisim = ((price - prev) / prev) * 100;
        }
      }

      String dateStr = '-';
      if (i < tsRaw.length && tsRaw[i] is num) {
        final dt = DateTime.fromMillisecondsSinceEpoch((tsRaw[i] as num).toInt() * 1000);
        if (selectedRange == '1d') {
          dateStr = '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
        } else if (selectedRange == '5d' || selectedRange == '7d') {
          dateStr = '${dt.day} ${aylar[dt.month - 1]} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
        } else {
          dateStr = '${dt.day} ${aylar[dt.month - 1]} ${dt.year}';
        }
      } else {
        dateStr = '#${i + 1}';
      }

      rows.add({
        'tarih': dateStr,
        'fiyat': price,
        'degisim': degisim,
        'hacim': detay['hacim'] ?? 0,
      });
    }

    if (selectedRange == '1d') {
      return _normalize1DTableRows(rows, prices);
    }
    return rows.reversed.toList();
  }

  List<Map<String, dynamic>> _normalize1DTableRows(
    List<Map<String, dynamic>> rawRows,
    List<num> prices,
  ) {
    final double acilisFiyat = (detay['acilis'] as num?)?.toDouble() ??
        (prices.isNotEmpty ? prices.first.toDouble() : 0.0);
    final List<Map<String, dynamic>> cleaned = [];
    final Set<String> seenHours = {};

    for (int i = 0; i < rawRows.length; i++) {
      final row = rawRows[i];
      String t = (row['tarih'] ?? '').toString().trim();
      final double fiyat = (row['fiyat'] as num?)?.toDouble() ?? 0.0;
      final dynamic hacim = row['hacim'];

      // 10:30 ile 18:30 arasındaki BIST seans saatlerine eşle
      if (t.contains(':')) {
        final parts = t.split(':');
        final int h = int.tryParse(parts[0]) ?? 10;
        final int m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 30) : 30;

        if (h < 10 || (h == 10 && m < 30)) {
          t = '10:30';
        } else if (h > 18 || (h == 18 && m >= 15)) {
          t = '18:30';
        } else {
          t = '${h.toString().padLeft(2, '0')}:30';
        }
      } else {
        t = i == 0 ? '10:30' : '${(10 + i).clamp(10, 18).toString().padLeft(2, '0')}:30';
      }

      double degisim = (row['degisim'] as num?)?.toDouble() ?? 0.0;
      if (acilisFiyat > 0 && fiyat > 0) {
        degisim = ((fiyat - acilisFiyat) / acilisFiyat) * 100;
      }

      if (!seenHours.contains(t)) {
        seenHours.add(t);
        cleaned.add({
          'tarih': t,
          'fiyat': fiyat,
          'degisim': degisim,
          'hacim': hacim ?? 0,
        });
      } else {
        // En güncel fiyatı güncelle
        final existingIdx = cleaned.indexWhere((e) => e['tarih'] == t);
        if (existingIdx != -1 && fiyat > 0) {
          cleaned[existingIdx]['fiyat'] = fiyat;
          cleaned[existingIdx]['degisim'] = degisim;
          if (hacim != null) cleaned[existingIdx]['hacim'] = hacim;
        }
      }
    }

    // İlk kaydın her zaman 10:30 olmasını sağla
    if (cleaned.isNotEmpty && cleaned.first['tarih'] != '10:30') {
      cleaned.first['tarih'] = '10:30';
    }

    return cleaned;
  }

  Widget _buildDataTable(List<num> prices) {
    final rows = _extractTableRows(prices);
    if (rows.isEmpty) return const SizedBox.shrink();

    final bool is1D = selectedRange == '1d';
    final String timeHeader = is1D ? 'SAAT' : 'TARİH';
    final String sonSaat = (is1D && rows.isNotEmpty) ? rows.last['tarih']?.toString() ?? '' : '';

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF161B22),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF30363D)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Row(
              children: [
                const Icon(Icons.table_chart_outlined, size: 18, color: Color(0xFF00D4AA)),
                const SizedBox(width: 8),
                Text(
                  is1D && sonSaat.isNotEmpty
                      ? 'SAATLİK DEĞİŞİM (10:30 - $sonSaat)'
                      : (is1D ? 'GÜN İÇİ SAATLİK DEĞİŞİM' : 'GEÇMİŞ VERİ TABLOSU'),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFF30363D)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            color: const Color(0xFF0D1117).withAlpha(150),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(timeHeader, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white38)),
                ),
                const Expanded(
                  flex: 3,
                  child: Text('FİYAT', textAlign: TextAlign.right, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white38)),
                ),
                const Expanded(
                  flex: 3,
                  child: Text('DEĞİŞİM', textAlign: TextAlign.right, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white38)),
                ),
                const Expanded(
                  flex: 2,
                  child: Text('HACİM', textAlign: TextAlign.right, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white38)),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFF30363D)),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: rows.length > 50 ? 50 : rows.length,
            separatorBuilder: (c, i) => const Divider(height: 1, color: Color(0xFF21262D)),
            itemBuilder: (context, index) {
              final row = rows[index];
              final double fiyat = (row['fiyat'] as num?)?.toDouble() ?? 0.0;
              final double degisim = (row['degisim'] as num?)?.toDouble() ?? 0.0;
              final bool isPos = degisim > 0.0001;
              final bool isNeg = degisim < -0.0001;
              final Color degisimColor = isPos
                  ? const Color(0xFF00D4AA)
                  : (isNeg ? const Color(0xFFFF4B4B) : Colors.white60);

              final dynamic vol = row['hacim'];

              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                color: index % 2 == 1 ? const Color(0xFF13171F) : Colors.transparent,
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Text(
                        row['tarih']?.toString() ?? '-',
                        style: const TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w500),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text(
                        '₺${fiyat.toStringAsFixed(2)}',
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: degisimColor.withAlpha(20),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              '${isPos ? '+' : ''}${degisim.toStringAsFixed(2)}%',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: degisimColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        _formatVolume(vol),
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontSize: 11, color: Colors.white38),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  String _formatVolume(dynamic v) {
    if (v == null) return '-';
    final n = (v as num).toDouble();
    if (n <= 0) return '-';
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return n.toStringAsFixed(0);
  }

  String _formatMarketCap(double v) {
    if (v <= 0) return '-';
    if (v >= 1000000000) return '₺${(v / 1000000000).toStringAsFixed(2)} Mr';
    if (v >= 1000000) return '₺${(v / 1000000).toStringAsFixed(2)} Mn';
    return '₺${v.toStringAsFixed(0)}';
  }
}

// ──────────────────────────────────────────────────────────
// 6. YAPAY ZEKA HİSSE ASİSTANI & SORU-CEVAP ALANI
// ──────────────────────────────────────────────────────────
class HisseAiAsistaniSection extends StatefulWidget {
  final Map<String, dynamic> detay;
  final bool isAnalyzing;

  const HisseAiAsistaniSection({
    super.key,
    required this.detay,
    this.isAnalyzing = false,
  });

  @override
  State<HisseAiAsistaniSection> createState() => _HisseAiAsistaniSectionState();
}

class _HisseAiAsistaniSectionState extends State<HisseAiAsistaniSection> {
  final TextEditingController _soruCtrl = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  bool _yukleniyor = false;
  String? _cevap;
  String? _sorulanSoru;
  String? _provider;
  String? _remainingQuota;
  String? _hata;

  int _hintIndex = 0;
  Timer? _hintTimer;

  final List<String> _ornekSorular = [
    'Teknik görünüm ve momentum nasıl?',
    'Destek ve direnç seviyeleri neler?',
    'F/K ve PD/DD oranları ne anlatıyor?',
    'Son hacim ve para girişi trendi nasıl?',
    'Genel risk ve kârlılık analizi...',
    'Günün seans açılışını yorumlar mısın?',
  ];

  @override
  void initState() {
    super.initState();
    _hintTimer = Timer.periodic(const Duration(milliseconds: 3200), (timer) {
      if (mounted) {
        setState(() {
          _hintIndex = (_hintIndex + 1) % _ornekSorular.length;
        });
      }
    });
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    _soruCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _soruSor(String soru) async {
    if (widget.isAnalyzing) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Genel hisse analizi tamamlanırken lütfen bekleyiniz...'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }
    if (soru.trim().isEmpty || _yukleniyor) return;

    final sembol = (widget.detay['sembol'] ?? '').toString();
    _focusNode.unfocus();

    setState(() {
      _yukleniyor = true;
      _hata = null;
      _sorulanSoru = soru.trim();
      _soruCtrl.text = soru.trim();
    });

    try {
      final res = await ApiService.sendAiChat(soru.trim(), sembol);
      if (mounted) {
        setState(() {
          _cevap = res['cevap']?.toString() ?? 'Yanıt alınamadı.';
          _provider = res['provider']?.toString();
          _remainingQuota = res['remaining_quota']?.toString();
          _yukleniyor = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _hata = e.toString();
          _yukleniyor = false;
        });
      }
    }
  }

  void _temizle() {
    setState(() {
      _cevap = null;
      _sorulanSoru = null;
      _hata = null;
      _provider = null;
      _remainingQuota = null;
      _soruCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final sembol = (widget.detay['sembol'] ?? '').toString().replaceAll('.IS', '');
    final bool isBlocked = widget.isAnalyzing || _yukleniyor;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF161B22),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _cevap != null ? const Color(0xFF00D4AA).withAlpha(90) : const Color(0xFF30363D),
          width: _cevap != null ? 1.2 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Başlık ve Üst Bar
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFF00D4AA).withAlpha(25),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.help_outline_rounded, color: Color(0xFF00D4AA), size: 18),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$sembol YARDIM',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                    color: Colors.white,
                  ),
                ),
              ),
              if (_cevap != null && !_yukleniyor)
                InkWell(
                  onTap: _temizle,
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF21262D),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFF30363D)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.refresh, size: 12, color: Colors.white60),
                        SizedBox(width: 4),
                        Text('Temizle', style: TextStyle(fontSize: 10, color: Colors.white70)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),

          // Soru Yazma Kutusu (Dinamik Dönen Örnek Soru İpuçları)
          Row(
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D1117),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF30363D)),
                  ),
                  child: TextField(
                    controller: _soruCtrl,
                    focusNode: _focusNode,
                    style: const TextStyle(fontSize: 13, color: Colors.white),
                    textInputAction: TextInputAction.send,
                    onSubmitted: (val) => _soruSor(val),
                    decoration: InputDecoration(
                      hintText: widget.isAnalyzing
                          ? 'Analiz tamamlanıyor, lütfen bekleyiniz...'
                          : _ornekSorular[_hintIndex],
                      hintStyle: TextStyle(
                        fontSize: 12,
                        color: widget.isAnalyzing ? const Color(0xFF00D4AA).withAlpha(150) : Colors.white38,
                      ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      isDense: true,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: isBlocked ? const Color(0xFF21262D) : const Color(0xFF00D4AA),
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  onTap: isBlocked ? () => _soruSor(_soruCtrl.text) : () => _soruSor(_soruCtrl.text),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    child: _yukleniyor
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xFF00D4AA),
                            ),
                          )
                        : Icon(
                            Icons.send_rounded,
                            color: isBlocked ? Colors.white38 : Colors.black,
                            size: 20,
                          ),
                  ),
                ),
              ),
            ],
          ),

          // AI Cevap Kartı veya Yükleniyor Durumu
          if (_yukleniyor) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF0D1117),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF00D4AA).withAlpha(60)),
              ),
              child: const Row(
                children: [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF00D4AA)),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Yapay zeka verileri analiz ediyor...',
                      style: TextStyle(fontSize: 12, color: Color(0xFF00D4AA)),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (_hata != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFF4B4B).withAlpha(15),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFF4B4B).withAlpha(60)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline, color: Color(0xFFFF4B4B), size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _hata!,
                      style: const TextStyle(fontSize: 11, color: Color(0xFFFF4B4B)),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (_cevap != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF0D1117),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF30363D)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_sorulanSoru != null) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.help_outline_rounded, size: 14, color: Color(0xFF00D4AA)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _sorulanSoru!,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF00D4AA),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Divider(height: 1, color: Color(0xFF21262D)),
                    const SizedBox(height: 10),
                  ],
                  Text(
                    _cevap!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.white,
                      height: 1.45,
                    ),
                  ),
                  if (_provider != null && _provider!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        const Icon(Icons.auto_awesome, size: 11, color: Color(0xFF00D4AA)),
                        const SizedBox(width: 4),
                        Text(
                          '${_provider!.toUpperCase()} Analizi${_remainingQuota != null && _remainingQuota!.isNotEmpty ? ' • Kalan: $_remainingQuota' : ''}',
                          style: const TextStyle(fontSize: 9, color: Colors.white54, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],

          const SizedBox(height: 10),
          // SPK Bilgilendirme Notu
          const Row(
            children: [
              Icon(Icons.info_outline, size: 11, color: Colors.white24),
              SizedBox(width: 5),
              Expanded(
                child: Text(
                  'Yapay zeka analizleri yalnızca bilgilendirme amaçlı olup yatırım tavsiyesi değildir.',
                  style: TextStyle(fontSize: 9, color: Colors.white24),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
