import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../services/api_key_manager.dart';
import '../../utils/app_logger.dart';

/// Yahoo Finance grafik verisini backend proxy üzerinden çeker.
/// Backend ulaşılamazsa doğrudan Yahoo Finance v8 API'sine fallback yapar.
class YahooProvider {
  Future<Map<String, dynamic>> getStockDetail(
    String sembol,
    Map<String, dynamic>? baseData, {
    String range = '1d',
    String interval = '1h',
  }) async {
    final clean = sembol.toUpperCase().replaceAll('.IS', '');
    final url = Uri.parse(
      '${ApiKeyManager.backendBaseUrl}/stock/$clean?range=$range&interval=$interval',
    );

    // 1. Öncelik: Backend Proxy
    try {
      AppLogger.network('Yahoo/Backend istek: $url');
      final response = await http.get(url).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = json.decode(response.body) as Map<String, dynamic>;
        AppLogger.data('Backend /stock/$clean raw keys', data.keys.toList());

        List<double> grafikVerileri = [];
        List<dynamic> grafikTimestamps = [];

        final rawGrafik = data['grafik_verileri'];
        if (rawGrafik is List && rawGrafik.isNotEmpty) {
          if (rawGrafik[0] is Map) {
            for (final item in rawGrafik) {
              final fiyat = (item['fiyat'] as num?)?.toDouble();
              if (fiyat != null) grafikVerileri.add(fiyat);
            }
          } else {
            grafikVerileri = rawGrafik
                .where((e) => e != null)
                .map((e) => (e as num).toDouble())
                .toList();
          }
        }

        final rawTs = data['grafik_timestamps'];
        if (rawTs is List) {
          grafikTimestamps = rawTs;
        }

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
          'onceki_kapanis': (data['onceki_kapanis'] as num?)?.toDouble() ?? 0.0,
          'yuksek': (data['yuksek'] as num?)?.toDouble() ?? 0.0,
          'dusuk': (data['dusuk'] as num?)?.toDouble() ?? 0.0,
          'hacim': (data['hacim'] as num?)?.toInt() ?? 0,
          'ortalama_hacim': (data['ortalama_hacim'] as num?)?.toInt() ?? 0,
          'hafta_52_en_yuksek': (data['hafta_52_en_yuksek'] as num?)?.toDouble() ?? 0.0,
          'hafta_52_en_dusuk': (data['hafta_52_en_dusuk'] as num?)?.toDouble() ?? 0.0,
          'piyasa_degeri': (data['piyasa_degeri'] as num?)?.toDouble() ?? 0.0,
          'fk_orani': (data['fk_orani'] as num?)?.toDouble() ?? 0.0,
          'pddd_orani': (data['pddd_orani'] as num?)?.toDouble() ?? 0.0,
          'hisse_basi_kar': (data['hisse_basi_kar'] as num?)?.toDouble() ?? 0.0,
          'temettu_verimi': (data['temettu_verimi'] as num?)?.toDouble() ?? 0.0,
          'sektor': data['sektor']?.toString() ?? '',
          'endustri': data['endustri']?.toString() ?? '',
          'teknik_analiz': data['teknik_analiz'],
          'grafik_verileri': grafikVerileri,
          'grafik_timestamps': grafikTimestamps,
          'tablo_verileri': tabloVerileri,
        };
      }
    } catch (e) {
      AppLogger.error('Backend üzerinden hisse detayı alınamadı ($clean), doğrudan Yahoo API deneniyor...', e);
    }

    // 2. Fallback: Doğrudan Yahoo Finance API
    return await _fetchDirectYahooFinance(clean, baseData, range: range, interval: interval);
  }

  /// Doğrudan Yahoo Finance v8 chart endpoint'inden grafik verisi çeker
  Future<Map<String, dynamic>> _fetchDirectYahooFinance(
    String clean,
    Map<String, dynamic>? baseData, {
    String range = '1d',
    String interval = '1h',
  }) async {
    try {
      final yRange = range == '7d' ? '5d' : range;
      final yInterval = interval == '1wk' ? '1wk' : (interval == '1d' ? '1d' : '60m');
      final url = Uri.parse(
        'https://query1.finance.yahoo.com/v8/finance/chart/$clean.IS?range=$yRange&interval=$yInterval',
      );

      final response = await http.get(
        url,
        headers: {
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
        },
      ).timeout(const Duration(seconds: 6));

      if (response.statusCode == 200) {
        final jsonResult = json.decode(response.body);
        final result = jsonResult['chart']?['result']?[0];
        if (result != null) {
          final meta = result['meta'] ?? {};
          final timestamps = (result['timestamp'] as List<dynamic>?) ?? [];
          final quotes = result['indicators']?['quote']?[0] ?? {};
          final closes = (quotes['close'] as List<dynamic>?) ?? [];
          final opens = (quotes['open'] as List<dynamic>?) ?? [];
          final highs = (quotes['high'] as List<dynamic>?) ?? [];
          final lows = (quotes['low'] as List<dynamic>?) ?? [];
          final volumes = (quotes['volume'] as List<dynamic>?) ?? [];

          List<double> grafikVerileri = [];
          List<dynamic> grafikTimestamps = [];
          List<Map<String, dynamic>> tabloVerileri = [];

          for (int i = 0; i < closes.length; i++) {
            final c = closes[i];
            if (c != null && c is num && c > 0) {
              final double closeVal = (c * 100).roundToDouble() / 100;
              grafikVerileri.add(closeVal);
              final ts = i < timestamps.length ? timestamps[i] : 0;
              grafikTimestamps.add(ts);

              final o = i < opens.length && opens[i] != null ? (opens[i] as num).toDouble() : closeVal;
              final h = i < highs.length && highs[i] != null ? (highs[i] as num).toDouble() : closeVal;
              final l = i < lows.length && lows[i] != null ? (lows[i] as num).toDouble() : closeVal;
              final v = i < volumes.length && volumes[i] != null ? (volumes[i] as num).toInt() : 0;

              tabloVerileri.add({
                'tarih': DateTime.fromMillisecondsSinceEpoch(ts * 1000).toString().substring(0, 16),
                'timestamp': ts,
                'fiyat': closeVal,
                'acilis': o,
                'yuksek': h,
                'dusuk': l,
                'hacim': v,
                'degisim': 0.0,
              });
            }
          }

          final double regularPrice = (meta['regularMarketPrice'] as num?)?.toDouble() ?? (baseData?['son_fiyat'] as num?)?.toDouble() ?? (grafikVerileri.isNotEmpty ? grafikVerileri.last : 0.0);
          final double previousClose = (meta['chartPreviousClose'] as num?)?.toDouble() ?? regularPrice;
          final double changePct = previousClose > 0 ? ((regularPrice - previousClose) / previousClose) * 100 : 0.0;

          AppLogger.info('Hisse grafik verisi doğrudan Yahoo Finance üzerinden alındı ($clean, ${grafikVerileri.length} nokta)');

          return {
            'sembol': clean,
            'isim': baseData?['isim'] ?? clean,
            'son_fiyat': regularPrice,
            'degisim_yuzdesi': (changePct * 100).roundToDouble() / 100,
            'acilis': (meta['regularMarketOpen'] as num?)?.toDouble() ?? regularPrice,
            'onceki_kapanis': previousClose,
            'yuksek': (meta['regularMarketDayHigh'] as num?)?.toDouble() ?? regularPrice,
            'dusuk': (meta['regularMarketDayLow'] as num?)?.toDouble() ?? regularPrice,
            'hacim': (meta['regularMarketVolume'] as num?)?.toInt() ?? 0,
            'ortalama_hacim': 0,
            'hafta_52_en_yuksek': (meta['fiftyTwoWeekHigh'] as num?)?.toDouble() ?? 0.0,
            'hafta_52_en_dusuk': (meta['fiftyTwoWeekLow'] as num?)?.toDouble() ?? 0.0,
            'piyasa_degeri': 0.0,
            'fk_orani': 0.0,
            'pddd_orani': 0.0,
            'hisse_basi_kar': 0.0,
            'temettu_verimi': 0.0,
            'sektor': '',
            'endustri': '',
            'grafik_verileri': grafikVerileri,
            'grafik_timestamps': grafikTimestamps,
            'tablo_verileri': tabloVerileri,
          };
        }
      }
    } catch (e) {
      AppLogger.error('Doğrudan Yahoo Finance fallback hatası ($clean)', e);
    }

    // 3. Fallback: Temel Bilgiler
    return {
      'sembol': clean,
      'isim': baseData?['isim'] ?? clean,
      'son_fiyat': baseData?['son_fiyat'] ?? 0.0,
      'degisim_yuzdesi': baseData?['degisim_yuzdesi'] ?? 0.0,
      'acilis': 0.0,
      'onceki_kapanis': 0.0,
      'yuksek': 0.0,
      'dusuk': 0.0,
      'hacim': 0,
      'ortalama_hacim': 0,
      'hafta_52_en_yuksek': 0.0,
      'hafta_52_en_dusuk': 0.0,
      'piyasa_degeri': 0.0,
      'fk_orani': 0.0,
      'pddd_orani': 0.0,
      'hisse_basi_kar': 0.0,
      'temettu_verimi': 0.0,
      'sektor': '',
      'endustri': '',
      'grafik_verileri': <double>[],
      'grafik_timestamps': [],
      'tablo_verileri': [],
    };
  }
}
