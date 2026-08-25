import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../config.dart';
import '../../utils/app_logger.dart';

/// TradingView verilerini çeker:
/// 1) Önce yerel backend'i dener ($kBackendBaseUrl/market).
/// 2) Backend kapalı veya erişilemezse doğrudan TradingView Scanner API'sine bağlanır.
class TradingViewProvider {
  Future<Map<String, dynamic>> fetchTradingViewData() async {
    // 1. Öncelik: Backend Proxy
    try {
      final url = Uri.parse('$kBackendBaseUrl/market');
      final response = await http.get(url).timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final List<dynamic> hisseler = data['hisseler'] ?? [];
        if (hisseler.isNotEmpty) {
          final Map<String, dynamic> result = {};
          for (final h in hisseler) {
            final rawSembol = h['sembol']?.toString() ?? '';
            if (rawSembol.isEmpty) continue;
            final cleanKey = rawSembol.replaceAll('.IS', '').toUpperCase();
            h['sembol'] = cleanKey;
            result[cleanKey] = h;
          }
          AppLogger.info('Piyasa verileri backend üzerinden alındı (${result.length} hisse)');
          return result;
        }
      }
    } catch (e) {
      AppLogger.info('Backend ulaşılamadı, doğrudan TradingView API\'sine bağlanılıyor...');
    }

    // 2. Fallback: Doğrudan TradingView Scanner API
    return await _fetchDirectTradingView();
  }

  Future<Map<String, dynamic>> _fetchDirectTradingView() async {
    final url = Uri.parse('https://scanner.tradingview.com/turkey/scan');
    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
      },
      body: json.encode({
        "columns": ["name", "description", "close", "change"],
        "filter": [{"left": "type", "operation": "equal", "right": "stock"}],
        "sort": {"sortBy": "change", "sortOrder": "desc"},
        "options": {"lang": "tr"},
      }),
    ).timeout(const Duration(seconds: 10));

    if (response.statusCode != 200) {
      throw Exception('TradingView Scanner hatası: HTTP ${response.statusCode}');
    }

    final data = json.decode(response.body);
    final List<dynamic> items = data['data'] ?? [];
    final Map<String, dynamic> result = {};

    for (final item in items) {
      final List<dynamic> d = item['d'] ?? [];
      if (d.length >= 4) {
        final rawName = d[0]?.toString() ?? '';
        if (rawName.isEmpty) continue;
        final cleanKey = rawName.replaceAll('.IS', '').toUpperCase();
        final isim = d[1]?.toString() ?? cleanKey;
        final double close = (d[2] as num?)?.toDouble() ?? 0.0;
        final double change = (d[3] as num?)?.toDouble() ?? 0.0;

        result[cleanKey] = {
          'sembol': cleanKey,
          'isim': isim,
          'son_fiyat': (close * 100).roundToDouble() / 100,
          'degisim_yuzdesi': (change * 100).roundToDouble() / 100,
        };
      }
    }

    AppLogger.info('Piyasa verileri doğrudan TradingView üzerinden alındı (${result.length} hisse)');
    return result;
  }

  Future<List<dynamic>> fetchTopGainers({int limit = 50}) async {
    final all = await fetchTradingViewData();
    final list = all.values.toList();
    list.sort((a, b) => ((b['degisim_yuzdesi'] as num?)?.toDouble() ?? 0.0)
        .compareTo((a['degisim_yuzdesi'] as num?)?.toDouble() ?? 0.0));
    return list.take(limit).toList();
  }

  Future<List<dynamic>> fetchTopLosers({int limit = 50}) async {
    final all = await fetchTradingViewData();
    final list = all.values.toList();
    list.sort((a, b) => ((a['degisim_yuzdesi'] as num?)?.toDouble() ?? 0.0)
        .compareTo((b['degisim_yuzdesi'] as num?)?.toDouble() ?? 0.0));
    return list.take(limit).toList();
  }

  Future<List<dynamic>> searchMarket(String query) async {
    final all = await fetchTradingViewData();
    final q = query.toLowerCase();
    return all.values.where((item) {
      final s = item['sembol'].toString().toLowerCase();
      final n = item['isim'].toString().toLowerCase();
      return s.contains(q) || n.contains(q);
    }).toList();
  }
}
