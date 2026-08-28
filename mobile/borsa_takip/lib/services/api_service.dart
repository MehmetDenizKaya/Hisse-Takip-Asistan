import 'dart:convert';
import '../utils/app_logger.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import '../data/providers/tradingview_provider.dart';
import '../data/providers/yahoo_provider.dart';
import 'api_key_manager.dart';

class ApiService {
  static const String portfolioKey = 'borsa_takip_portfolio';
  static const String dailyMarketJsonCacheKey = 'daily_market_data_json';
  static const String dailyMarketLastDateKey = 'daily_market_last_date';
  static const String dailyMarketLastTimeKey = 'daily_market_last_time';

  static final TradingViewProvider _tvProvider = TradingViewProvider();
  static final YahooProvider _yahooProvider = YahooProvider();

  // --- LOCAL PORTFÖY HAFIZASI ---
  static Future<List<Map<String, dynamic>>> _readLocalPortfolio() async {
    final prefs = await SharedPreferences.getInstance();
    final String? data = prefs.getString(portfolioKey);
    if (data == null || data.isEmpty) return [];
    final List<dynamic> jsonList = json.decode(data);
    return jsonList.cast<Map<String, dynamic>>();
  }

  static Future<void> _writeLocalPortfolio(
    List<Map<String, dynamic>> items,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(portfolioKey, json.encode(items));
  }

  // --- GÜNLÜK OTOMATİK TARAMA & YEREL JSON ÖNBELLEĞİ ---
  static Map<String, dynamic>? _memoryCache;

  /// Yerel hafızadaki JSON piyasa verisini okur
  static Future<Map<String, dynamic>> _readDailyJsonCache() async {
    if (_memoryCache != null && _memoryCache!.isNotEmpty) {
      return _memoryCache!;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? jsonStr = prefs.getString(dailyMarketJsonCacheKey);
      if (jsonStr != null && jsonStr.isNotEmpty) {
        final decoded = json.decode(jsonStr) as Map<String, dynamic>;
        _memoryCache = decoded;
        AppLogger.info('Piyasa verileri yerel JSON dosyasından okundu (${decoded.length} hisse)');
        return decoded;
      }
    } catch (e) {
      AppLogger.error('Yerel JSON okuma hatası', e);
    }
    return {};
  }

  /// Piyasa verilerini yerel JSON dosyasına / hafızasına kaydeder
  static Future<void> _writeDailyJsonCache(
    Map<String, dynamic> data,
    String todayDate,
    DateTime scanTime,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = json.encode(data);
      await prefs.setString(dailyMarketJsonCacheKey, jsonStr);
      await prefs.setString(dailyMarketLastDateKey, todayDate);
      await prefs.setString(dailyMarketLastTimeKey, scanTime.toIso8601String());
      _memoryCache = data;
      AppLogger.info('Piyasa verileri yerel JSON dosyasına kaydedildi (${data.length} hisse, Tarih: $todayDate)');
    } catch (e) {
      AppLogger.error('Yerel JSON yazma hatası', e);
    }
  }

  /// Günün ilk açılışında otomatik tarama yapar ve JSON'a kaydeder.
  /// Aynı gün içindeki sonraki açılışlarda anında yerel JSON'dan getirir.
  static Future<Map<String, dynamic>> getDailyMarketData({
    bool forceRefresh = false,
  }) async {
    final now = DateTime.now();
    final todayDate = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    final prefs = await SharedPreferences.getInstance();
    final String? lastScanDate = prefs.getString(dailyMarketLastDateKey);

    // Aynı gün içindeysek ve zorunlu yenileme istenmediyse yerel JSON'dan oku
    if (!forceRefresh && lastScanDate == todayDate) {
      final cachedData = await _readDailyJsonCache();
      if (cachedData.isNotEmpty) {
        return cachedData;
      }
    }

    // Günün ilk açılışı veya zorunlu yenileme: Canlı tarama yap
    AppLogger.info(forceRefresh
        ? 'Kullanıcı isteği ile canlı piyasa taraması başlatılıyor...'
        : 'Günün ilk açılışı ($todayDate): Canlı piyasa taraması başlatılıyor...');

    try {
      final freshData = await _tvProvider.fetchTradingViewData();
      if (freshData.isNotEmpty) {
        await _writeDailyJsonCache(freshData, todayDate, now);
        return freshData;
      }
    } catch (e) {
      AppLogger.error('Piyasa tarama hatası, yerel JSON yedeğine dönülüyor', e);
    }

    // Ağ hatası durumunda varsa önceki JSON yedeğini kullan
    final fallbackCache = await _readDailyJsonCache();
    if (fallbackCache.isNotEmpty) {
      return fallbackCache;
    }

    return {};
  }

  /// Son günlük tarama bilgilerini döner
  static Future<Map<String, dynamic>> getLastDailyScanInfo() async {
    final prefs = await SharedPreferences.getInstance();
    final date = prefs.getString(dailyMarketLastDateKey) ?? '';
    final timeStr = prefs.getString(dailyMarketLastTimeKey);
    final now = DateTime.now();
    final todayDate = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    DateTime? time;
    if (timeStr != null) {
      try {
        time = DateTime.parse(timeStr);
      } catch (_) {}
    }

    final cache = await _readDailyJsonCache();
    return {
      'date': date,
      'time': time,
      'isToday': date == todayDate,
      'count': cache.length,
    };
  }

  static Future<Map<String, dynamic>> _getTradingViewData() async {
    return await getDailyMarketData();
  }

  // --- PORTFÖY ENDPOINTLERİ ---
  static Future<Map<String, dynamic>> getPortfolio() async {
    final localItems = await _readLocalPortfolio();
    final tvData = await _getTradingViewData();
    double toplamDeger = 0;
    double toplamGuncelMaliyet = 0;
    final List<Map<String, dynamic>> hisselerListesi = [];

    for (var item in localItems) {
      String sembol = item['sembol'] as String;
      final cleanSembol = sembol.replaceAll('.IS', '').toUpperCase();
      final adet = (item['adet'] as num).toDouble();
      final maliyet = (item['maliyet'] as num).toDouble();

      final mDataRaw = tvData[cleanSembol];
      Map<String, dynamic> mData = {};
      if (mDataRaw != null) {
        mData = mDataRaw;
      } else {
        final matchingKey = tvData.keys.firstWhere(
          (k) => k.contains(cleanSembol) || cleanSembol.contains(k),
          orElse: () => '',
        );
        if (matchingKey.isNotEmpty) mData = tvData[matchingKey];
      }

      final sonFiyat = (mData['son_fiyat'] as num?)?.toDouble() ?? maliyet;
      final guncelDeger = sonFiyat * adet;
      final anaPara = maliyet * adet;
      final karZarar = guncelDeger - anaPara;
      final karYuzde = anaPara > 0 ? (karZarar / anaPara) * 100 : 0.0;

      toplamDeger += guncelDeger;
      toplamGuncelMaliyet += anaPara;

      hisselerListesi.add({
        "sembol": cleanSembol,
        "isim": mData['isim'] ?? cleanSembol,
        "adet": adet,
        "maliyet": maliyet,
        "guncel_fiyat": sonFiyat,
        "guncel_deger": guncelDeger,
        "kar_zarar": karZarar,
        "kar_zarar_yuzde": karYuzde,
        "degisim_yuzdesi":
            (mData['degisim_yuzdesi'] as num?)?.toDouble() ?? 0.0,
      });
    }

    final toplamKarZarar = toplamDeger - toplamGuncelMaliyet;
    final toplamKarYuzde = toplamGuncelMaliyet > 0
        ? (toplamKarZarar / toplamGuncelMaliyet) * 100
        : 0.0;

    return {
      "toplam_deger": roundTo2(toplamDeger),
      "toplam_kar_zarar": roundTo2(toplamKarZarar),
      "toplam_kar_yuzde": roundTo2(toplamKarYuzde),
      "hisseler": hisselerListesi,
    };
  }

  static Future<void> addPortfolioItem(
    String sembol,
    double adet,
    double maliyet,
  ) async {
    final cleanSembol = sembol.replaceAll('.IS', '').toUpperCase();
    final items = await _readLocalPortfolio();
    int idx = items.indexWhere(
      (e) =>
          e['sembol'].toString().replaceAll('.IS', '').toUpperCase() ==
          cleanSembol,
    );

    if (idx != -1) {
      double eskiAdet = (items[idx]['adet'] as num).toDouble();
      double eskiMaliyet = (items[idx]['maliyet'] as num).toDouble();
      double yeniAdet = eskiAdet + adet;
      double yeniMaliyet =
          ((eskiAdet * eskiMaliyet) + (adet * maliyet)) / yeniAdet;
      items[idx]['adet'] = yeniAdet;
      items[idx]['maliyet'] = yeniMaliyet;
    } else {
      items.add({"sembol": cleanSembol, "adet": adet, "maliyet": maliyet});
    }
    await _writeLocalPortfolio(items);
  }

  static Future<void> removePortfolioItem(String sembol) async {
    final cleanSembol = sembol.replaceAll('.IS', '').toUpperCase();
    final items = await _readLocalPortfolio();
    items.removeWhere(
      (e) =>
          e['sembol'].toString().replaceAll('.IS', '').toUpperCase() ==
          cleanSembol,
    );
    await _writeLocalPortfolio(items);
  }

  // --- Aliases for compatibility ---
  static Future<void> addToPortfolio(String s, double a, double m) =>
      addPortfolioItem(s, a, m);
  static Future<void> removeFromPortfolio(String s) => removePortfolioItem(s);

  // --- MARKET ENDPOINTLERİ ---

  /// Günlük yerel JSON'dan yükselenleri, düşenleri ve tüm hisseleri tek seferde ayrıştırıp döner
  static Future<Map<String, List<dynamic>>> getMarketOverview({
    bool forceRefresh = false,
  }) async {
    final tvData = await getDailyMarketData(forceRefresh: forceRefresh);
    final all = tvData.values.toList();

    final gainers = all.where((item) {
      final degisim = (item['degisim_yuzdesi'] as num?)?.toDouble() ?? 0.0;
      return degisim > 0;
    }).toList();

    gainers.sort(
      (a, b) => (b['degisim_yuzdesi'] as num).toDouble().compareTo(
        (a['degisim_yuzdesi'] as num).toDouble(),
      ),
    );

    final losers = all.where((item) {
      final degisim = (item['degisim_yuzdesi'] as num?)?.toDouble() ?? 0.0;
      return degisim < 0;
    }).toList();

    losers.sort((a, b) {
      double cA = (a['degisim_yuzdesi'] as num).toDouble();
      double cB = (b['degisim_yuzdesi'] as num).toDouble();
      return cA.compareTo(cB);
    });

    return {
      'gainers': gainers,
      'losers': losers,
      'all': all,
    };
  }

  static Future<List<dynamic>> getTopGainers({bool forceRefresh = false}) async {
    final overview = await getMarketOverview(forceRefresh: forceRefresh);
    return overview['gainers']!;
  }

  static Future<List<dynamic>> getTopLosers({bool forceRefresh = false}) async {
    final tvData = await getDailyMarketData(forceRefresh: forceRefresh);
    var list = tvData.values.toList();
    
    // Yalnızca düşen (negatif değişimli) hisseleri al
    final losers = list.where((item) {
      final degisim = (item['degisim_yuzdesi'] as num?)?.toDouble() ?? 0.0;
      return degisim < 0;
    }).toList();

    losers.sort((a, b) {
      double cA = (a['degisim_yuzdesi'] as num).toDouble();
      double cB = (b['degisim_yuzdesi'] as num).toDouble();
      return cA.compareTo(cB);
    });
    return losers;
  }

  static Future<List<dynamic>> searchMarket(String query) async {
    final tvData = await _getTradingViewData();
    final lowercaseQuery = query.toLowerCase();
    return tvData.values.where((item) {
      final s = item['sembol'].toString().toLowerCase();
      final n = item['isim'].toString().toLowerCase();
      return s.contains(lowercaseQuery) || n.contains(lowercaseQuery);
    }).toList();
  }

  static Future<Map<String, dynamic>> getStockDetail(
    String sembol, {
    String range = '1d',
    String interval = '1h',
  }) async {
    final cleanSembol = sembol.replaceAll('.IS', '').toUpperCase();
    AppLogger.network(
      'Hisse detay çekiliyor: $cleanSembol (range: $range, interval: $interval)',
    );
    final tvData = await _getTradingViewData();

    final baseData =
        tvData[cleanSembol] ??
        tvData['$cleanSembol.IS'] ??
        tvData[cleanSembol.toLowerCase()];

    if (baseData == null) {
      AppLogger.error(
        'TradingView base verisi bulunamadı: $cleanSembol (mevcut key örnekleri: ${tvData.keys.take(5).toList()})',
      );
    }

    final result = await _yahooProvider.getStockDetail(
      '$cleanSembol.IS',
      baseData,
      range: range,
      interval: interval,
    );
    AppLogger.stockDetail(result);
    return result;
  }

  // --- AI (Backend üzerinden, multi-provider) ---

  /// Hisse analizi — Backend'e istek atar, backend Gemini/Groq/OpenRouter ile cevaplar.
  /// Standalone modda kullanıcının key'leri header ile gönderilir.
  /// Dönen map'te "provider" alanı hangi AI'ın cevapladığını gösterir.
  static Future<Map<String, dynamic>> getAiPrediction(
    String sembol, [
    Map<String, dynamic>? data,
  ]) async {
    final cleanSembol = sembol.replaceAll('.IS', '').toUpperCase();
    AppLogger.ai('AI analiz isteği backend\'e gönderiliyor: $cleanSembol');
    try {
      final url = Uri.parse('${ApiKeyManager.backendBaseUrl}/ai-prediction/$cleanSembol');
      final response = await http.get(
        url,
        headers: {...ApiKeyManager.aiKeyHeaders},
      ).timeout(const Duration(seconds: 45));

      if (response.statusCode != 200) {
        String errorMsg = 'Backend AI hatası: ${response.statusCode}';
        try {
          final errData = json.decode(response.body);
          if (errData is Map && errData['detail'] != null) {
            errorMsg = errData['detail'].toString();
          }
        } catch (_) {}
        throw Exception(errorMsg);
      }

      final result = json.decode(response.body) as Map<String, dynamic>;
      AppLogger.ai('AI cevap geldi (Provider: ${result['provider']})');
      AppLogger.aiResponse(result);
      return result;
    } catch (e) {
      AppLogger.error('AI analiz hatası ($cleanSembol)', e);
      rethrow;
    }
  }

  /// Serbest AI sohbet — Backend'e istek atar.
  /// Standalone modda kullanıcının key'leri header ile gönderilir.
  static Future<Map<String, dynamic>> sendAiChat(
    String soru, [
    String sembol = '',
  ]) async {
    AppLogger.ai('AI chat isteği backend\'e gönderiliyor');
    try {
      final url = Uri.parse('${ApiKeyManager.backendBaseUrl}/ai-chat');
      final response = await http
          .post(
            url,
            headers: {
              'Content-Type': 'application/json',
              ...ApiKeyManager.aiKeyHeaders,
            },
            body: json.encode({'soru': soru, 'sembol': sembol}),
          )
          .timeout(const Duration(seconds: 45));

      if (response.statusCode != 200) {
        String errorMsg = 'Backend AI hatası: ${response.statusCode}';
        try {
          final errData = json.decode(response.body);
          if (errData is Map && errData['detail'] != null) {
            errorMsg = errData['detail'].toString();
          }
        } catch (_) {}
        throw Exception(errorMsg);
      }

      final result = json.decode(response.body) as Map<String, dynamic>;
      AppLogger.ai('AI chat cevap geldi (Provider: ${result['provider']})');
      return result;
    } catch (e) {
      AppLogger.error('AI chat hatası', e);
      return {"cevap": "Yapay zeka hatası: $e", "provider": "none"};
    }
  }

  static double roundTo2(double val) => (val * 100).roundToDouble() / 100;
}
