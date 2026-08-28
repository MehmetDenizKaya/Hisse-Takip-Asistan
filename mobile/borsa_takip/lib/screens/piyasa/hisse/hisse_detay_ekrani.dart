import 'package:flutter/material.dart';
import 'widgets/detay_icerik.dart';
import 'widgets/ai_tarafi.dart';
import '../../../services/api_service.dart';
import '../../../utils/app_logger.dart';
import '../../ana_sayfa/hisse_ekle_sayfasi.dart';

class HisseDetayEkrani extends StatefulWidget {
  final String sembol;
  final String isim;

  const HisseDetayEkrani({super.key, required this.sembol, required this.isim});

  @override
  State<HisseDetayEkrani> createState() => _HisseDetayEkraniState();
}

class _HisseDetayEkraniState extends State<HisseDetayEkrani> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  Map<String, dynamic>? _detay;
  Map<String, dynamic>? _aiTahmin;
  bool _loading = true;
  bool _aiLoading = false;
  String? _aiHata;

  // Grafik Filtreleri
  String _seciliAralik = '1d';
  String _aktifGrafikAralik = '1d';
  String _seciliInterval = '1h';
  bool _grafikYukleniyor = false;

  final List<Map<String, String>> _filtreler = [
    {'label': '1G', 'range': '1d', 'interval': '1h'},
    {'label': '7G', 'range': '7d', 'interval': '1h'},
    {'label': '1A', 'range': '1mo', 'interval': '1d'},
    {'label': '6A', 'range': '6mo', 'interval': '1d'},
    {'label': '1Y', 'range': '1y', 'interval': '1wk'},
  ];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    _tabCtrl.addListener(_onTabChanged);
    AppLogger.info('Hisse detay açıldı: ${widget.sembol} (${widget.isim})');
    _loadAll();
  }

  void _onTabChanged() {
    if (_tabCtrl.index == 1 && _aiTahmin == null && !_aiLoading) {
      _loadAi();
    }
  }

  @override
  void dispose() {
    _tabCtrl.removeListener(_onTabChanged);
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    try {
      final d = await ApiService.getStockDetail(
        widget.sembol,
        range: _seciliAralik,
        interval: _seciliInterval,
      );
      setState(() {
        _detay = d;
        _aktifGrafikAralik = _seciliAralik;
        _loading = false;
      });
      if (_tabCtrl.index == 1 && _aiTahmin == null) {
        _loadAi();
      }
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  Future<void> _loadAi() async {
    setState(() {
      _aiLoading = true;
      _aiHata = null;
    });
    try {
      final t = await ApiService.getAiPrediction(widget.sembol, _detay);
      setState(() {
        _aiTahmin = t;
        _aiLoading = false;
      });
    } catch (e) {
      setState(() {
        _aiHata = e.toString();
        _aiLoading = false;
      });
    }
  }

  Future<void> _onRangeChanged(String range, String interval) async {
    if (_seciliAralik == range || _grafikYukleniyor) return;
    setState(() {
      _seciliAralik = range;
      _seciliInterval = interval;
      _grafikYukleniyor = true;
    });

    try {
      final d = await ApiService.getStockDetail(
        widget.sembol,
        range: range,
        interval: interval,
      );
      if (mounted) {
        setState(() {
          _detay = d;
          _aktifGrafikAralik = range;
          _grafikYukleniyor = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _grafikYukleniyor = false;
        });
      }
      AppLogger.error('Grafik aralık verisi çekilemedi: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D1117),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.sembol.replaceAll('.IS', ''), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            Text(widget.isim, style: const TextStyle(fontSize: 11, color: Colors.white38)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.star_border, color: Color(0xFF00D4AA)),
            tooltip: 'Portföye Ekle',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => HisseEkleSayfasi(initialSembol: widget.sembol),
                ),
              );
            },
          ),
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(88), // Standart + filtreler
          child: Column(
            children: [
              _buildRangeSelector(),
              TabBar(
                controller: _tabCtrl,
                indicatorColor: const Color(0xFF00D4AA),
                labelColor: const Color(0xFF00D4AA),
                unselectedLabelColor: Colors.white38,
                tabs: const [
                  Tab(text: 'DETAYLAR'),
                  Tab(text: 'AI ANALIZ'),
                ],
              ),
            ],
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF00D4AA)))
          : TabBarView(
              physics: const NeverScrollableScrollPhysics(),
              controller: _tabCtrl,
              children: [
                DetayIcerik(
                  detay: _detay!,
                  onRefresh: _loadAll,
                  selectedRange: _aktifGrafikAralik,
                ),
                AiContent(
                  sembol: widget.sembol,
                  detay: _detay,
                  aiYukleniyor: _aiLoading,
                  aiTahmini: _aiTahmin,
                  aiHata: _aiHata,
                  onRefresh: _loadAi,
                ),
              ],
            ),
    );
  }

  Widget _buildRangeSelector() {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: _filtreler.map((f) {
          bool isActive = _seciliAralik == f['range'];
          return InkWell(
            onTap: () {
              AppLogger.info('Grafik aralığı değiştirildi: ${f['label']} (range: ${f['range']}, interval: ${f['interval']})');
              _onRangeChanged(f['range']!, f['interval']!);
            },
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: isActive ? const Color(0xFF00D4AA).withAlpha(30) : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: isActive ? const Color(0xFF00D4AA) : Colors.transparent),
              ),
              child: Text(
                f['label']!,
                style: TextStyle(
                  color: isActive ? const Color(0xFF00D4AA) : Colors.white38,
                  fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                  fontSize: 12,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
