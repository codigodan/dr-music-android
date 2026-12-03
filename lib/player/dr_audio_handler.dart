import 'dart:async';
import 'dart:math';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:rxdart/rxdart.dart';

import '../data/library/library_repository.dart';
import '../data/models/track.dart';
import '../data/youtube/youtube_repository.dart';

/// Canción que se está preparando (resolviendo su enlace con yt-dlp).
class Preparing {
  Preparing(this.track, this.since);
  final Track track;
  final DateTime since;
}

/// Tiempo desde que se pidió una canción hasta que sonó.
class StartTiming {
  StartTiming(this.track, this.elapsed, this.source, this.at);
  final Track track;
  final Duration elapsed;
  final StreamSource source;
  final DateTime at;
}

/// Reproductor de DR Music Free.
///
/// Corre dentro de audio_service: la música sigue con la pantalla apagada y se
/// controla desde la notificación, la pantalla de bloqueo y los audífonos.
/// La cola funciona como en el escritorio: lista de origen, aleatorio con la
/// canción actual primero y repetir (no / todas / una).
class DrAudioHandler extends BaseAudioHandler with SeekHandler {
  DrAudioHandler(this._repo, this._library) {
    _init();
  }

  final YoutubeRepository _repo;
  final LibraryRepository _library;

  // Historial: canción en curso y cuándo empezó.
  Track? _sessionTrack;
  DateTime? _sessionStart;
  Duration _sessionMax = Duration.zero;
  bool _sessionOffline = false;
  // Las peticiones de audio pasan por el proxy local de just_audio (cliente HTTP
  // de Dart). Medido en el Redmi: sin proxy, ~1 de cada 4 arranques se quedaba
  // ~8 s esperando una conexión reutilizada ya cerrada; con proxy, 10 de 10 en < 2,1 s.
  final _player = AudioPlayer(useProxyForRequestHeaders: true);

  List<Track> _tracks = []; // orden de reproducción actual
  List<Track> _original = []; // orden antes de mezclar
  int _index = -1;
  int _loadToken = 0;
  bool _wantPlay = false;
  bool _retried = false;
  final _rng = Random();

  /// Canción en preparación (null si no hay ninguna).
  final preparing = BehaviorSubject<Preparing?>.seeded(null);

  /// Mensajes de error para mostrar en la app.
  final errors = PublishSubject<String>();

  /// Últimos tiempos de inicio (para Ajustes > Diagnóstico).
  final startTimings = BehaviorSubject<List<StartTiming>>.seeded(const []);

  Stream<Duration> get positionStream => _player.positionStream;
  Duration get position => _player.position;
  List<Track> get tracks => List.unmodifiable(_tracks);
  int get index => _index;
  Track? get current => _index >= 0 && _index < _tracks.length ? _tracks[_index] : null;

  void _init() {
    _player.playbackEventStream.listen(
      (_) => _broadcast(),
      onError: (Object e, StackTrace st) => _onPlaybackError(e),
    );
    _player.playingStream.listen((_) => _broadcast());
    _player.processingStateStream.listen((s) {
      if (s == ProcessingState.completed) _onCompleted();
    });
    _player.durationStream.listen((d) {
      final m = mediaItem.value;
      if (d != null && m != null && m.duration != d) mediaItem.add(m.copyWith(duration: d));
    });
    _player.positionStream.listen((p) {
      if (_sessionTrack != null && p > _sessionMax) _sessionMax = p;
    });
    // Corazón y descargas cambian desde cualquier pantalla: se refleja en la cola y la notificación.
    _library.changes.listen((_) => _refreshFromLibrary());
    playbackState.add(PlaybackState(
      repeatMode: AudioServiceRepeatMode.none,
      shuffleMode: AudioServiceShuffleMode.none,
    ));
  }

  // ---------------------------------------------------------------- estado

  void _broadcast() {
    final isPreparing = preparing.value != null;
    final playing = isPreparing ? _wantPlay : _player.playing;
    playbackState.add(playbackState.value.copyWith(
      controls: [
        MediaControl.skipToPrevious,
        if (playing) MediaControl.pause else MediaControl.play,
        MediaControl.skipToNext,
        if (current != null)
          MediaControl.custom(
            androidIcon: current!.liked ? 'drawable/ic_heart_filled' : 'drawable/ic_heart',
            label: current!.liked ? 'Quitar de Tus me gusta' : 'Me gusta',
            name: 'like',
          ),
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
        MediaAction.skipToQueueItem,
      },
      androidCompactActionIndices: const [0, 1, 2],
      processingState: isPreparing
          ? AudioProcessingState.loading
          : const {
              ProcessingState.idle: AudioProcessingState.idle,
              ProcessingState.loading: AudioProcessingState.loading,
              ProcessingState.buffering: AudioProcessingState.buffering,
              ProcessingState.ready: AudioProcessingState.ready,
              ProcessingState.completed: AudioProcessingState.completed,
            }[_player.processingState]!,
      // Mientras se prepara una canción se informa "sonando" para que Android
      // mantenga vivo el servicio (si no, HyperOS puede cerrarlo con la pantalla apagada).
      playing: playing,
      updatePosition: _player.position,
      bufferedPosition: _player.bufferedPosition,
      speed: _player.speed,
      queueIndex: _index >= 0 ? _index : null,
    ));
  }

  void _publishQueue() => queue.add([for (final t in _tracks) t.toMediaItem()]);

  // ---------------------------------------------------------------- cola

  /// Reproduce [list] empezando en [start] (la lista pasa a ser la cola).
  Future<void> playTracks(List<Track> list, int start) async {
    if (list.isEmpty) return;
    list = _library.enrichAll(list);
    _original = List.of(list);
    final first = list[start];
    if (playbackState.value.shuffleMode == AudioServiceShuffleMode.all) {
      _tracks = [first, ...(List.of(list)..removeAt(start))..shuffle(_rng)];
      _index = 0;
    } else {
      _tracks = List.of(list);
      _index = start;
    }
    _publishQueue();
    // Las precargas de la lista anterior ya no sirven.
    _repo.retainPrefetches({for (var k = 0; k <= 2 && _index + k < _tracks.length; k++) _tracks[_index + k].id});
    await _playIndex(_index);
  }

  /// "Reproducir después": justo después de la actual.
  void playNext(Track t) {
    t = _library.enrich(t);
    if (_index < 0) {
      unawaited(playTracks([t], 0));
      return;
    }
    _tracks.insert(_index + 1, t);
    _original.add(t);
    _publishQueue();
    _prefetchUpcoming();
  }

  /// "Añadir a la cola": al final.
  void addToQueue(Track t) {
    t = _library.enrich(t);
    if (_index < 0) {
      unawaited(playTracks([t], 0));
      return;
    }
    _tracks.add(t);
    _original.add(t);
    _publishQueue();
    _prefetchUpcoming();
  }

  @override
  Future<void> removeQueueItemAt(int index) async {
    if (index == _index || index < 0 || index >= _tracks.length) return;
    final t = _tracks.removeAt(index);
    _original.remove(t);
    if (index < _index) _index--;
    _publishQueue();
    _broadcast();
  }

  @override
  Future<void> skipToQueueItem(int index) => _playIndex(index);

  int? _nextIndex({bool userSkip = false}) {
    if (_tracks.isEmpty) return null;
    if (_index + 1 < _tracks.length) return _index + 1;
    final repeat = playbackState.value.repeatMode;
    if (repeat == AudioServiceRepeatMode.all || (userSkip && repeat == AudioServiceRepeatMode.one)) return 0;
    return null;
  }

  @override
  Future<void> skipToNext() async {
    final next = _nextIndex(userSkip: true);
    if (next != null) await _playIndex(next);
  }

  @override
  Future<void> skipToPrevious() async {
    if (_player.position > const Duration(seconds: 3) || _index <= 0) {
      await _player.seek(Duration.zero);
      return;
    }
    await _playIndex(_index - 1);
  }

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async {
    final cur = current;
    if (shuffleMode == AudioServiceShuffleMode.all) {
      // Fisher-Yates con la canción actual primero (como en el escritorio).
      final rest = List.of(_tracks);
      if (cur != null) rest.remove(cur);
      rest.shuffle(_rng);
      _tracks = [?cur, ...rest];
      _index = cur == null ? -1 : 0;
    } else {
      _tracks = List.of(_original);
      _index = cur == null ? -1 : _tracks.indexOf(cur);
    }
    playbackState.add(playbackState.value.copyWith(shuffleMode: shuffleMode));
    _publishQueue();
    _broadcast();
    _prefetchUpcoming();
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async {
    playbackState.add(playbackState.value.copyWith(repeatMode: repeatMode));
    _prefetchUpcoming();
  }

  // ---------------------------------------------------------------- reproducción

  Future<void> _playIndex(int i) async {
    if (i < 0 || i >= _tracks.length) return;
    _endSession(_player.processingState == ProcessingState.completed ? 'ended' : 'skipped');
    final token = ++_loadToken;
    _index = i;
    _retried = false;
    final t = _tracks[i] = _library.enrich(_tracks[i]);
    final sw = Stopwatch()..start();
    _wantPlay = true;
    mediaItem.add(t.toMediaItem());
    preparing.add(Preparing(t, DateTime.now()));
    _broadcast();
    unawaited(_player.pause());
    await _loadAndPlay(t, token, sw);
  }

  Future<void> _loadAndPlay(Track t, int token, Stopwatch sw, {Duration? startAt}) async {
    final local = _library.localUri(t.id);
    if (local != null) {
      // Descargada: suena al instante y sin internet.
      try {
        await _player.setAudioSource(AudioSource.uri(Uri.parse(local)), initialPosition: startAt);
        if (token != _loadToken) return;
        _startedOk(t, token, sw, StreamSource.local, offline: true);
        return;
      } catch (e) {
        if (token != _loadToken) return;
        // El archivo se borró desde otra app: se olvida y suena por internet.
        debugPrint('DRTIME archivo local no disponible ${t.id}: $e');
        await _library.clearDownload(t.id);
      }
    }
    try {
      final (stream, source) = await _repo.resolve(t.id);
      if (token != _loadToken) return;
      await _player.setAudioSource(
        AudioSource.uri(Uri.parse(stream.url), headers: stream.headers),
        initialPosition: startAt,
      );
      if (token != _loadToken) return;
      _startedOk(t, token, sw, source, offline: false);
    } catch (e) {
      if (token != _loadToken) return;
      // Un enlace guardado puede haber caducado: se pide uno nuevo una vez.
      if (!_retried) {
        _retried = true;
        _repo.invalidate(t.id);
        return _loadAndPlay(t, token, sw, startAt: startAt);
      }
      preparing.add(null);
      _wantPlay = false;
      _broadcast();
      errors.add('No se pudo reproducir "${t.title}": $e');
      debugPrint('DRTIME error ${t.id}: $e');
    }
  }

  void _startedOk(Track t, int token, Stopwatch sw, StreamSource source, {required bool offline}) {
    preparing.add(null);
    if (_sessionTrack?.id != t.id) {
      _sessionTrack = t;
      _sessionStart = DateTime.now();
      _sessionMax = Duration.zero;
    }
    _sessionOffline = offline;
    if (_wantPlay) {
      unawaited(_player.play());
      unawaited(_measureStart(t, token, sw, source));
    }
    _broadcast();
    _prefetchUpcoming();
  }

  /// Guarda en el historial la canción que estaba sonando.
  void _endSession(String reason) {
    final t = _sessionTrack;
    final start = _sessionStart;
    _sessionTrack = null;
    _sessionStart = null;
    if (t == null || start == null) return;
    final listened = reason == 'ended' && t.duration != null ? t.duration! : _sessionMax;
    unawaited(_library
        .recordPlay(t, startedAt: start, listened: listened, endReason: reason, offline: _sessionOffline)
        .catchError((Object e) => debugPrint('historial: $e')));
  }

  // ---------------------------------------------------------------- biblioteca

  /// Me gusta / quitar de Tus me gusta.
  Future<bool> toggleLike(Track t) => _library.toggleLike(t);

  @override
  Future<dynamic> customAction(String name, [Map<String, dynamic>? extras]) async {
    if (name == 'like' && current != null) await toggleLike(current!);
  }

  void _refreshFromLibrary() {
    if (_tracks.isEmpty) return;
    _tracks = _library.enrichAll(_tracks);
    _original = _library.enrichAll(_original);
    final cur = current;
    if (cur != null) {
      final m = mediaItem.value;
      final updated = cur.toMediaItem();
      mediaItem.add(m?.duration != null && updated.duration == null ? updated.copyWith(duration: m!.duration) : updated);
    }
    _publishQueue();
    _broadcast();
  }

  Future<void> _measureStart(Track t, int token, Stopwatch sw, StreamSource source) async {
    try {
      await _player.positionStream
          .firstWhere((p) => p > Duration.zero)
          .timeout(const Duration(seconds: 60));
    } catch (_) {
      return;
    }
    if (token != _loadToken) return;
    final timing = StartTiming(t, sw.elapsed, source, DateTime.now());
    debugPrint('DRTIME toque→sonido "${t.title}": ${sw.elapsedMilliseconds} ms (${source.label})');
    startTimings.add([timing, ...startTimings.value].take(12).toList());
  }

  /// Precarga las 2 siguientes de la cola (según aleatorio y repetir).
  void _prefetchUpcoming() {
    if (_tracks.isEmpty || _index < 0) return;
    final repeatAll = playbackState.value.repeatMode == AudioServiceRepeatMode.all;
    for (var k = 1; k <= 2; k++) {
      var j = _index + k;
      if (j >= _tracks.length) {
        if (!repeatAll) break;
        j %= _tracks.length;
      }
      // Las descargadas no necesitan yt-dlp.
      if (j != _index && _library.localUri(_tracks[j].id) == null) _repo.prefetch(_tracks[j].id);
    }
  }

  void _onCompleted() {
    if (playbackState.value.repeatMode == AudioServiceRepeatMode.one) {
      _endSession('ended');
      final t = current;
      if (t != null) {
        _sessionTrack = t;
        _sessionStart = DateTime.now();
        _sessionMax = Duration.zero;
      }
      _player.seek(Duration.zero).then((_) => _player.play());
      return;
    }
    final next = _nextIndex();
    if (next != null) {
      unawaited(_playIndex(next));
    } else {
      _wantPlay = false;
      _endSession('ended');
      _player.pause().then((_) => _player.seek(Duration.zero));
    }
  }

  /// Error en plena reproducción (p. ej. el enlace caducó): se recupera una vez
  /// desde la misma posición con un enlace nuevo.
  void _onPlaybackError(Object e) {
    final t = current;
    if (t == null || preparing.value != null) return;
    debugPrint('DRTIME error durante la reproducción ${t.id}: $e');
    if (_retried) {
      errors.add('Se interrumpió "${t.title}". Revisa tu conexión.');
      return;
    }
    _retried = true;
    final pos = _player.position;
    _repo.invalidate(t.id);
    final token = ++_loadToken;
    preparing.add(Preparing(t, DateTime.now()));
    _broadcast();
    unawaited(_loadAndPlay(t, token, Stopwatch()..start(), startAt: pos));
  }

  @override
  Future<void> play() async {
    _wantPlay = true;
    if (preparing.value != null) {
      _broadcast();
      return;
    }
    if (_player.audioSource == null && current != null) return _playIndex(_index);
    await _player.play();
  }

  @override
  Future<void> pause() async {
    _wantPlay = false;
    _broadcast();
    await _player.pause();
  }

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> stop() async {
    _endSession('closed');
    _wantPlay = false;
    _loadToken++;
    preparing.add(null);
    await _player.stop();
    await super.stop();
  }

  /// Si el usuario cierra la app desde recientes y la música está en pausa,
  /// se detiene el servicio. Si está sonando, sigue sonando.
  @override
  Future<void> onTaskRemoved() async {
    if (!_wantPlay) await stop();
  }
}
