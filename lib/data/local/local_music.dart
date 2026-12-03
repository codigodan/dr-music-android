import 'dart:async';

import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/track.dart';

/// Música guardada en el celular (MediaStore de Android, vía LocalMusicBridge.kt).
class LocalMusic {
  static const _channel = MethodChannel('drmusic/local');
  final _art = <String, Future<String?>>{};

  /// Permiso para leer audio: READ_MEDIA_AUDIO en Android 13+, almacenamiento antes.
  Future<Permission> _permission() async {
    final audio = await Permission.audio.status;
    // En Android 12 o anterior Permission.audio no aplica (queda "denegado" para siempre).
    return audio.isGranted || await _isAndroid13() ? Permission.audio : Permission.storage;
  }

  Future<bool> _isAndroid13() async {
    final v = await _channel.invokeMethod<int>('sdkInt').catchError((_) => 33);
    return (v ?? 33) >= 33;
  }

  Future<bool> hasPermission() async => (await _permission()).isGranted;

  /// Pide el permiso. Devuelve null si Android ya no deja preguntar (hay que ir a Ajustes).
  Future<bool?> requestPermission() async {
    final p = await _permission();
    final s = await p.request();
    if (s.isGranted) return true;
    if (s.isPermanentlyDenied) return null;
    return false;
  }

  Future<void> openSettings() => openAppSettings();

  /// Lista las canciones del celular (sin las descargas de la app).
  Future<List<Track>> scan() async {
    final rows = await _channel.invokeListMethod<Map>('scan') ?? const [];
    return [for (final r in rows) _toTrack(r.cast<String, Object?>())];
  }

  Track _toTrack(Map<String, Object?> r) {
    final fileName = (r['fileName'] as String?) ?? '';
    var title = (r['title'] as String?)?.trim() ?? '';
    if (title.isEmpty) title = fileName.replaceAll(RegExp(r'\.[^.]+$'), '');
    var artist = (r['artist'] as String?)?.trim() ?? '';
    if (artist.isEmpty || artist == '<unknown>') artist = 'Artista desconocido';
    var album = (r['album'] as String?)?.trim();
    // Sin etiquetas, Android usa el nombre de la carpeta como álbum: eso no es un álbum.
    final folder = (r['folder'] as String?)?.trim();
    if (album == null || album.isEmpty || album == '<unknown>' || album == folder) album = null;
    final ms = (r['durationMs'] as num?)?.toInt();
    return Track(
      id: '${Track.localPrefix}${r['id']}',
      title: title,
      artist: artist,
      album: album,
      duration: ms == null || ms <= 0 ? null : Duration(milliseconds: ms),
      localUri: r['uri'] as String,
    );
  }

  /// Ruta del JPG con la carátula del archivo (null si no tiene).
  Future<String?> art(String trackId) {
    if (!trackId.startsWith(Track.localPrefix)) return Future.value();
    return _art[trackId] ??= _channel
        .invokeMethod<String>('art', {'id': int.parse(trackId.substring(Track.localPrefix.length))})
        .catchError((_) => null);
  }
}

/// Instancia única (la usan las carátulas y el reproductor).
final localMusic = LocalMusic();
