// Prueba de humo de la versión release (solo con --dart-define=DIAG=release): R8 encoge el
// código nativo en release y podría romper yt-dlp, el reproductor o la actualización de yt-dlp.
// Busca, resuelve y hace sonar un video, hace sonar una canción del celular y pide la versión
// de yt-dlp. Todo queda en pausa antes de 3 s: nada entra al historial.
import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_info.dart';
import '../core/default_cover.dart';
import '../data/updates/update_checker.dart';
import '../system/system_channel.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/library/library_repository.dart';
import '../data/youtube/youtube_repository.dart';
import '../player/dr_audio_handler.dart';

const releaseTestEnabled = String.fromEnvironment('DIAG') == 'release';

void _log(String m) => debugPrint('DRREL $m');

Future<void> runReleaseTest(DrAudioHandler h, YoutubeRepository repo, LibraryRepository lib) async {
  var fails = 0;
  void check(bool ok, String what) {
    _log('${ok ? 'OK ' : 'FALLA'} $what');
    if (!ok) fails++;
  }

  Future<bool> sounds(Duration max) async {
    final end = DateTime.now().add(max);
    while (DateTime.now().isBefore(end)) {
      final s = h.playbackState.value;
      if (s.playing && s.processingState == AudioProcessingState.ready && s.updatePosition > Duration.zero) return true;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    return false;
  }

  await Future<void>.delayed(const Duration(seconds: 6));
  _log('INICIO');
  try {
    check(defaultCoverPath != null, 'carátula por defecto');
    // Aviso de actualizaciones: repositorio, versión instalada y respuesta real de GitHub.
    final version = await SystemChannel.appVersion();
    final checker = UpdateChecker(await SharedPreferences.getInstance());
    final r = await checker.check();
    _log('actualizaciones: repo=$githubRepo instalada=$version resultado=${r.runtimeType}'
        '${r is UpdateFailed ? ' (${r.message})' : ''}');
    check(githubRepo == 'codigodan/dr-music-android' && r is! UpdateAvailable, 'sin aviso con la $version instalada');
    if (const String.fromEnvironment('CAP_ONLY') == 'update') {
      _log('FIN fallas=$fails');
      return;
    }
    final v = await repo.ytdlp.version();
    check(v != null && v.isNotEmpty, 'yt-dlp responde (versión $v)');

    final sw = Stopwatch()..start();
    final results = await repo.search('Joe Arroyo La Rebelión');
    check(results.isNotEmpty, 'buscar en YouTube: ${results.length} resultados en ${sw.elapsedMilliseconds} ms');
    if (results.isNotEmpty) {
      sw.reset();
      unawaited(h.playTracks([results.first], 0));
      final ok = await sounds(const Duration(seconds: 90));
      await h.pause();
      check(ok, 'suena un video de YouTube en ${sw.elapsedMilliseconds} ms');
    }

    // Actualizar yt-dlp (la librería lee la respuesta de GitHub con Jackson, sensible a R8).
    sw.reset();
    try {
      final r = await repo.updateYtDlp();
      check(true, 'actualizar yt-dlp: "$r" en ${sw.elapsedMilliseconds} ms');
    } catch (e) {
      check(false, 'actualizar yt-dlp: $e');
    }

    final local = lib.localSongs.where((t) => !t.isLongMix).toList();
    if (local.isNotEmpty) {
      sw.reset();
      unawaited(h.playTracks(local, 3 % local.length));
      final ok = await sounds(const Duration(seconds: 15));
      await h.pause();
      check(ok, 'suena una canción del celular en ${sw.elapsedMilliseconds} ms');
    }
  } catch (e, st) {
    _log('EXCEPCION $e\n$st');
    fails++;
  }
  _log('FIN fallas=$fails');
}
