import 'package:dr_music_free/core/format.dart';
import 'package:dr_music_free/data/models/track.dart';
import 'package:dr_music_free/data/youtube/ytdlp.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('greeting (igual que el escritorio)', () {
    String at(int h, int m) => greeting(DateTime(2026, 1, 1, h, m));
    test('mañana 5:00–11:59', () {
      expect(at(5, 0), 'Buenos días');
      expect(at(11, 59), 'Buenos días');
    });
    test('tarde 12:00–18:29', () {
      expect(at(12, 0), 'Buenas tardes');
      expect(at(18, 29), 'Buenas tardes');
    });
    test('noche 18:30–4:59', () {
      expect(at(18, 30), 'Buenas noches');
      expect(at(4, 59), 'Buenas noches');
    });
  });

  test('formatDuration', () {
    expect(formatDuration(const Duration(seconds: 285)), '4:45');
    expect(formatDuration(const Duration(hours: 1, minutes: 2, seconds: 3)), '1:02:03');
    expect(formatDuration(null), '--:--');
  });

  test('Track.fromYtDlp quita " - Topic" y redondea la duración', () {
    final t = Track.fromYtDlp({'id': 'oWBf9hfW_4Y', 'title': 'Rebelión', 'channel': 'Joe Arroyo - Topic', 'duration': 284.6});
    expect(t.artist, 'Joe Arroyo');
    expect(t.duration, const Duration(seconds: 285));
  });

  test('ResolvedStream toma la caducidad del enlace', () {
    final s = ResolvedStream.fromYtDlp({
      'url': 'https://rr1.googlevideo.com/videoplayback?expire=1800000000&itag=140',
      'http_headers': {'User-Agent': 'x'},
      'ext': 'm4a',
    });
    expect(s.expiresAt, DateTime.fromMillisecondsSinceEpoch(1800000000 * 1000));
    expect(s.headers['User-Agent'], 'x');
  });

  test('YtDlpException deja solo la línea ERROR', () {
    final e = YtDlpException('WARNING: algo\nERROR: [youtube] abc: Video unavailable\n');
    expect(e.message, '[youtube] abc: Video unavailable');
  });
}
