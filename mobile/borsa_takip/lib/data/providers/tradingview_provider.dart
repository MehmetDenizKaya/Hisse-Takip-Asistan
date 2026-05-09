import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../config.dart';

/// TradingView verilerini backend proxy üzerinden çeker.
/// Artık direkt TradingView'a gitmez → PC backend → TradingView
class TradingViewProvider {
  Future<Map<String, dynamic>> fetchTradingViewData() async {
    final url = Uri.parse('$kBackendBaseUrl/market');
    final response = await http.get(url).timeout(const Duration(seconds: 12));

    if (response.statusCode != 200) {
      throw Exception('Backend /market hatası: HTTP ${response.statusCode}');
    }

    final data = json.decode(response.body);
    final List<dynamic> hisseler = data['hisseler'] ?? [];

    // Liste → Map<sembol, veri> formatına çevir
    // Key'leri .IS olmadan normalize et (ApiService her yerde .IS'siz arar)
    final Map<String, dynamic> result = {};
    for (final h in hisseler) {
      final rawSembol = h['sembol']?.toString() ?? '';
      if (rawSembol.isEmpty) continue;
      final cleanKey = rawSembol.replaceAll('.IS', '').toUpperCase();
      // Veri içindeki sembolü de temizle
      h['sembol'] = cleanKey;
      result[cleanKey] = h;
    }
    return result;
  }

  Future<List<dynamic>> fetchTopGainers({int limit = 50}) async {
    final url = Uri.parse('$kBackendBaseUrl/market/top-gainers?limit=$limit');
    final response = await http.get(url).timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) throw Exception('Backend /top-gainers hatası');
    final data = json.decode(response.body);
    return data['hisseler'] ?? [];
  }

  Future<List<dynamic>> fetchTopLosers({int limit = 50}) async {
    final url = Uri.parse('$kBackendBaseUrl/market/top-losers?limit=$limit');
    final response = await http.get(url).timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) throw Exception('Backend /top-losers hatası');
    final data = json.decode(response.body);
    return data['hisseler'] ?? [];
  }

  Future<List<dynamic>> searchMarket(String query) async {
    final url = Uri.parse('$kBackendBaseUrl/market/search?q=${Uri.encodeComponent(query)}');
    final response = await http.get(url).timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) throw Exception('Backend /market/search hatası');
    final data = json.decode(response.body);
    return data['sonuclar'] ?? [];
  }
}
