import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/router.dart';
import 'app/splash.dart';
import 'app/theme.dart';
import 'core/app_settings.dart';
import 'data/covers/cover_finder.dart';
import 'data/downloads/download_manager.dart';
import 'data/library/library_repository.dart';
import 'data/local/local_music.dart';
import 'data/radio/radio_browser.dart';
import 'data/radio/radio_repository.dart';
import 'data/radio/world.dart';
import 'data/recommendations/recommender.dart';
import 'data/lyrics/lrclib.dart';
import 'data/lyrics/lyrics.dart';
import 'data/youtube/youtube_repository.dart';
import 'data/youtube/ytdlp.dart';
import 'dev/autotest.dart';
import 'dev/autotest_cold.dart';
import 'dev/autotest_f2.dart';
import 'dev/autotest_f3.dart';
import 'dev/autotest_f4.dart';
import 'dev/autotest_extras.dart';
import 'dev/autotest_cd.dart';
import 'dev/autotest_f5.dart';
import 'dev/autotest_reco.dart';
import 'dev/diag_download.dart';
import 'dev/diag_listing.dart';
import 'dev/diag_load.dart';
import 'player/dr_audio_handler.dart';
import 'player/player_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: AppColors.surface,
  ));

  // Pantalla de inicio de Flutter desde el primer instante (sigue a la nativa de Android)
  // mientras se abren la base de datos, yt-dlp y el reproductor.
  runApp(const SplashApp());

  final prefs = await SharedPreferences.getInstance();
  // Prueba F2: guarda los ajustes del usuario para restaurarlos al final.
  final savedPrefs = <String, bool>{
    for (final k in ['settings.legalAccepted', 'settings.batteryPromptShown']) k: prefs.getBool(k) ?? false,
  };
  final savedRecent = prefs.getStringList('search.recent');
  if (autotestEnabled || f2TestEnabled || f3TestEnabled || f4TestEnabled || recoTestEnabled || extrasTestEnabled || f5TestEnabled || cdTestEnabled) {
    // La prueba automática no debe abrir los diálogos de primera vez.
    await prefs.setBool('settings.legalAccepted', true);
    await prefs.setBool('settings.batteryPromptShown', true);
    await prefs.setBool('settings.welcomeDone', true);
  }
  final repo = YoutubeRepository(YtDlp(), prefs);
  await repo.init();
  // El yt-dlp incluido en el APK envejece: se actualiza al arrancar (máx. 1 vez al día).
  if (!autotestEnabled) unawaited(repo.updateIfStale());

  final library = await LibraryRepository.open();
  // Carátulas de la música del celular (las que no traen la suya se buscan en internet).
  await coverFinder.init(library.database, repo);
  coverFinder.enabled = () => prefs.getBool('settings.onlineCovers') ?? true;
  // Canciones oficiales: yt-dlp trae título, artista y álbum de YouTube Music.
  repo.onResolved = (id, s) {
    if (s.track != null || s.album != null) {
      unawaited(library.applyMusicMetadata(id, title: s.track, artist: s.artist, album: s.album));
    }
  };
  final downloads = DownloadManager(repo.ytdlp, library, prefs, repo.foreground);
  unawaited(downloads.verifyFiles());
  // Música del celular: se lee al arrancar si ya hay permiso (si no, se pide en la Biblioteca).
  unawaited(() async {
    if (await localMusic.hasPermission()) library.setLocalSongs(await localMusic.scan());
  }().catchError((Object e) => debugPrint('música local: $e')));
  final radio = RadioRepository(library.database);
  await radio.load();
  final radioApi = RadioBrowser();
  unawaited(loadCountryNames());
  final lyrics = LyricsStore(library.database);

  final session = await AudioSession.instance;
  await session.configure(const AudioSessionConfiguration.music());

  final handler = await AudioService.init(
    builder: () => DrAudioHandler(repo, library, radio, radioApi),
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

  final recommender = Recommender(repo, library, prefs);
  handler
    ..recommender = recommender
    ..autoplayEnabled = (() => prefs.getBool(AppSettingsNotifier.kAutoplay) ?? true);

  // La letra de cada canción se busca al empezar a sonar: al abrirla ya está
  // lista, y queda guardada para verla sin internet.
  handler.mediaItem.map((m) => m?.id).distinct().listen((_) {
    final t = handler.current;
    if (t == null || t.isRadio || !(prefs.getBool('settings.lyricsEnabled') ?? true)) return;
    unawaited(lyrics.get(t).catchError((Object e) => const Lyrics(LyricsStatus.unavailable)));
  });

  runApp(ProviderScope(
    overrides: [
      prefsProvider.overrideWithValue(prefs),
      youtubeRepositoryProvider.overrideWithValue(repo),
      audioHandlerProvider.overrideWithValue(handler),
      libraryProvider.overrideWithValue(library),
      downloadManagerProvider.overrideWith((ref) => downloads),
      radioRepositoryProvider.overrideWithValue(radio),
      radioBrowserProvider.overrideWithValue(radioApi),
      lyricsStoreProvider.overrideWithValue(lyrics),
      recommenderProvider.overrideWithValue(recommender),
    ],
    child: const DrMusicApp(),
  ));
  if (const String.fromEnvironment('DIAG') == 'listas') {
    unawaited(runListingDiagnostic());
  } else if (const String.fromEnvironment('DIAG') == 'carga') {
    unawaited(runLoadDiagnostic(repo.ytdlp));
  } else if (f2TestEnabled) {
    unawaited(runF2Test(handler, repo, library, downloads, prefs, savedPrefs).whenComplete(() async {
      if (savedRecent == null) {
        await prefs.remove('search.recent');
      } else {
        await prefs.setStringList('search.recent', savedRecent);
      }
    }));
  } else if (f3TestEnabled) {
    unawaited(runF3Test(handler, library, radio, radioApi, prefs).whenComplete(() async {
      for (final e in savedPrefs.entries) {
        await prefs.setBool(e.key, e.value);
      }
    }));
  } else if (f5TestEnabled) {
    unawaited(runF5Test(handler, repo));
  } else if (cdTestEnabled) {
    unawaited(runCdTest(handler, library));
  } else if (extrasTestEnabled) {
    unawaited(runExtrasTest(handler, repo, library, radio, lyrics, prefs));
  } else if (recoTestEnabled) {
    unawaited(runRecoTest(handler, repo, library, recommender, radioApi));
  } else if (f4TestEnabled) {
    unawaited(runF4Test(handler, repo, radioApi, lyrics));
  } else if (const String.fromEnvironment('DIAG') == 'descarga') {
    unawaited(runDownloadDiagnostic(repo, library, downloads, handler));
  } else if (const String.fromEnvironment('DIAG') == 'frio') {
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
