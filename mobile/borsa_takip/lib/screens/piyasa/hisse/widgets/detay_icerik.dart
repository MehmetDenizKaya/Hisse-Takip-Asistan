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
        const SizedBox(height: 24),
        _buildMetricsGrid(),
        const SizedBox(height: 24),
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
    
    // Y Ekseni aralığı (farkı 5'e böl)
    double diff = maxY - minY;
    if (diff == 0) diff = 1;
    final double leftInterval = diff / 5;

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
            horizontalInterval: leftInterval,
            getDrawingHorizontalLine: (_) => FlLine(
              color: const Color(0xFF30363D).withAlpha(50),
              strokeWidth: 1,
              dashArray: [5, 5],
            ),
          ),
          titlesData: FlTitlesData(
            show: true,
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 45,
                interval: leftInterval,
                getTitlesWidget: (val, _) {
                  // Yalnızca minY ile maxY arasındaki değerleri göster (sınırlar dahil)
                  if (val < minY - 0.01 || val > maxY + 0.01) return const SizedBox.shrink();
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
                  } else if (selectedRange == '5d') {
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

  Widget _buildMetricsGrid() {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      childAspectRatio: 2.5,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      children: [
        _metricCard('Açılış', '₺${detay['acilis']?.toStringAsFixed(2) ?? '-'}'),
        _metricCard('En Yüksek', '₺${detay['yuksek']?.toStringAsFixed(2) ?? '-'}'),
        _metricCard('En Düşük', '₺${detay['dusuk']?.toStringAsFixed(2) ?? '-'}'),
        _metricCard('Hacim', _formatVolume(detay['hacim'])),
      ],
    );
  }

  String _formatVolume(dynamic v) {
    if (v == null) return '-';
    final n = (v as num).toDouble();
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return n.toStringAsFixed(0);
  }

  Widget _metricCard(String label, String value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF161B22),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF30363D)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.white54, fontSize: 11)),
          const Spacer(),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF00D4AA))),
        ],
      ),
    );
  }
}
