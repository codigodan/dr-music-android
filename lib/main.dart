import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/router.dart';
import 'app/theme.dart';
import 'data/youtube/youtube_repository.dart';
import 'data/youtube/ytdlp.dart';
import 'dev/autotest.dart';
import 'dev/autotest_cold.dart';
import 'player/dr_audio_handler.dart';
import 'player/player_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: AppColors.surface,
  ));

  final prefs = await SharedPreferences.getInstance();
  if (autotestEnabled) {
    // La prueba automática no debe abrir los diálogos de primera vez.
    await prefs.setBool('settings.legalAccepted', true);
    await prefs.setBool('settings.batteryPromptShown', true);
  }
  final repo = YoutubeRepository(YtDlp(), prefs);
  await repo.init();
  // El yt-dlp incluido en el APK envejece: se actualiza al arrancar (máx. 1 vez al día).
  if (!autotestEnabled) unawaited(repo.updateIfStale());

  final session = await AudioSession.instance;
  await session.configure(const AudioSessionConfiguration.music());

  final handler = await AudioService.init(
    builder: () => DrAudioHandler(repo),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.drmusic.free.playback',
      androidNotificationChannelName: 'Reproducción',
      androidNotificationChannelDescription: 'Controles de la música que está sonando',
      androidNotificationIcon: 'drawable/ic_stat_music',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
      fastForwardInterval: Duration(seconds: 10),
      rewindInterval: Duration(seconds: 10),
    ),
  );

  runApp(ProviderScope(
    overrides: [
      prefsProvider.overrideWithValue(prefs),
      youtubeRepositoryProvider.overrideWithValue(repo),
      audioHandlerProvider.overrideWithValue(handler),
    ],
    child: const DrMusicApp(),
  ));
  if (const String.fromEnvironment('DIAG') == 'frio') {
    unawaited(runColdDiagnostic());
  } else if (autotestEnabled) {
    unawaited(runAutotest(handler, repo, prefs));
  }
}

class DrMusicApp extends StatelessWidget {
  const DrMusicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'DR Music Free',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      darkTheme: buildTheme(),
      themeMode: ThemeMode.dark,
      routerConfig: appRouter,
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    );
  }
}
