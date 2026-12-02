import 'package:audio_service/audio_service.dart';

/// Una canción. En la F1 todas vienen de YouTube; en la F2 habrá locales.
class Track {
  const Track({required this.id, required this.title, required this.artist, this.duration});

  /// ID de YouTube (11 caracteres).
  final String id;
  final String title;
  final String artist;
  final Duration? duration;

  /// Miniatura 16:9 sin franjas negras (siempre existe).
  String get thumbnail => 'https://i.ytimg.com/vi/$id/mqdefault.jpg';

  /// Miniatura grande 1280x720 (casi siempre existe; si no, usar [thumbnail]).
  String get thumbnailLarge => 'https://i.ytimg.com/vi/$id/hq720.jpg';

  factory Track.fromYtDlp(Map<String, dynamic> e) {
    final seconds = (e['duration'] as num?)?.round();
    var artist = (e['channel'] ?? e['uploader'] ?? '') as String;
    // Los canales automáticos de YouTube Music terminan en " - Topic".
    if (artist.endsWith(' - Topic')) artist = artist.substring(0, artist.length - 8);
    final title = (e['title'] ?? 'Sin título') as String;
    // Sin canal: se toma de "Artista - Canción" en el título.
    if (artist.isEmpty) {
      final dash = RegExp(r'\s[-–—]\s').firstMatch(title);
      if (dash != null) artist = title.substring(0, dash.start).trim();
    }
    return Track(
      id: e['id'] as String,
      title: title,
      artist: artist.isEmpty ? 'Artista desconocido' : artist,
      duration: seconds == null || seconds <= 0 ? null : Duration(seconds: seconds),
    );
  }

  MediaItem toMediaItem() => MediaItem(
        id: id,
        title: title,
        artist: artist,
        duration: duration,
        artUri: Uri.parse(thumbnail),
      );

  factory Track.fromMediaItem(MediaItem m) =>
      Track(id: m.id, title: m.title, artist: m.artist ?? '', duration: m.duration);

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'artist': artist,
        if (duration != null) 'duration': duration!.inSeconds,
      };

  factory Track.fromJson(Map<String, dynamic> j) => Track(
        id: j['id'] as String,
        title: j['title'] as String,
        artist: j['artist'] as String,
        duration: j['duration'] == null ? null : Duration(seconds: j['duration'] as int),
      );
}
