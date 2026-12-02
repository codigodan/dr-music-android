import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/track.dart';
import 'ytdlp.dart';

/// De dónde salió el enlace de audio de una canción.
enum StreamSource {
  memory('guardado'),
  prefetchDone('precargado'),
  prefetchWaiting('precarga en curso'),
  ytdlp('yt-dlp');

  const StreamSource(this.label);
  final String label;
}

/// Estado de la actualización de yt-dlp.
class YtDlpStatus {
  const YtDlpStatus({this.version, this.updating = false, this.lastCheck, this.lastResult});

  final String? version;
  final bool updating;
  final DateTime? lastCheck;
  final String? lastResult;
}

/// Búsqueda y enlaces de audio de YouTube.
///
/// Para que las canciones empiecen rápido:
/// - guarda los enlaces ya resueltos mientras YouTube los mantenga válidos (~6 h),
///   también entre reinicios de la app;
/// - precarga en segundo plano (máximo 2 a la vez) las siguientes de la cola;
/// - si una canción ya se está precargando, espera esa misma tarea en vez de empezar otra.
class YoutubeRepository {
  YoutubeRepository(this._yt, this._prefs);

  final YtDlp _yt;
  final SharedPreferences _prefs;

  final _cache = <String, ResolvedStream>{};
  final _inflight = <String, Future<ResolvedStream>>{};
  final _prefetched = <String>{};
  File? _cacheFile;

  static const _maxBackground = 2;
  int _backgroundRunning = 0;
  final _backgroundWaiters = Queue<Completer<void>>();

  /// Estado de yt-dlp para Ajustes.
  final status = ValueNotifier(const YtDlpStatus());
  Future<String>? _updating;

  static const _kLastCheck = 'ytdlp.lastCheck';
  static const _kLastResult = 'ytdlp.lastResult';

  Future<void> init() async {
    final dir = await getApplicationCacheDirectory();
    _cacheFile = File('${dir.path}/streams.json');
    try {
      if (await _cacheFile!.exists()) {
        final j = jsonDecode(await _cacheFile!.readAsString()) as Map<String, dynamic>;
        for (final e in j.entries) {
          final s = ResolvedStream.fromJson(e.value as Map<String, dynamic>);
          if (s.isFresh) _cache[e.key] = s;
        }
      }
    } catch (_) {
      // Caché dañada: se ignora.
    }
    final last = _prefs.getInt(_kLastCheck);
    status.value = YtDlpStatus(
      lastCheck: last == null ? null : DateTime.fromMillisecondsSinceEpoch(last),
      lastResult: _prefs.getString(_kLastResult),
    );
    unawaited(_yt.version().then((v) => _setStatus(version: v)).catchError((_) {}));
  }

  void _setStatus({String? version, bool? updating, DateTime? lastCheck, String? lastResult}) {
    final s = status.value;
    status.value = YtDlpStatus(
      version: version ?? s.version,
      updating: updating ?? s.updating,
      lastCheck: lastCheck ?? s.lastCheck,
      lastResult: lastResult ?? s.lastResult,
    );
  }

  /// Actualiza yt-dlp si no se ha comprobado en las últimas 24 h.
  /// El yt-dlp que viene dentro del APK envejece rápido y YouTube lo rechaza.
  Future<void> updateIfStale() async {
    final last = status.value.lastCheck;
    if (last != null && DateTime.now().difference(last) < const Duration(hours: 24)) return;
    try {
      await updateYtDlp();
    } catch (_) {
      // Sin conexión: se intentará en el próximo arranque.
    }
  }

  /// Botón "Actualizar YouTube (yt-dlp)".
  Future<String> updateYtDlp() {
    return _updating ??= () async {
      _setStatus(updating: true);
      try {
        final r = await _yt.update();
        final now = DateTime.now();
        final result = switch (r.status) {
          'DONE' => 'Actualizado a ${r.version}',
          'ALREADY_UP_TO_DATE' => 'Ya tienes la última versión',
          _ => 'No se pudo actualizar',
        };
        await _prefs.setInt(_kLastCheck, now.millisecondsSinceEpoch);
        await _prefs.setString(_kLastResult, result);
        _setStatus(version: r.version, lastCheck: now, lastResult: result);
        if (r.status == 'DONE') clearStreams(); // otra versión, otros enlaces
        return result;
      } finally {
        _setStatus(updating: false);
        _updating = null;
      }
    }();
  }

  Future<List<Track>> search(String query) async {
    await _updating;
    return _yt.search(query);
  }

  /// Enlace de audio de [id], indicando de dónde salió.
  Future<(ResolvedStream, StreamSource)> resolve(String id) async {
    final cached = _cache[id];
    if (cached != null && cached.isFresh) {
      return (cached, _prefetched.contains(id) ? StreamSource.prefetchDone : StreamSource.memory);
    }
    final running = _inflight[id];
    if (running != null) return (await running, StreamSource.prefetchWaiting);
    return (await _start(id, background: false), StreamSource.ytdlp);
  }

  /// Precarga [id] en segundo plano (sin errores visibles).
  void prefetch(String id) {
    final cached = _cache[id];
    if ((cached != null && cached.isFresh) || _inflight.containsKey(id)) return;
    _start(id, background: true).then((_) => _prefetched.add(id), onError: (_) {});
  }

  /// Olvida el enlace de [id] (por ejemplo, si YouTube respondió 403).
  void invalidate(String id) {
    _cache.remove(id);
    _prefetched.remove(id);
    _save();
  }

  void clearStreams() {
    _cache.clear();
    _prefetched.clear();
    _save();
  }

  Future<ResolvedStream> _start(String id, {required bool background}) {
    final f = () async {
      await _updating;
      if (background) await _acquireBackgroundSlot();
      final sw = Stopwatch()..start();
      try {
        final s = await _yt.resolve(id);
        debugPrint('DRTIME resolver $id: ${sw.elapsedMilliseconds} ms (${background ? 'precarga' : 'al tocar'})');
        _cache[id] = s;
        _save();
        return s;
      } finally {
        if (background) _releaseBackgroundSlot();
      }
    }();
    _inflight[id] = f;
    f.whenComplete(() => _inflight.remove(id)).ignore();
    return f;
  }

  Future<void> _acquireBackgroundSlot() async {
    if (_backgroundRunning < _maxBackground) {
      _backgroundRunning++;
      return;
    }
    final c = Completer<void>();
    _backgroundWaiters.add(c);
    await c.future; // el cupo se transfiere al liberar
  }

  void _releaseBackgroundSlot() {
    if (_backgroundWaiters.isNotEmpty) {
      _backgroundWaiters.removeFirst().complete();
    } else {
      _backgroundRunning--;
    }
  }

  Timer? _saveTimer;
  void _save() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(seconds: 2), () async {
      _cache.removeWhere((_, s) => !s.isFresh);
      try {
        await _cacheFile?.writeAsString(jsonEncode({for (final e in _cache.entries) e.key: e.value.toJson()}));
      } catch (_) {}
    });
  }
}
