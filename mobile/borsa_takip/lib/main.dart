import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:workmanager/workmanager.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'screens/ana_sayfa/ana_sayfa_ekrani.dart';
import 'screens/piyasa/hisse_ekrani.dart';
import 'screens/ayarlar/ayarlar_ekrani.dart';
import 'services/api_key_manager.dart';

import 'dart:math';

// ── WorkManager: Arka planda bildirim gönder ────────────────────────────────
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    if (taskName == 'bildirim_gorevi') {
      await ApiKeyManager.init();
      final plugin = FlutterLocalNotificationsPlugin();
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      await plugin.initialize(
        settings: const InitializationSettings(android: androidInit),
      );

      const androidDetails = AndroidNotificationDetails(
        'borsa_takip_bg',
        'Arka Plan Güncellemesi',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      );
      final messages = [
        'Portföyünüzü kontrol etmeyi unutmayın!',
        'Piyasalarda hareketlilik var, son durumu inceleyin.',
        'Hisselerinizin güncel durumu için uygulamaya göz atın.',
        'Günlük özetiniz hazır, kar/zarar tablonuzu görün.',
      ];
      final bodyText = messages[Random().nextInt(messages.length)];

      await plugin.show(
        id: Random().nextInt(100),
        title: 'Borsa Takip 📈',
        body: bodyText,
        notificationDetails: const NotificationDetails(android: androidDetails),
      );
    }
    return Future.value(true);
  });
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ApiKeyManager.init();

  // WorkManager başlat
  await Workmanager().initialize(callbackDispatcher, isInDebugMode: false);

  ErrorWidget.builder = (FlutterErrorDetails details) {
    bool isDebug = false;
    assert(() {
      isDebug = true;
      return true;
    }());
    if (isDebug) {
      return Material(
        color: const Color(0xFF0D1117),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: DefaultTextStyle(
            style: const TextStyle(color: Color(0xFFFF4B4B), fontSize: 12),
            child: SingleChildScrollView(
              child: Text(details.exceptionAsString()),
            ),
          ),
        ),
      );
    }
    return const SizedBox.shrink();
  };

  runApp(const BorsaTakipApp());
}

class BorsaTakipScrollBehavior extends ScrollBehavior {
  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;
  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(
        decelerationRate: ScrollDecelerationRate.fast,
      );
}

class BorsaTakipApp extends StatelessWidget {
  const BorsaTakipApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      builder: (context, child) => ScrollConfiguration(
        behavior: BorsaTakipScrollBehavior(),
        child: child!,
      ),
      debugShowCheckedModeBanner: false,
      title: 'Borsa Takip',
      theme: ThemeData(
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        splashFactory: NoSplash.splashFactory,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0D1117),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF00D4AA),
          surface: Color(0xFF161B22),
          surfaceTint: Colors.transparent,
          error: Color(0xFFFF4B4B),
        ),
        textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF0D1117),
          elevation: 0,
        ),
        bottomNavigationBarTheme: const BottomNavigationBarThemeData(
          backgroundColor: Color(0xFF161B22),
          selectedItemColor: Color(0xFF00D4AA),
          unselectedItemColor: Color(0xFF8B949E),
          type: BottomNavigationBarType.fixed,
          elevation: 0,
        ),
        useMaterial3: true,
      ),
      home: _EntrySelector(),
    );
  }
}

class _EntrySelector extends StatefulWidget {
  @override
  State<_EntrySelector> createState() => _EntrySelectorState();
}

class _EntrySelectorState extends State<_EntrySelector> {
  @override
  Widget build(BuildContext context) {
    return const AnaSayfa();
  }
}

class AnaSayfa extends StatefulWidget {
  const AnaSayfa({super.key});
  @override
  State<AnaSayfa> createState() => _AnaSayfaState();
}

class _AnaSayfaState extends State<AnaSayfa> {
  int _secilenSekme = 0;
  final List<Widget> _sayfalar = const [
    AnaSayfaEkrani(),
    HisseEkrani(),
    AyarlarEkrani(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _secilenSekme, children: _sayfalar),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Color(0xFF30363D), width: 0.5)),
        ),
        child: BottomNavigationBar(
          currentIndex: _secilenSekme,
          onTap: (index) => setState(() => _secilenSekme = index),
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home),
              label: 'Ana Sayfa',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.bar_chart_outlined),
              activeIcon: Icon(Icons.bar_chart),
              label: 'Hisseler',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.settings_outlined),
              activeIcon: Icon(Icons.settings),
              label: 'Ayarlar',
            ),
          ],
        ),
      ),
    );
  }
}
