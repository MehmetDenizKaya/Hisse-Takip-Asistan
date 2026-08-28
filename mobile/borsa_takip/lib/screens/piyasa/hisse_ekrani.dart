import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import 'hisse/hisse_detay_ekrani.dart';
import '../../services/api_service.dart';
import '../../utils/app_logger.dart';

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
  DateTime? _lastRefreshTime;
  String _scanInfoText = 'Günlük veri yükleniyor...';

  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData({bool forceRefresh = false}) async {
    if (!mounted) return;

    if (forceRefresh && _lastRefreshTime != null && DateTime.now().difference(_lastRefreshTime!).inSeconds < 2) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Yenilemek için lütfen birkaç saniye bekleyin...'),
          backgroundColor: Color(0xFFFBBF24),
          duration: Duration(seconds: 1),
        ),
      );
      return;
    }
    _lastRefreshTime = DateTime.now();

    setState(() => _loading = true);
    try {
      final overview = await ApiService.getMarketOverview(forceRefresh: forceRefresh);
      final g = overview['gainers'] ?? [];
      final l = overview['losers'] ?? [];
      final all = overview['all'] ?? [];
      final scanInfo = await ApiService.getLastDailyScanInfo();

      if (mounted) {
        String infoStr = 'Günlük JSON önbelleği devrede';
        final time = scanInfo['time'] as DateTime?;
        if (time != null) {
          final timeStr =
              '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
          infoStr = scanInfo['isToday'] == true
              ? 'Bugün $timeStr güncellendi • ${all.length} hisse'
              : '${scanInfo['date']} ($timeStr) • ${all.length} hisse';
        }

        setState(() {
          _gainers = g;
          _losers = l;
          _allSymbols = all;
          _scanInfoText = infoStr;
          _loading = false;
        });

        AppLogger.info('Hisseler yüklendi → Yükselenler: ${g.length}, Düşenler: ${l.length}, Toplam: ${all.length}');
      }
    } catch (e) {
      AppLogger.error('Hisse ekranı veri yükleme hatası', e);
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onSearch(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) {
      setState(() {
        _isSearching = false;
        _searchResults = [];
      });
      return;
    }

    final results = _allSymbols.where((h) {
      final s = (h['sembol'] ?? '').toString().toLowerCase();
      final n = (h['isim'] ?? '').toString().toLowerCase();
      return s.contains(q) || n.contains(q);
    }).toList();

    setState(() {
      _isSearching = true;
      _searchResults = results;
    });
  }

  void _scrollToTop() {
    _scrollCtrl.animateTo(
      0,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D1117),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: _loading
                  ? _buildShimmerLoading()
                  : (_isSearching
                      ? _buildSearchResultsList()
                      : _buildSplitTwoColumns()),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.small(
        heroTag: 'scroll_to_top_btn',
        onPressed: _scrollToTop,
        backgroundColor: const Color(0xFF21262D),
        foregroundColor: const Color(0xFF00D4AA),
        tooltip: 'En Üste Git',
        child: const Icon(Icons.arrow_upward, size: 20),
      ),
    );
  }

  // ──────────────────────────────────────────────────────────
  // 1. ÜST HEADER & ARAMA ÇUBUĞU
  // ──────────────────────────────────────────────────────────
  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: const BoxDecoration(
        color: Color(0xFF0D1117),
        border: Border(
          bottom: BorderSide(color: Color(0xFF30363D), width: 0.8),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Başlık ve Yenile Butonu
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFF00D4AA).withAlpha(25),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.candlestick_chart,
                  color: Color(0xFF00D4AA),
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Piyasa Hisseleri',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      _scanInfoText,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.white38,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => _loadData(forceRefresh: true),
                tooltip: 'Piyasayı Canlı Tara',
                icon: const Icon(
                  Icons.refresh_rounded,
                  color: Color(0xFF00D4AA),
                  size: 22,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Arama Girişi
          TextField(
            controller: _searchCtrl,
            onChanged: _onSearch,
            style: const TextStyle(fontSize: 13, color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Hisse kodu veya şirket adı ara...',
              hintStyle: const TextStyle(color: Colors.white30, fontSize: 13),
              prefixIcon: const Icon(
                Icons.search,
                size: 18,
                color: Color(0xFF00D4AA),
              ),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close, size: 16, color: Colors.white38),
                      onPressed: () {
                        _searchCtrl.clear();
                        _onSearch('');
                      },
                    )
                  : null,
              filled: true,
              fillColor: const Color(0xFF161B22),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFF30363D)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFF30363D)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFF00D4AA), width: 1.2),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────────────
  // 2. İKİ KOLONLU BÖLÜNMÜŞ GÖRÜNÜM (SOL: YÜKSELENLER, SAĞ: DÜŞENLER)
  // ──────────────────────────────────────────────────────────
  Widget _buildSplitTwoColumns() {
    final int maxRows = max(_gainers.length, _losers.length);

    if (maxRows == 0) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.wifi_off_rounded, size: 48, color: Colors.white24),
              const SizedBox(height: 12),
              const Text(
                'Piyasa verisi bulunamadı',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white70),
              ),
              const SizedBox(height: 8),
              const Text(
                'Lütfen internet bağlantınızı kontrol edip tekrar deneyin.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.white38),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => _loadData(forceRefresh: true),
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text('Tekrar Tara'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00D4AA),
                  foregroundColor: Colors.black,
                  textStyle: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return CustomScrollView(
      controller: _scrollCtrl,
      physics: const ClampingScrollPhysics(),
      slivers: [
        // Sütun Başlıkları (Sabit Bar)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
            child: Row(
              children: [
                // Sol Sütun Başlığı (Yükselenler)
                Expanded(
                  child: _buildColumnHeader(
                    title: 'YÜKSELENLER',
                    subtitle: '%10 Tavan Sıralı',
                    count: _gainers.length,
                    accentColor: const Color(0xFF00D4AA),
                    icon: Icons.trending_up,
                  ),
                ),
                const SizedBox(width: 8),
                // Sağ Sütun Başlığı (Düşenler)
                Expanded(
                  child: _buildColumnHeader(
                    title: 'DÜŞENLER',
                    subtitle: '%10 Taban Sıralı',
                    count: _losers.length,
                    accentColor: const Color(0xFFFF4B4B),
                    icon: Icons.trending_down,
                  ),
                ),
              ],
            ),
          ),
        ),

        // İki Kolonun Senkronize Satırları
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 80),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final Map<String, dynamic>? gainer =
                    index < _gainers.length ? _gainers[index] as Map<String, dynamic> : null;
                final Map<String, dynamic>? loser =
                    index < _losers.length ? _losers[index] as Map<String, dynamic> : null;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Sol Kolon Kartı (Yükselen)
                      Expanded(
                        child: gainer != null
                            ? _buildHisseCard(
                                hisse: gainer,
                                isPositive: true,
                              )
                            : const SizedBox.shrink(),
                      ),
                      const SizedBox(width: 8),
                      // Sağ Kolon Kartı (Düşen)
                      Expanded(
                        child: loser != null
                            ? _buildHisseCard(
                                hisse: loser,
                                isPositive: false,
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                );
              },
              childCount: maxRows,
            ),
          ),
        ),
      ],
    );
  }

  // ──────────────────────────────────────────────────────────
  // 3. SÜTUN BAŞLIĞI KUTUCUĞU
  // ──────────────────────────────────────────────────────────
  Widget _buildColumnHeader({
    required String title,
    required String subtitle,
    required int count,
    required Color accentColor,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF161B22),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accentColor.withAlpha(50), width: 1),
      ),
      child: Row(
        children: [
          Icon(icon, color: accentColor, size: 18),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: accentColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                    letterSpacing: 0.3,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Colors.white38,
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: accentColor.withAlpha(25),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                color: accentColor,
                fontWeight: FontWeight.bold,
                fontSize: 10,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────────────
  // 4. HİSSE KARTI (SOLDA: KISA AD + FULL AD | SAĞDA: FİYAT + % DEĞİŞİM)
  // ──────────────────────────────────────────────────────────
  Widget _buildHisseCard({
    required Map<String, dynamic> hisse,
    required bool isPositive,
  }) {
    final rawSymbol = (hisse['sembol'] ?? '').toString();
    final cleanSymbol = rawSymbol.replaceAll('.IS', '').toUpperCase();
    final fullName = (hisse['isim'] ?? cleanSymbol).toString();
    final double price = (hisse['son_fiyat'] as num?)?.toDouble() ?? 0.0;
    final double change = (hisse['degisim_yuzdesi'] as num?)?.toDouble() ?? 0.0;

    final Color badgeColor = isPositive ? const Color(0xFF00D4AA) : const Color(0xFFFF4B4B);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => HisseDetayEkrani(
                sembol: rawSymbol.isNotEmpty ? rawSymbol : cleanSymbol,
                isim: fullName,
              ),
            ),
          );
        },
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF161B22),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFF30363D), width: 0.7),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // SOL TARAF: Üstte Kısa Ad (Sembol), Altta Şirketin Tam Adı
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      cleanSymbol,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: Colors.white,
                        letterSpacing: 0.3,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      fullName,
                      style: const TextStyle(
                        fontSize: 10,
                        color: Colors.white54,
                        height: 1.1,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              // SAĞ TARAF: Fiyat ve % Değişim Rozeti
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (price > 0)
                    Text(
                      '₺${price.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                        color: Color(0xFFE6EDF3),
                      ),
                    ),
                  const SizedBox(height: 2),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(
                      color: badgeColor.withAlpha(25),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: badgeColor.withAlpha(50), width: 0.6),
                    ),
                    child: Text(
                      '${change >= 0 ? '+' : ''}${change.toStringAsFixed(2)}%',
                      style: TextStyle(
                        color: badgeColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────────────────
  // 5. ARAMA SONUÇLARI GÖRÜNÜMÜ
  // ──────────────────────────────────────────────────────────
  Widget _buildSearchResultsList() {
    if (_searchResults.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.search_off, size: 48, color: Colors.white24),
              const SizedBox(height: 12),
              Text(
                '"${_searchCtrl.text}" ile eşleşen hisse bulunamadı',
                style: const TextStyle(color: Colors.white54, fontSize: 14),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 80),
      itemCount: _searchResults.length,
      itemBuilder: (context, index) {
        final h = _searchResults[index] as Map<String, dynamic>;
        final double degisim = (h['degisim_yuzdesi'] as num?)?.toDouble() ?? 0.0;
        final bool isPos = degisim >= 0;

        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: _buildHisseCard(hisse: h, isPositive: isPos),
        );
      },
    );
  }

  // ──────────────────────────────────────────────────────────
  // 6. SHIMMER YÜKLENİYOR İSKELETİ
  // ──────────────────────────────────────────────────────────
  Widget _buildShimmerLoading() {
    return Padding(
      padding: const EdgeInsets.all(10),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Shimmer.fromColors(
                  baseColor: const Color(0xFF161B22),
                  highlightColor: const Color(0xFF30363D),
                  child: Container(
                    height: 38,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Shimmer.fromColors(
                  baseColor: const Color(0xFF161B22),
                  highlightColor: const Color(0xFF30363D),
                  child: Container(
                    height: 38,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: ListView.builder(
              itemCount: 8,
              physics: const NeverScrollableScrollPhysics(),
              itemBuilder: (context, index) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Shimmer.fromColors(
                        baseColor: const Color(0xFF161B22),
                        highlightColor: const Color(0xFF30363D),
                        child: Container(
                          height: 52,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Shimmer.fromColors(
                        baseColor: const Color(0xFF161B22),
                        highlightColor: const Color(0xFF30363D),
                        child: Container(
                          height: 52,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
