import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../config.dart';
import '../../utils/app_logger.dart';

/// Yahoo Finance grafik verisini backend proxy üzerinden çeker.
class YahooProvider {
  Future<Map<String, dynamic>> getStockDetail(
    String sembol,
    Map<String, dynamic>? baseData, {
    String range = '1d',
    String interval = '1h',
  }) async {
    final clean = sembol.toUpperCase().replaceAll('.IS', '');
    final url = Uri.parse(
      '$kBackendBaseUrl/stock/$clean?range=$range&interval=$interval',
    );

    try {
      AppLogger.network('Yahoo/Backend istek: $url');
      final response = await http.get(url).timeout(const Duration(seconds: 12));

      if (response.statusCode != 200) {
        throw Exception('Backend /stock/$clean hatası: ${response.statusCode}');
      }

      final data = json.decode(response.body) as Map<String, dynamic>;
      AppLogger.data('Backend /stock/$clean raw keys', data.keys.toList());

      // grafik_verileri backend'den iki farklı formatta gelebilir:
      // 1) [{"tarih":"...","fiyat":68.25}, ...] → obje listesi
      // 2) [68.25, 69.25, ...] → düz sayı listesi
      List<double> grafikVerileri = [];
      List<dynamic> grafikTimestamps = [];

      final rawGrafik = data['grafik_verileri'];
      if (rawGrafik is List && rawGrafik.isNotEmpty) {
        if (rawGrafik[0] is Map) {
          // Format 1: obje listesi → fiyatları çıkar
          for (final item in rawGrafik) {
            final fiyat = (item['fiyat'] as num?)?.toDouble();
            if (fiyat != null) grafikVerileri.add(fiyat);
          }
        } else {
          // Format 2: düz sayı listesi
          grafikVerileri = rawGrafik
              .where((e) => e != null)
              .map((e) => (e as num).toDouble())
              .toList();
        }
      }

      // Timestamps varsa al
      final rawTs = data['grafik_timestamps'];
      if (rawTs is List) {
        grafikTimestamps = rawTs;
      }

      // Tablo verileri varsa al
      List<dynamic> tabloVerileri = [];
      final rawTablo = data['tablo_verileri'];
      if (rawTablo is List) {
        tabloVerileri = rawTablo;
      }

      return {
        'sembol': clean,
        'isim': data['isim'] ?? baseData?['isim'] ?? clean,
        'son_fiyat': (data['son_fiyat'] as num?)?.toDouble() ?? baseData?['son_fiyat'] ?? 0.0,
        'degisim_yuzdesi': (data['degisim_yuzdesi'] as num?)?.toDouble() ?? baseData?['degisim_yuzdesi'] ?? 0.0,
        'acilis': (data['acilis'] as num?)?.toDouble() ?? 0.0,
        'yuksek': (data['yuksek'] as num?)?.toDouble() ?? 0.0,
        'dusuk': (data['dusuk'] as num?)?.toDouble() ?? 0.0,
        'hacim': (data['hacim'] as num?)?.toInt() ?? 0,
        'grafik_verileri': grafikVerileri,
        'grafik_timestamps': grafikTimestamps,
        'tablo_verileri': tabloVerileri,
      };
    } catch (e) {
      AppLogger.error('YahooProvider hata ($clean)', e);
      // Fallback: backend patladıysa baseData'dan temel bilgileri döndür
      return {
        'sembol': clean,
        'isim': baseData?['isim'] ?? clean,
        'son_fiyat': baseData?['son_fiyat'] ?? 0.0,
        'degisim_yuzdesi': baseData?['degisim_yuzdesi'] ?? 0.0,
        'acilis': 0.0,
        'yuksek': 0.0,
        'dusuk': 0.0,
        'hacim': 0,
        'grafik_verileri': <double>[],
        'grafik_timestamps': [],
      };
    }
  }
}
