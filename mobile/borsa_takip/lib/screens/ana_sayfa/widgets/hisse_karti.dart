import 'package:flutter/material.dart';
import '../../piyasa/hisse/hisse_detay_ekrani.dart';

class HisseKarti extends StatelessWidget {
  final Map<String, dynamic> hisse;
  final VoidCallback onDelete;

  const HisseKarti({
    super.key,
    required this.hisse,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final sembol = hisse['sembol'] ?? '';
    final fiyat = (hisse['guncel_fiyat'] as num?)?.toDouble() ?? 0.0;
    final degisim = (hisse['degisim_yuzdesi'] as num?)?.toDouble() ?? 0.0;
    final pozitif = degisim >= 0;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF161B22),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF30363D)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => HisseDetayEkrani(sembol: sembol, isim: hisse['isim'] ?? sembol),
          ),
        ),
        leading: Container(
          width: 45,
          height: 45,
          decoration: BoxDecoration(
            color: (pozitif ? const Color(0xFF00D4AA) : const Color(0xFFFF4B4B)).withAlpha(20),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            pozitif ? Icons.trending_up : Icons.trending_down,
            color: pozitif ? const Color(0xFF00D4AA) : const Color(0xFFFF4B4B),
          ),
        ),
        title: Text(
          sembol.replaceAll('.IS', ''),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        subtitle: Text(
          hisse['isim'] ?? '',
          style: const TextStyle(color: Color(0xFF8B949E), fontSize: 12),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '₺${fiyat.toStringAsFixed(2)}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                Text(
                  '${pozitif ? '+' : ''}${degisim.toStringAsFixed(2)}%',
                  style: TextStyle(
                    color: pozitif ? const Color(0xFF00D4AA) : const Color(0xFFFF4B4B),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.white24, size: 20),
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}
