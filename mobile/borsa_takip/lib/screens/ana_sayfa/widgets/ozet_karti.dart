import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class OzetKarti extends StatelessWidget {
  final Map<String, dynamic> portfolioData;
  final NumberFormat formatTL;

  const OzetKarti({
    super.key,
    required this.portfolioData,
    required this.formatTL,
  });

  @override
  Widget build(BuildContext context) {
    final toplamDeger = (portfolioData['toplam_deger'] as num?)?.toDouble() ?? 0.0;
    final karZarar = (portfolioData['toplam_kar_zarar'] as num?)?.toDouble() ?? 0.0;
    final karYuzde = (portfolioData['toplam_kar_yuzde'] as num?)?.toDouble() ?? 0.0;
    final pozitif = karZarar >= 0;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF161B22),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF30363D)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Toplam Değer',
            style: TextStyle(color: Color(0xFF8B949E), fontSize: 12),
          ),
          const SizedBox(height: 6),
          Text(
            '₺${formatTL.format(toplamDeger)}',
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                pozitif ? Icons.trending_up : Icons.trending_down,
                color: pozitif ? const Color(0xFF00D4AA) : const Color(0xFFFF4B4B),
                size: 16,
              ),
              const SizedBox(width: 4),
              Text(
                '${pozitif ? '+' : ''}₺${formatTL.format(karZarar)} (${pozitif ? '+' : ''}${karYuzde.toStringAsFixed(2)}%)',
                style: TextStyle(
                  color: pozitif ? const Color(0xFF00D4AA) : const Color(0xFFFF4B4B),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
