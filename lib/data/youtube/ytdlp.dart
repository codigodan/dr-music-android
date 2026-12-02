import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/track.dart';

/// Error de yt-dlp con un mensaje legible.
class YtDlpException implements Exception {
  YtDlpException(String raw) : message = _clean(raw);

  final String message;

  static String _clean(String raw) {
    // yt-dlp escribe "ERROR: ..." en stderr; nos quedamos con esa línea.
    final lines = raw.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty);
    final error = lines.where((l) => l.startsWith('ERROR:')).firstOrNull;
    return (error ?? lines.lastOrNull ?? raw).replaceFirst('ERROR: ', '');
  }

  bool get isNetwork =>
      message.contains('Unable to download') ||
      message.contains('Failed to resolve') ||
      message.contains('No address associated') ||
      message.contains('Temporary failure in name resolution') ||
      message.contains('timed out') ||
      message.contains('Network is unreachable');

  bool get isUnavailable =>
      message.contains('Video unavailable') || message.contains('Private video') || message.contains('removed');

  /// Mensaje para mostrar en la app.
  @override
  String toString() {
    if (isNetwork) return 'Sin conexión a internet. Revisa tu Wi-Fi o tus datos e intenta de nuevo.';
    if (isUnavailable) return 'Este video no está disponible.';
    if (message.contains('Sign in') || message.contains('403')) {
      return 'YouTube rechazó la solicitud. Prueba "Actualizar YouTube (yt-dlp)" en Ajustes.';
    }
    return message;
  }
}

/// Enlace de audio listo para reproducir.
class ResolvedStream {
  ResolvedStream({
    required this.url,
    required this.headers,
    required this.expiresAt,
    this.ext,
    this.codec,
    this.bitrateKbps,
    this.duration,
  });

  final String url;
  final Map<String, String> headers;
  final DateTime expiresAt;
  final String? ext;
  final String? codec;
  final double? bitrateKbps;
  final Duration? duration;

  /// Válido si le quedan al menos 10 minutos.
  bool get isFresh => expiresAt.isAfter(DateTime.now().add(const Duration(minutes: 10)));

  factory ResolvedStream.fromYtDlp(Map<String, dynamic> j) {
    final url = j['url'] as String;
    final expire = int.tryParse(Uri.parse(url).queryParameters['expire'] ?? '');
    return ResolvedStream(
      url: url,
      headers: {
        for (final e in ((j['http_headers'] as Map?) ?? {}).entries) '${e.key}': '${e.value}',
      },
      expiresAt: expire != null
          ? DateTime.fromMillisecondsSinceEpoch(expire * 1000)
          : DateTime.now().add(const Duration(hours: 5)),
      ext: j['ext'] as String?,
      codec: j['acodec'] as String?,
      bitrateKbps: (j['abr'] as num?)?.toDouble(),
      duration: (j['duration'] as num?) == null ? null : Duration(seconds: (j['duration'] as num).round()),
    );
  }

  Map<String, dynamic> toJson() => {
        'url': url,
        'headers': headers,
        'expiresAt': expiresAt.millisecondsSinceEpoch,
        'ext': ext,
        'codec': codec,
        'abr': bitrateKbps,
        'duration': duration?.inSeconds,
      };

  factory ResolvedStream.fromJson(Map<String, dynamic> j) => ResolvedStream(
        url: j['url'] as String,
        headers: (j['headers'] as Map).map((k, v) => MapEntry('$k', '$v')),
        expiresAt: DateTime.fromMillisecondsSinceEpoch(j['expiresAt'] as int),
        ext: j['ext'] as String?,
        codec: j['codec'] as String?,
        bitrateKbps: (j['abr'] as num?)?.toDouble(),
        duration: j['duration'] == null ? null : Duration(seconds: j['duration'] as int),
      );
}

/// Acceso a yt-dlp (youtubedl-android) a través del canal de Kotlin.
class YtDlp {
  static const _ch = MethodChannel('drmusic/ytdlp');

  Future<T?> _call<T>(String method, [Map<String, Object?>? args]) async {
    try {
      return await _ch.invokeMethod<T>(method, args);
    } on PlatformException catch (e) {
      throw YtDlpException(e.message ?? e.code);
    }
  }

  Future<String?> version() => _call<String>('version');

  Future<List<Track>> search(String query, {int limit = 20}) async {
    final out = await _call<String>('search', {'query': query, 'limit': limit});
    final j = jsonDecode(out!) as Map<String, dynamic>;
    return [
      for (final e in (j['entries'] as List? ?? const []).cast<Map<String, dynamic>>())
        // Solo videos (se descartan canales y listas que a veces aparecen).
        if ((e['id'] as String?)?.length == 11) Track.fromYtDlp(e),
    ];
  }

  Future<ResolvedStream> resolve(String id) async {
    final out = await _call<String>('resolve', {'id': id});
    return ResolvedStream.fromYtDlp(jsonDecode(out!) as Map<String, dynamic>);
  }

  /// Detiene la resolución en curso de [id] (precargas que ya no sirven).
  Future<void> cancel(String id) async {
    try {
      await _ch.invokeMethod('cancel', {'processId': 'resolve_$id'});
    } catch (_) {}
  }

  /// Actualiza yt-dlp al último estable. Devuelve (estado, versión).
  Future<({String status, String? version})> update() async {
    final r = await _call<Map>('update');
    return (status: '${r?['status']}', version: r?['version'] as String?);
  }
}
