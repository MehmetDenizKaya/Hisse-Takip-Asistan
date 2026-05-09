import '../providers/tradingview_provider.dart';
import '../providers/yahoo_provider.dart';
import '../../services/api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class MarketRepository {
  final TradingViewProvider _tvProvider = TradingViewProvider();
  final YahooProvider _yahooProvider = YahooProvider();

  // TV Data Caching
  Map<String, dynamic>? _lastTvData;
  DateTime? _lastTvFetchTime;

  Future<Map<String, dynamic>> getMarketData({bool forceRefresh = false}) async {
    if (!forceRefresh && _lastTvData != null && _lastTvFetchTime != null) {
      if (DateTime.now().difference(_lastTvFetchTime!).inSeconds < 15) {
        return _lastTvData!;
      }
    }
    _lastTvData = await _tvProvider.fetchTradingViewData();
    _lastTvFetchTime = DateTime.now();
    return _lastTvData!;
  }

  Future<List<dynamic>> getTopGainers() async {
    final tvData = await getMarketData();
    var list = tvData.values.toList();
    list.sort((a, b) {
      double cA = (a['degisim_yuzdesi'] as num).toDouble();
      double cB = (b['degisim_yuzdesi'] as num).toDouble();
      return cB.compareTo(cA);
    });
    return list.take(50).toList();
  }

  Future<List<dynamic>> getBottomGainers() async {
    final tvData = await getMarketData();
    var list = tvData.values.toList();
    list.sort((a, b) {
      double cA = (a['degisim_yuzdesi'] as num).toDouble();
      double cB = (b['degisim_yuzdesi'] as num).toDouble();
      return cA.compareTo(cB); // Artan sıralama (En çok düşen başa)
    });
    return list.take(50).toList();
  }

  Future<List<dynamic>> searchMarket(String query) async {
    final tvData = await getMarketData();
    final lowercaseQuery = query.toLowerCase();
    return tvData.values.where((item) {
      final s = item['sembol'].toString().toLowerCase();
      final n = item['isim'].toString().toLowerCase();
      return s.contains(lowercaseQuery) || n.contains(lowercaseQuery);
    }).toList();
  }

  Future<Map<String, dynamic>> getStockDetail(String sembol) async {
    final tvData = await getMarketData();
    return _yahooProvider.getStockDetail(sembol, tvData[sembol]);
  }

  Future<List<dynamic>> getPortfolio() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString('borsa_takip_portfolio');
    List<dynamic> portfolioList = jsonStr != null ? json.decode(jsonStr) : [];
    if (portfolioList.isEmpty) return [];

    final tvData = await getMarketData();
    for (var item in portfolioList) {
      final sembol = item['sembol'];
      item['guncel_fiyat'] = tvData[sembol]?['son_fiyat'] ?? item['maliyet'];
      double maliyet = (item['maliyet'] as num).toDouble();
      double guncel = (item['guncel_fiyat'] as num).toDouble();
      int miktar = (item['miktar'] as num).toInt();
      item['kar_zarar'] = (guncel - maliyet) * miktar;
    }
    return portfolioList;
  }

  Future<Map<String, dynamic>> sendAiChat(String prompt, String contextData) => ApiService.sendAiChat(prompt, contextData);
  Future<Map<String, dynamic>> getAiPrediction(String sembol) => ApiService.getAiPrediction(sembol);
}
