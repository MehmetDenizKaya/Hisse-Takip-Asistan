import 'package:flutter/material.dart';
import 'hisse/hisse_detay_ekrani.dart';
import '../../services/api_service.dart';
import '../../utils/app_logger.dart';

const int _kInitialLimit = 20;

// ──────────────────────────────────────────────────────────
// Base classes for the two expandable lists
// ──────────────────────────────────────────────────────────
abstract class HisseListesi extends StatefulWidget {
  final List<dynamic> veriler;
  const HisseListesi({super.key, required this.veriler});
}

abstract class HisseListesiState<T extends HisseListesi> extends State<T> {
  String get baslik;
  Color get anaRenk;
  IconData get ikon;

  bool _genisletildi = false;

  @override
  Widget build(BuildContext context) {
    if (widget.veriler.isEmpty) return const SizedBox.shrink();
    final showAll = _genisletildi;
    final items = showAll
        ? widget.veriler
        : widget.veriler.take(_kInitialLimit).toList();
    final hasMore = widget.veriler.length > _kInitialLimit;

    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF161B22),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF30363D)),
        ),
        child: ExpansionTile(
          initiallyExpanded: baslik == 'EN ÇOK KAZANDIRANLAR',
          iconColor: anaRenk,
          collapsedIconColor: anaRenk,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(16)),
          ),
          collapsedShape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(16)),
          ),
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: anaRenk.withAlpha(20),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(ikon, color: anaRenk, size: 20),
          ),
          title: Text(
            baslik,
            style: TextStyle(
              color: anaRenk,
              fontWeight: FontWeight.bold,
              fontSize: 13,
              letterSpacing: 0.5,
            ),
          ),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          children: [
            ...items.map((h) => _buildHisseTile(h as Map<String, dynamic>)),
            if (hasMore && !showAll) _buildShowMoreButton(),
            if (showAll && hasMore) _buildCollapseButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildShowMoreButton() {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: () => setState(() => _genisletildi = true),
          icon: Icon(Icons.expand_more, color: anaRenk),
          label: Text(
            'Tümünü Göster (${widget.veriler.length - _kInitialLimit} hisse daha)',
            style: TextStyle(color: anaRenk, fontWeight: FontWeight.bold),
          ),
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: anaRenk.withAlpha(80)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
        ),
      ),
    );
  }

  Widget _buildCollapseButton() {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: TextButton.icon(
        onPressed: () => setState(() => _genisletildi = false),
        icon: const Icon(Icons.expand_less, color: Colors.white38),
        label: const Text(
          'Daha Az Göster',
          style: TextStyle(color: Colors.white38),
        ),
      ),
    );
  }

  Widget _buildHisseTile(Map<String, dynamic> h) {
    final degisim = (h['degisim_yuzdesi'] as num).toDouble();
    return Container(
      margin: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1117),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF30363D), width: 0.5),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => HisseDetayEkrani(
              sembol: h['sembol'],
              isim: h['isim'] ?? h['sembol'],
            ),
          ),
        ),
        title: Text(
          h['sembol'].toString().replaceAll('.IS', ''),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        subtitle: Text(
          h['isim'] ?? '',
          style: const TextStyle(fontSize: 10, color: Colors.white38),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: anaRenk.withAlpha(degisim >= 0 ? 15 : 25),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            '${degisim >= 0 ? '+' : ''}${degisim.toStringAsFixed(2)}%',
            style: TextStyle(
              color: anaRenk,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }
}

class KazananlarListesi extends HisseListesi {
  const KazananlarListesi({super.key, required super.veriler});
  @override
  State<KazananlarListesi> createState() => _KazananlarListesiState();
}

class _KazananlarListesiState extends HisseListesiState<KazananlarListesi> {
  @override
  String get baslik => 'EN ÇOK KAZANDIRANLAR';
  @override
  Color get anaRenk => const Color(0xFF00D4AA);
  @override
  IconData get ikon => Icons.trending_up;
}

class KaybedenlerListesi extends HisseListesi {
  const KaybedenlerListesi({super.key, required super.veriler});
  @override
  State<KaybedenlerListesi> createState() => _KaybedenlerListesiState();
}

class _KaybedenlerListesiState extends HisseListesiState<KaybedenlerListesi> {
  @override
  String get baslik => 'EN ÇOK KAYBETTİRENLER';
  @override
  Color get anaRenk => const Color(0xFFFF4B4B);
  @override
  IconData get ikon => Icons.trending_down;
}

// ──────────────────────────────────────────────────────────
// Main Screen
// ──────────────────────────────────────────────────────────
class HisseEkrani extends StatefulWidget {
  const HisseEkrani({super.key});
  @override
  State<HisseEkrani> createState() => _HisseEkraniState();
}

class _HisseEkraniState extends State<HisseEkrani> {
  List<dynamic> _gainers = [];
  List<dynamic> _losers = [];
  List<dynamic> _allSymbols = [];
  List<dynamic> _searchResults = [];
  bool _loading = true;
  bool _isSearching = false;
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  DateTime? _lastRefresh;

  // Bölüm anahtarları (scroll-to-section için)
  final _kazananlarKey = GlobalKey();
  final _kaybedenlerKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;

    if (_lastRefresh != null && DateTime.now().difference(_lastRefresh!).inSeconds < 2) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Yenilemek için lütfen bekleyin...'),
          backgroundColor: Color(0xFFFBBF24),
          duration: Duration(seconds: 1),
        ),
      );
      return;
    }
    _lastRefresh = DateTime.now();

    setState(() => _loading = true);
    try {
      final g = await ApiService.getTopGainers();
      final l = await ApiService.getTopLosers();
      final all = await ApiService.searchMarket("");
      if (mounted) {
        setState(() {
          _gainers = g;
          _losers = l;
          _allSymbols = all;
          _loading = false;
        });
        AppLogger.info('Hisseler yüklendi → Kazananlar: ${g.length}, Kaybedenler: ${l.length}, Toplam: ${all.length}');
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onSearch(String q) {
    if (q.isEmpty) {
      setState(() {
        _isSearching = false;
        _searchResults = [];
      });
      return;
    }
    final results = _allSymbols.where((h) {
      final s = h['sembol'].toString().toLowerCase();
      final n = (h['isim'] ?? '').toString().toLowerCase();
      return s.contains(q.toLowerCase()) || n.contains(q.toLowerCase());
    }).toList();
    setState(() {
      _isSearching = true;
      _searchResults = results;
    });
    AppLogger.info('Arama: "$q" → ${results.length} sonuç');
  }

  void _scrollToTop() {
    _scrollCtrl.animateTo(0, duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
  }

  void _scrollToSection(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx == null) return;

    final box = ctx.findRenderObject() as RenderBox;
    final position = box.localToGlobal(Offset.zero);
    final headerHeight = MediaQuery.of(context).padding.top + 125;

    // Mevcut scroll offset + widget'ın ekrandaki Y konumu - header yüksekliği
    final targetOffset = _scrollCtrl.offset + position.dy - headerHeight;

    _scrollCtrl.animateTo(
      targetOffset.clamp(0, _scrollCtrl.position.maxScrollExtent),
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D1117),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF00D4AA)),
            )
          : Stack(
              children: [
                // ── Scrollable content ──
                RefreshIndicator(
                  onRefresh: _load,
                  color: const Color(0xFF00D4AA),
                  child: ListView(
                    controller: _scrollCtrl,
                    padding: EdgeInsets.only(
                      top: MediaQuery.of(context).padding.top + 125,
                      bottom: 100,
                    ),
                    children: [
                      if (!_isSearching) ...[
                        Container(
                          key: _kazananlarKey,
                          child: KazananlarListesi(
                            key: const PageStorageKey('gainers'),
                            veriler: _gainers,
                          ),
                        ),
                        Container(
                          key: _kaybedenlerKey,
                          child: KaybedenlerListesi(
                            key: const PageStorageKey('losers'),
                            veriler: _losers,
                          ),
                        ),
                      ] else ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Arama Sonuçları (${_searchResults.length})',
                                style: const TextStyle(
                                  color: Color(0xFF00D4AA),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 8),
                              ..._searchResults.map(
                                (h) => _buildSimpleHisseTile(h),
                              ),
                              if (_searchResults.isEmpty)
                                const Center(
                                  child: Padding(
                                    padding: EdgeInsets.all(32),
                                    child: Text(
                                      'Hisse bulunamadı.',
                                      style: TextStyle(color: Colors.white24),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                // ── Sticky Header with Search ──
                Positioned(top: 0, left: 0, right: 0, child: _buildHeader()),
                // ── FAB Butonları (sağ alt köşe) ──
                if (!_isSearching)
                  Positioned(
                    bottom: 90,
                    right: 16,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // 🟢 Kazananlara git
                        _buildNavFab(
                          icon: Icons.trending_up,
                          color: const Color(0xFF00D4AA),
                          tooltip: 'Kazananlara Git',
                          onTap: () => _scrollToSection(_kazananlarKey),
                        ),
                        const SizedBox(height: 10),
                        // 🔴 Kaybedenlere git
                        _buildNavFab(
                          icon: Icons.trending_down,
                          color: const Color(0xFFFF4B4B),
                          tooltip: 'Kaybedenlere Git',
                          onTap: () => _scrollToSection(_kaybedenlerKey),
                        ),
                        const SizedBox(height: 10),
                        // ⬆️ En üste git
                        FloatingActionButton(
                          heroTag: 'scroll_top',
                          mini: false,
                          onPressed: _scrollToTop,
                          backgroundColor: const Color(0xFF58A6FF),
                          tooltip: 'En Üste Git',
                          child: const Icon(Icons.keyboard_arrow_up, color: Colors.white, size: 28),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _buildNavFab({
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return FloatingActionButton.small(
      heroTag: tooltip,
      onPressed: onTap,
      backgroundColor: color,
      tooltip: tooltip,
      child: Icon(icon, color: Colors.white, size: 20),
    );
  }

  Widget _buildHeader() => Container(
    decoration: const BoxDecoration(
      color: Color(0xFF0D1117),
      border: Border(bottom: BorderSide(color: Color(0xFF30363D), width: 0.5)),
    ),
    child: SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          children: [
            Row(
              children: [
                const Icon(
                  Icons.bar_chart_rounded,
                  color: Color(0xFF00D4AA),
                  size: 22,
                ),
                const SizedBox(width: 10),
                const Text(
                  'Piyasa Taraması',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const Spacer(),
                IconButton(
                  onPressed: _load,
                  icon: const Icon(
                    Icons.refresh,
                    color: Color(0xFF00D4AA),
                    size: 20,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _searchCtrl,
              onChanged: _onSearch,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Hisse ara...',
                hintStyle: const TextStyle(color: Colors.white24),
                prefixIcon: const Icon(
                  Icons.search,
                  size: 18,
                  color: Color(0xFF00D4AA),
                ),
                filled: true,
                fillColor: const Color(0xFF161B22),
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFF30363D)),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _buildSimpleHisseTile(Map<String, dynamic> h) {
    final degisim = (h['degisim_yuzdesi'] as num).toDouble();
    final renk = degisim >= 0
        ? const Color(0xFF00D4AA)
        : const Color(0xFFFF4B4B);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF161B22),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF30363D), width: 0.5),
      ),
      child: ListTile(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => HisseDetayEkrani(
              sembol: h['sembol'],
              isim: h['isim'] ?? h['sembol'],
            ),
          ),
        ),
        title: Text(
          h['sembol'].toString().replaceAll('.IS', ''),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        subtitle: Text(
          h['isim'] ?? '',
          style: const TextStyle(fontSize: 10, color: Colors.white38),
          maxLines: 1,
        ),
        trailing: Text(
          '${degisim >= 0 ? '+' : ''}${degisim.toStringAsFixed(2)}%',
          style: TextStyle(color: renk, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}
