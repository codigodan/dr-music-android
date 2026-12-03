import 'dart:async';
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
  ytdlp('yt-dlp'),
  local('descargada'),
  phone('del celular'),
  radio('radio');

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

  /// yt-dlp (para las descargas).
  YtDlp get ytdlp => _yt;

  /// Se llama cada vez que yt-dlp resuelve un video (la biblioteca guarda los datos
  /// oficiales de YouTube Music: título, artista y álbum).
  void Function(String id, ResolvedStream stream)? onResolved;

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
    // Prioridad para la canción pedida: mientras se prepara se detienen las demás
    // precargas y no arrancan precargas ni descargas nuevas (medido en el Redmi:
    // sola ~19 s; con 2 precargas y 2 descargas en paralelo ~30 s).
    _beginForeground(id);
    try {
      final running = _inflight[id];
      if (running != null) {
        _promote(id);
        try {
          return (await running, StreamSource.prefetchWaiting);
        } catch (_) {
          // La precarga falló o se canceló: se resuelve de nuevo.
        }
      }
      return (await _start(id, background: false), StreamSource.ytdlp);
    } finally {
      _endForeground();
    }
  }

  /// Cuántas canciones pedidas por el usuario se están preparando (las descargas esperan).
  final foreground = ValueNotifier<int>(0);

  void _beginForeground(String id) {
    foreground.value++;
    for (final other in _runningBackground.where((x) => x != id && !_promoted.contains(x)).toList()) {
      debugPrint('DRTIME precarga pausada por prioridad $other');
      unawaited(_yt.cancel(other));
    }
  }

  void _endForeground() {
    foreground.value--;
    if (foreground.value > 0) return;
    // Se reanudan las precargas en fila.
    while (_waiting.isNotEmpty && _backgroundRunning < _maxBackground) {
      _backgroundRunning++;
      final id = _waiting.keys.first;
      _waiting.remove(id)!.complete(true);
    }
  }

  /// Precarga [id] en segundo plano (sin errores visibles).
  void prefetch(String id) {
    final cached = _cache[id];
    if ((cached != null && cached.isFresh) || _inflight.containsKey(id)) return;
    _start(id, background: true).then<void>(
      (_) => _prefetched.add(id),
      onError: (Object _) {}, // falló o se canceló: no importa, es solo una precarga
    );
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
      // Una precarga espera cupo; si el usuario la pide, se adelanta sin cupo.
      final holdsSlot = background ? await _acquireBackgroundSlot(id) : false;
      if (background && holdsSlot) _runningBackground.add(id);
      final sw = Stopwatch()..start();
      try {
        final s = await _yt.resolve(id);
        debugPrint('DRTIME resolver $id: ${sw.elapsedMilliseconds} ms (${background ? 'precarga' : 'al tocar'})');
        _cache[id] = s;
        _save();
        onResolved?.call(id, s);
        return s;
      } finally {
        _runningBackground.remove(id);
        if (holdsSlot) _releaseBackgroundSlot();
      }
    }();
    _inflight[id] = f;
    f.whenComplete(() => _inflight.remove(id)).ignore();
    return f;
  }

  /// Precargas que esperan cupo (id → completer). Completar con `true` = usa cupo.
  final _waiting = <String, Completer<bool>>{};
  final _runningBackground = <String>{};
  final _promoted = <String>{};

  Future<bool> _acquireBackgroundSlot(String id) {
    if (_backgroundRunning < _maxBackground && foreground.value == 0) {
      _backgroundRunning++;
      return Future.value(true);
    }
    final c = Completer<bool>();
    _waiting[id] = c;
    return c.future;
  }

  void _releaseBackgroundSlot() {
    if (_waiting.isNotEmpty && foreground.value == 0) {
      final id = _waiting.keys.first;
      _waiting.remove(id)!.complete(true); // el cupo pasa a la siguiente
    } else {
      _backgroundRunning--;
    }
  }

  /// El usuario pidió [id]: si estaba en la fila de precargas, arranca ya.
  void _promote(String id) {
    _promoted.add(id); // si ya estaba corriendo, que no se cancele
    _waiting.remove(id)?.complete(false);
  }

  /// Nueva cola: cancela las precargas que ya no sirven (en fila o corriendo),
  /// para que no le quiten procesador a la canción pedida.
  void retainPrefetches(Set<String> keep) {
    for (final id in _waiting.keys.where((id) => !keep.contains(id)).toList()) {
      _waiting.remove(id)!.completeError(const _Cancelled());
    }
    for (final id in _runningBackground.where((id) => !keep.contains(id) && !_promoted.contains(id)).toList()) {
      debugPrint('DRTIME precarga cancelada $id');
      unawaited(_yt.cancel(id));
    }
    _promoted.retainAll(keep);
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

class _Cancelled implements Exception {
  const _Cancelled();
}
