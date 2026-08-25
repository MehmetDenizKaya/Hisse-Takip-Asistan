import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';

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
      padding: const EdgeInsets.all(16),
      children: [
        _buildChart(prices),
        const SizedBox(height: 16),
        _buildMetricsRow(prices),
        const SizedBox(height: 20),
        _buildDataTable(prices),
        const SizedBox(height: 20),
        ElevatedButton(
          onPressed: onRefresh,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF00D4AA),
            foregroundColor: Colors.black,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            minimumSize: const Size(double.infinity, 50),
          ),
          child: const Text('VERİLERİ TAZELE', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildChart(List<num> prices) {
    if (prices.isEmpty) {
      return Container(
        height: 200,
        decoration: BoxDecoration(
          color: const Color(0xFF161B22),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF30363D)),
        ),
        child: const Center(child: Text('Grafik verisi yok', style: TextStyle(color: Colors.white38))),
      );
    }

    final minY = prices.reduce((a, b) => a < b ? a : b).toDouble();
    final maxY = prices.reduce((a, b) => a > b ? a : b).toDouble();

    final isUp = prices.length >= 2 ? prices.last >= prices.first : true;
    final chartColor = isUp ? const Color(0xFF00D4AA) : const Color(0xFFFF4B4B);

    final List<dynamic> tsRaw = detay['grafik_timestamps'] ?? [];
    final int count = prices.length;
    
    // Yatay 6 çizgi için aralık: En üst (1), En alt (1) ve ortada 4 eşit aralıklı çizgi
    // Toplam 5 aralık (interval) = 6 çizgi
    double diff = maxY - minY;
    if (diff <= 0.0001) diff = 1.0;
    final double horizontalInterval = diff / 5.0;

    // X Ekseni aralığı (5 etiket göstermek için)
    int intervalStep = (count / 5).floor();
    if (intervalStep < 1) intervalStep = 1;

    const aylar = ['Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'];
    const gunler = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];

    return Container(
      padding: const EdgeInsets.all(10),
      height: 250,
      decoration: BoxDecoration(
        color: const Color(0xFF161B22),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF30363D)),
      ),
      child: LineChart(
        LineChartData(
          minY: minY,
          maxY: maxY,
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipColor: (_) => const Color(0xFF0D1117),
              tooltipBorder: BorderSide(color: chartColor.withAlpha(100)),
              getTooltipItems: (touchedSpots) {
                return touchedSpots.map((spot) {
                  return LineTooltipItem(
                    '₺${spot.y.toStringAsFixed(2)}',
                    const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                  );
                }).toList();
              },
            ),
          ),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: horizontalInterval,
            getDrawingHorizontalLine: (val) {
              final isBoundary = (val - minY).abs() < 0.001 || (val - maxY).abs() < 0.001;
              return FlLine(
                color: isBoundary
                    ? const Color(0xFF30363D).withAlpha(120)
                    : const Color(0xFF30363D).withAlpha(50),
                strokeWidth: isBoundary ? 1.2 : 1.0,
                dashArray: isBoundary ? null : [5, 5],
              );
            },
          ),
          titlesData: FlTitlesData(
            show: true,
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 45,
                interval: horizontalInterval,
                getTitlesWidget: (val, _) {
                  // Yalnızca minY ile maxY arasındaki 6 çizgiyi göster (sınırlar dahil)
                  if (val < minY - 0.001 || val > maxY + 0.001) return const SizedBox.shrink();
                  return Text(
                    val.toStringAsFixed(2),
                    style: const TextStyle(fontSize: 9, color: Colors.white38),
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 30,
                interval: intervalStep.toDouble(),
                getTitlesWidget: (val, _) {
                  final idx = val.toInt();
                  if (idx < 0 || idx >= tsRaw.length) return const SizedBox.shrink();
                  
                  final ts = tsRaw[idx];
                  final date = DateTime.fromMillisecondsSinceEpoch(ts * 1000);
                  
                  String label = '';
                  if (selectedRange == '1d') {
                    label = '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
                  } else if (selectedRange == '5d' || selectedRange == '7d') {
                    label = gunler[date.weekday - 1];
                  } else if (selectedRange == '1mo' || selectedRange == '6mo') {
                    label = '${date.day} ${aylar[date.month - 1]}';
                  } else if (selectedRange == '1y') {
                    label = aylar[date.month - 1];
                  } else {
                    label = '${date.day}/${date.month}';
                  }
                  
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(label, style: const TextStyle(fontSize: 8, color: Colors.white30)),
                  );
                },
              ),
            ),
          ),
          borderData: FlBorderData(show: false),
          lineBarsData: [
            LineChartBarData(
              spots: prices.asMap().entries.map((e) => FlSpot(e.key.toDouble(), e.value.toDouble())).toList(),
              isCurved: false,
              color: chartColor,
              barWidth: 2,
              isStrokeCapRound: false,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [chartColor.withAlpha(30), chartColor.withAlpha(0)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricsRow(List<num> prices) {
    final double enYuksek = prices.isNotEmpty 
        ? prices.reduce((a, b) => a > b ? a : b).toDouble() 
        : ((detay['yuksek'] as num?)?.toDouble() ?? 0.0);
    final double enDusuk = prices.isNotEmpty 
        ? prices.reduce((a, b) => a < b ? a : b).toDouble() 
        : ((detay['dusuk'] as num?)?.toDouble() ?? 0.0);
    final double acilis = (detay['acilis'] as num?)?.toDouble() ?? 0.0;

    return Row(
      children: [
        Expanded(
          child: _metricCard(
            'AÇILIŞ',
            acilis > 0 ? '₺${acilis.toStringAsFixed(2)}' : '-',
            const Color(0xFFE6EDF3),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _metricCard(
            'EN YÜKSEK',
            enYuksek > 0 ? '₺${enYuksek.toStringAsFixed(2)}' : '-',
            const Color(0xFF00D4AA),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _metricCard(
            'EN DÜŞÜK',
            enDusuk > 0 ? '₺${enDusuk.toStringAsFixed(2)}' : '-',
            const Color(0xFFFF4B4B),
          ),
        ),
      ],
    );
  }

  Widget _metricCard(String label, String value, Color accentColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF161B22),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF30363D)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: accentColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Map<String, dynamic>> _extractTableRows(List<num> prices) {
    // 1) Eğer backend'den tablo_verileri geldiyse:
    final rawTablo = detay['tablo_verileri'];
    if (rawTablo is List && rawTablo.isNotEmpty) {
      final List<Map<String, dynamic>> result = [];
      for (final item in rawTablo) {
        if (item is Map) {
          result.add(Map<String, dynamic>.from(item));
        }
      }
      if (result.isNotEmpty) {
        return result.reversed.toList(); // En yeni tarih en üstte
      }
    }

    // 2) Fallback: grafik_verileri ve grafik_timestamps'den üret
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

    return rows.reversed.toList(); // En son veri en üstte
  }

  Widget _buildDataTable(List<num> prices) {
    final rows = _extractTableRows(prices);
    if (rows.isEmpty) return const SizedBox.shrink();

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
          // Başlık
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(Icons.table_chart_outlined, size: 18, color: Color(0xFF00D4AA)),
                    SizedBox(width: 8),
                    Text(
                      'VERİ TABLOSU',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFF00D4AA).withAlpha(25),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF00D4AA).withAlpha(50)),
                  ),
                  child: Text(
                    '${rows.length} Kayıt',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF00D4AA),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFF30363D)),
          
          // Tablo Kolon Başlıkları
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            color: const Color(0xFF0D1117).withAlpha(150),
            child: const Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    'TARİH',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white38),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    'FİYAT',
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white38),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    'DEĞİŞİM',
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white38),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'HACİM',
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white38),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFF30363D)),

          // Tablo Satırları
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: rows.length,
            separatorBuilder: (context, index) => const Divider(height: 1, color: Color(0xFF21262D)),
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
                    // Tarih
                    Expanded(
                      flex: 3,
                      child: Text(
                        row['tarih']?.toString() ?? '-',
                        style: const TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w500),
                      ),
                    ),
                    // Fiyat
                    Expanded(
                      flex: 3,
                      child: Text(
                        '₺${fiyat.toStringAsFixed(2)}',
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ),
                    // Değişim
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
                    // Hacim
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
}
