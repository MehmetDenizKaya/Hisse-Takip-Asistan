import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import 'package:intl/intl.dart';
import 'dart:math';
import '../../services/api_service.dart';
import '../../services/api_key_manager.dart';
import 'widgets/ozet_karti.dart';
import 'widgets/hisse_karti.dart';
import 'hisse_ekle_sayfasi.dart';

class AnaSayfaEkrani extends StatefulWidget {
  const AnaSayfaEkrani({super.key});
  @override
  AnaSayfaEkraniState createState() => AnaSayfaEkraniState();
}

class AnaSayfaEkraniState extends State<AnaSayfaEkrani> {
  final _soruCtrl = TextEditingController();
  String? _secilenSembol;
  String? _aiCevap;
  String? _aiProvider;
  bool _aiYukleniyor = false;
  Map<String, dynamic>? _portfolioData;
  bool _portfolyoYukleniyor = true;
  String? _portfolyoHata;
  DateTime? _lastRefresh;
  final _formatTL = NumberFormat('#,##0.00', 'tr_TR');

  static const _placeholderSorular = [
    'Hisselerim için teknik analiz yap',
    'Bugün hangi hisseleri almalıyım?',
    'SAHOL hissesi hakkında ne düşünüyorsun?',
    'Borsa bugün nasıl gözüküyor?',
    'ASELS için alım fırsatı var mı?',
  ];
  late String _aktifPlaceholder;

  @override
  void initState() {
    super.initState();
    _aktifPlaceholder = _placeholderSorular[Random().nextInt(_placeholderSorular.length)];
    _portfolyoYukle();
  }

  Future<void> _portfolyoYukle() async {
    if (!mounted) return;
    setState(() {
      _portfolyoYukleniyor = true;
      _portfolyoHata = null;
    });
    try {
      final data = await ApiService.getPortfolio();
      if (mounted) {
        setState(() {
          _portfolioData = data;
          _portfolyoYukleniyor = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _portfolyoHata = e.toString();
          _portfolyoYukleniyor = false;
        });
      }
    }
  }

  void _onRefreshTapped() {
    if (_lastRefresh != null && DateTime.now().difference(_lastRefresh!).inSeconds < 3) {
      int remain = 3 - DateTime.now().difference(_lastRefresh!).inSeconds;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Yenilemek için $remain saniye bekleyiniz...'),
          backgroundColor: const Color(0xFFFBBF24),
          duration: const Duration(seconds: 1),
        ),
      );
      return;
    }
    _lastRefresh = DateTime.now();
    _portfolyoYukle();
  }

  Future<void> _aiSoruGonder() async {
    if (_soruCtrl.text.trim().isEmpty) return;
    setState(() { _aiYukleniyor = true; _aiCevap = null; });
    try {
      String contextText = _secilenSembol != null ? "Hisse: $_secilenSembol" : "Genel Sorgu";
      if (_portfolioData != null) {
        final hisseler = (_portfolioData!['hisseler'] as List).map((h) => h['sembol']).join(', ');
        contextText += ". Portföy: $hisseler. Toplam: ${_portfolioData!['toplam_deger']}";
      }
      final cevapMap = await ApiService.sendAiChat(_soruCtrl.text.trim(), contextText);
      if (mounted) {
        setState(() {
          _aiCevap = cevapMap['cevap']?.toString();
          _aiProvider = cevapMap['provider']?.toString();
          _aiYukleniyor = false;
          _aktifPlaceholder = _placeholderSorular[Random().nextInt(_placeholderSorular.length)];
        });
      }
    } catch (_) {
      if (mounted) setState(() { _aiCevap = 'Hata oluştu.'; _aiProvider = null; _aiYukleniyor = false; });
    }
  }

  void _hisseSecDialog() {
    if (_portfolioData == null) return;
    final hisseler = _portfolioData!['hisseler'] as List;
    if (hisseler.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Portföyünüzde hisse yok. Önce hisse ekleyin.')),
      );
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF161B22),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(padding: EdgeInsets.all(16), child: Text('AI Analizi için Hisse Seç', style: TextStyle(fontWeight: FontWeight.bold))),
          ...hisseler.map((h) => ListTile(
            leading: const Icon(Icons.show_chart, color: Color(0xFF7C3AED)),
            title: Text(h['sembol'].toString().replaceAll('.IS', '')),
            subtitle: Text(h['isim'] ?? '', style: const TextStyle(fontSize: 12, color: Colors.white38)),
            onTap: () {
              setState(() => _secilenSembol = h['sembol']);
              Navigator.pop(ctx);
            },
          )),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  void _hisseSilOnay(String sembol) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF161B22),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('${sembol.replaceAll('.IS', '')} Silinsin mi?'),
        content: const Text('Bu hisse portföyünüzden kaldırılacak.', style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal', style: TextStyle(color: Colors.white38))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF4B4B)),
            onPressed: () async {
              try {
                await ApiService.removePortfolioItem(sembol);
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) _portfolyoYukle();
              } catch (_) {}
            },
            child: const Text('Sil', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D1117),
      appBar: AppBar(
        title: const Text('Borsa Takip', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 22)),
        actions: [
          IconButton(onPressed: _onRefreshTapped, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: _buildBody(),
      floatingActionButton: FloatingActionButton(
        backgroundColor: const Color(0xFF00D4AA),
        onPressed: () async {
          final r = await Navigator.push(context, MaterialPageRoute(builder: (_) => const HisseEkleSayfasi()));
          if (r == true && mounted) _portfolyoYukle();
        },
        child: const Icon(Icons.add, color: Colors.black),
      ),
    );
  }

  Widget _buildBody() {
    if (_portfolyoYukleniyor) return _shimmerSection();
    if (_portfolyoHata != null) return _hataWidget();

    return RefreshIndicator(
      onRefresh: _portfolyoYukle,
      color: const Color(0xFF00D4AA),
      child: ListView(
        padding: const EdgeInsets.only(bottom: 100),
        children: [
          _buildAiSection(),
          const SizedBox(height: 8),
          _buildPortfolioSection(),
        ],
      ),
    );
  }

  Widget _buildAiSection() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: const Color(0xFF7C3AED), borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.auto_awesome, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            const Text('AI Asistan', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white)),
            if (!ApiKeyManager.isAiEnabled)
              const Padding(padding: EdgeInsets.only(left: 8), child: Text('(Devre Dışı)', style: TextStyle(color: Colors.white70, fontSize: 12))),
          ]),
          const SizedBox(height: 12),
          Opacity(
            opacity: ApiKeyManager.isAiEnabled ? 1.0 : 0.4,
            child: IgnorePointer(
              ignoring: !ApiKeyManager.isAiEnabled,
              child: Column(children: [
                if (_secilenSembol != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Chip(
                      label: Text(_secilenSembol!.replaceAll('.IS', ''), style: const TextStyle(color: Colors.white)),
                      onDeleted: () => setState(() => _secilenSembol = null),
                      backgroundColor: Colors.white24,
                      side: BorderSide.none,
                      deleteIconColor: Colors.white70,
                    ),
                  ),
                Row(children: [
                  GestureDetector(
                    onTap: _hisseSecDialog,
                    child: Container(width: 40, height: 40, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.attach_file, color: Colors.white, size: 18)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: _soruCtrl, style: const TextStyle(color: Colors.white, fontSize: 14), decoration: InputDecoration(hintText: _aktifPlaceholder, hintStyle: const TextStyle(color: Colors.white54, fontSize: 13), filled: true, fillColor: Colors.white12, border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none), contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10)))),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _aiYukleniyor ? null : _aiSoruGonder,
                    child: Container(width: 40, height: 40, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)), child: _aiYukleniyor ? const Padding(padding: EdgeInsets.all(10), child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF7C3AED))) : const Icon(Icons.send, color: Color(0xFF7C3AED), size: 18)),
                  ),
                ]),
                if (_aiCevap != null) ...[
                  const SizedBox(height: 14),
                  Container(width: double.infinity, padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(12)), child: Text(_aiCevap!, style: const TextStyle(fontSize: 14, height: 1.6, color: Colors.white))),
                  if (_aiProvider != null && _aiProvider!.isNotEmpty && _aiProvider != 'none')
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Icon(Icons.bolt, size: 14, color: Colors.white54),
                          const SizedBox(width: 4),
                          Text('$_aiProvider ile yanıtlandı', style: const TextStyle(fontSize: 10, color: Colors.white54, fontStyle: FontStyle.italic)),
                        ],
                      ),
                    ),
                ],
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPortfolioSection() {
    final hisseler = (_portfolioData!['hisseler'] as List);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(padding: EdgeInsets.fromLTRB(16, 16, 16, 8), child: Text('Portföyüm', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18))),
        if (hisseler.isNotEmpty) OzetKarti(portfolioData: _portfolioData!, formatTL: _formatTL),
        if (hisseler.isEmpty) _emptyPortfolioWidget() else ...hisseler.map((h) => HisseKarti(hisse: h, onDelete: () => _hisseSilOnay(h['sembol']))),
      ],
    );
  }

  Widget _emptyPortfolioWidget() => Container(
    margin: const EdgeInsets.all(16),
    padding: const EdgeInsets.all(30),
    decoration: BoxDecoration(color: const Color(0xFF161B22), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFF30363D))),
    child: const Column(children: [
      Icon(Icons.add_circle_outline, size: 48, color: Colors.white24),
      SizedBox(height: 12),
      Text('Portföyün boş', style: TextStyle(color: Colors.white54, fontSize: 16)),
      SizedBox(height: 6),
      Text('Sağ alttaki ekleme butonuyla hisse ekle', style: TextStyle(color: Colors.white38, fontSize: 13)),
    ]),
  );

  Widget _shimmerSection() => ListView(
    padding: const EdgeInsets.all(16),
    children: List.generate(5, (_) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Shimmer.fromColors(baseColor: const Color(0xFF161B22), highlightColor: const Color(0xFF30363D), child: Container(height: 70, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)))),
    )),
  );

  Widget _hataWidget() => Center(
    child: Padding(
      padding: const EdgeInsets.all(40),
      child: Column(children: [
        const Icon(Icons.wifi_off_rounded, size: 48, color: Colors.white24),
        const SizedBox(height: 12),
        const Text('Hizmete bağlanılamadı', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: _portfolyoYukle,
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00D4AA)),
          child: const Text('Tekrar Dene', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        ),
      ]),
    ),
  );
}
