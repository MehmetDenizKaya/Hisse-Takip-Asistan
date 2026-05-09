import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import 'package:intl/intl.dart';
import 'dart:math';
import 'package:borsa_takip/services/api_service.dart';
import 'package:borsa_takip/screens/ana_sayfa/hisse_ekle_sayfasi.dart';
import 'package:borsa_takip/services/api_key_manager.dart';
import 'package:borsa_takip/screens/ana_sayfa/widgets/ozet_karti.dart';
import 'package:borsa_takip/screens/ana_sayfa/widgets/hisse_karti.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // --- AI Chat ---
  final _soruCtrl = TextEditingController();
  String? _secilenSembol;
  String? _aiCevap;
  bool _aiYukleniyor = false;

  // --- Portföy ---
  Map<String, dynamic>? _portfolioData;
  DateTime? _lastRefresh;
  bool _portfolyoYukleniyor = true;
  String? _portfolyoHata;
  final _formatTL = NumberFormat('#,##0.00', 'tr_TR');

  // --- Rastgele placeholder soruları ---
  static const _placeholderSorular = [
    'THYAO için teknik analizini yap',
    'Bugün hangi hisseleri almalıyım?',
    'SAHOL hissesi hakkında ne düşünüyorsun?',
    'Borsa bugün nasıl gözüküyor?',
    'Kısa vadede hangi sektör yükselir?',
    'Portföyümü nasıl çeşitlendirebilirim?',
    'ASELS için alım fırsatı var mı?',
    'BIST100 yarın ne yapar sence?',
    'EREGL hissesini değerlendir',
    'Dolar bazlı yatırım önerir misin?',
  ];
  late String _aktifPlaceholder;

  @override
  void initState() {
    super.initState();
    _aktifPlaceholder =
        _placeholderSorular[Random().nextInt(_placeholderSorular.length)];
    _portfolyoYukle();
  }

  @override
  void dispose() {
    _soruCtrl.dispose();
    super.dispose();
  }

  // --- AI Chat ---

  Future<void> _aiSoruGonder() async {
    if (_soruCtrl.text.trim().isEmpty) return;
    setState(() {
      _aiYukleniyor = true;
      _aiCevap = null;
    });
    try {
      final contextText = _secilenSembol != null
          ? "Kullanıcının odaklandığı hisse: $_secilenSembol"
          : "Genel finansal soru";
      final cevapMap = await ApiService.sendAiChat(
        _soruCtrl.text.trim(),
        contextText,
      );
      setState(() {
        _aiCevap = cevapMap['cevap']?.toString();
        _aiYukleniyor = false;
        _aktifPlaceholder =
            _placeholderSorular[Random().nextInt(_placeholderSorular.length)];
      });
    } catch (e) {
      setState(() {
        _aiCevap = 'Hata: $e';
        _aiYukleniyor = false;
      });
    }
  }

  void _hisseSecDialog() {
    if (_portfolioData == null) return;
    final hisseler = _portfolioData!['hisseler'] as List;
    if (hisseler.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Portföyünüzde hisse yok. Önce hisse ekleyin.'),
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF161B22),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Hisse Seç',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
          ),
          ...hisseler.map(
            (h) => ListTile(
              leading: const Icon(Icons.show_chart, color: Color(0xFF7C3AED)),
              title: Text(h['sembol'].toString().replaceAll('.IS', '')),
              subtitle: Text(
                h['isim'] ?? '',
                style: const TextStyle(color: Color(0xFF8B949E), fontSize: 12),
              ),
              trailing: Text(
                '₺${(h['son_fiyat'] as num).toStringAsFixed(2)}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              onTap: () {
                setState(() => _secilenSembol = h['sembol']);
                Navigator.pop(ctx);
              },
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  // --- Portföy ---

  Future<void> _portfolyoYukle() async {
    setState(() {
      _portfolyoYukleniyor = true;
      _portfolyoHata = null;
    });
    try {
      final data = await ApiService.getPortfolio();
      setState(() {
        _portfolioData = data;
        _portfolyoYukleniyor = false;
      });
    } catch (e) {
      setState(() {
        _portfolyoHata = e.toString();
        _portfolyoYukleniyor = false;
      });
    }
  }

  void _onRefreshTapped() {
    if (_lastRefresh != null &&
        DateTime.now().difference(_lastRefresh!).inSeconds < 3) {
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

  void _hisseEkleDialog() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const HisseEkleSayfasi()),
    );
    if (result == true) {
      _portfolyoYukle();
    }
  }

  // --- BUILD ---

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Borsa Takip',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 22),
        ),
        actions: [
          IconButton(
            onPressed: _onRefreshTapped,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            onPressed: _hisseEkleDialog,
            icon: const Icon(
              Icons.add_circle_outline,
              color: Color(0xFF00D4AA),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          _buildAiSection(),
          const SizedBox(height: 8),
          _buildPortfolioSection(),
        ],
      ),
    );
  }

  // ==================== AI BÖLÜMÜ ====================

  Widget _buildAiSection() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF7C3AED), // Düz mor renk
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Başlık
          Row(
            children: [
              const Icon(Icons.auto_awesome, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              const Text(
                'AI Asistan',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Colors.white,
                ),
              ),
              if (!ApiKeyManager.isAiEnabled)
                const Padding(
                  padding: EdgeInsets.only(left: 8.0),
                  child: Text(
                    '(Devre Dışı)',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),

          Opacity(
            opacity: ApiKeyManager.isAiEnabled ? 1.0 : 0.4,
            child: IgnorePointer(
              ignoring: !ApiKeyManager.isAiEnabled,
              child: Column(
                children: [
                  // Seçili hisse chip
                  if (_secilenSembol != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Chip(
                        avatar: const Icon(
                          Icons.show_chart,
                          size: 16,
                          color: Colors.white,
                        ),
                        label: Text(
                          _secilenSembol!.replaceAll('.IS', ''),
                          style: const TextStyle(color: Colors.white),
                        ),
                        deleteIcon: const Icon(
                          Icons.close,
                          size: 16,
                          color: Colors.white70,
                        ),
                        onDeleted: () => setState(() => _secilenSembol = null),
                        backgroundColor: Colors.white.withValues(alpha: 0.2),
                        side: BorderSide.none,
                      ),
                    ),

                  // Soru kutusu + butonlar
                  Row(
                    children: [
                      // Hisse ekle butonu
                      GestureDetector(
                        onTap: _hisseSecDialog,
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.attach_file,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Soru input
                      Expanded(
                        child: TextField(
                          controller: _soruCtrl,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                          ),
                          maxLines: 1,
                          keyboardType: TextInputType.text,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: InputDecoration(
                            hintText: _aktifPlaceholder,
                            hintStyle: TextStyle(
                              color: Colors.white.withValues(alpha: 0.5),
                              fontSize: 13,
                            ),
                            filled: true,
                            fillColor: Colors.white.withValues(alpha: 0.15),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Gönder
                      GestureDetector(
                        onTap: _aiYukleniyor ? null : _aiSoruGonder,
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: _aiYukleniyor
                              ? const Padding(
                                  padding: EdgeInsets.all(10),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Color(0xFF7C3AED),
                                  ),
                                )
                              : const Icon(
                                  Icons.send,
                                  color: Color(0xFF7C3AED),
                                  size: 18,
                                ),
                        ),
                      ),
                    ],
                  ),

                  // AI Cevabı
                  if (_aiCevap != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _aiCevap!,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.6,
                          color: Colors.white,
                        ),
                      ),
                    ), // Container'ı kapatır
                  ], // if (_aiCevap != null) bloğunu kapatır
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==================== PORTFÖY BÖLÜMÜ ====================

  Widget _buildPortfolioSection() {
    if (_portfolyoYukleniyor) return _shimmerSection();
    if (_portfolyoHata != null) return _hataWidget();

    final hisseler = (_portfolioData!['hisseler'] as List);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            'Portföyüm',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
        ),

        if (hisseler.isNotEmpty)
          OzetKarti(portfolioData: _portfolioData!, formatTL: _formatTL),

        if (hisseler.isEmpty)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            padding: const EdgeInsets.all(30),
            decoration: BoxDecoration(
              color: const Color(0xFF161B22),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF30363D), width: 1),
            ),
            child: const Column(
              children: [
                Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 48,
                  color: Color(0xFF8B949E),
                ),
                SizedBox(height: 12),
                Text(
                  'Portföyün boş',
                  style: TextStyle(color: Color(0xFF8B949E), fontSize: 16),
                ),
                SizedBox(height: 6),
                Text(
                  'Sağ üstteki + butonuyla hisse ekle',
                  style: TextStyle(color: Color(0xFF8B949E), fontSize: 13),
                ),
              ],
            ),
          )
        else
          ...hisseler.map(
            (h) => HisseKarti(
              hisse: h as Map<String, dynamic>,
              onDelete: () => _hisseSilOnay(h['sembol']),
            ),
          ),
      ],
    );
  }

  void _hisseSilOnay(String sembol) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF161B22),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          '${sembol.replaceAll('.IS', '')} Silinsin mi?',
          style: const TextStyle(color: Colors.white, fontSize: 16),
        ),
        content: const Text(
          'Bu hisse portföyünüzden kaldırılacak.',
          style: TextStyle(color: Color(0xFF8B949E)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'İptal',
              style: TextStyle(color: Color(0xFF8B949E)),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF4B4B),
            ),
            onPressed: () async {
              try {
                await ApiService.removePortfolioItem(sembol);
                if (ctx.mounted) Navigator.pop(ctx);
                _portfolyoYukle();
              } catch (e) {
                // pass
              }
            },
            child: const Text(
              'Sil',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _shimmerSection() => Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      children: List.generate(
        3,
        (_) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Shimmer.fromColors(
            baseColor: const Color(0xFF161B22),
            highlightColor: const Color(0xFF30363D),
            child: Container(
              height: 60,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _hataWidget() => Center(
    child: Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        children: [
          const Icon(
            Icons.wifi_off_rounded,
            size: 48,
            color: Color(0xFF8B949E),
          ),
          const SizedBox(height: 12),
          const Text(
            'Backend\'e bağlanılamadı',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _portfolyoYukle,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00D4AA),
            ),
            child: const Text(
              'Tekrar Dene',
              style: TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
