import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_localizations/flutter_localizations.dart';

import 'app_state.dart';
import 'core/vpn.dart';
import 'l10n/l10n.dart';
import 'ui/home_screen.dart';
import 'ui/theme.dart';
import 'ui/win_tray.dart';
import 'ui/tv_home_screen.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  Vpn.launchArgs = args;
  Vpn.isTv = await Vpn.detectTv();
  // A TV is always landscape; this keeps the TV layout usable on a phone in TV test mode.
  if (Vpn.isTv) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }
  final app = AppState(
    systemRu: PlatformDispatcher.instance.locale.languageCode != 'en',
  )..init();
  if (Vpn.isDesktop) WinTray(app).start();
  runApp(LazeykaApp(app: app));
}

class LazeykaApp extends StatelessWidget {
  const LazeykaApp({super.key, required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => MaterialApp(
        scaffoldMessengerKey: app.messengerKey,
        onGenerateTitle: (context) => context.t.appTitle,
        locale: app.locale,
        supportedLocales: L.supportedLocales,
        localizationsDelegates: const [
          L.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        debugShowCheckedModeBanner: false,
        // TV-2: TVs are dark rooms; the theme switch is not offered there.
        themeMode: Vpn.isTv ? ThemeMode.dark : app.themeMode,
        theme: lazeykaTheme(Brightness.light),
        darkTheme: lazeykaTheme(Brightness.dark),
        home: Vpn.isTv ? TvHomeScreen(app: app) : HomeScreen(app: app),
      ),
    );
  }
}
