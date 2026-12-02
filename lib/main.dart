// PRUEBA TÉCNICA de yt-dlp en Android (antes de la F1).
// Esta pantalla se reemplazará por la interfaz real de DR Music Free.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

const _autotest = String.fromEnvironment('AUTOTEST');

class YtDlp {
  static const _ch = MethodChannel('drmusic/ytdlp');
  static const progress = EventChannel('drmusic/ytdlp/progress');

  static Future<String?> init() => _ch.invokeMethod<String>('init');

  static Future<List<Map<String, dynamic>>> search(String q, {int limit = 15}) async {
    final out = await _ch.invokeMethod<String>('search', {'query': q, 'limit': limit});
    final j = jsonDecode(out!) as Map<String, dynamic>;
    return (j['entries'] as List).cast<Map<String, dynamic>>();
  }

  static Future<Map<String, dynamic>> resolve(String id) async {
    final out = await _ch.invokeMethod<String>('resolve', {'id': id});
    return jsonDecode(out!) as Map<String, dynamic>;
  }

  static Future<String?> download(String id, String dir) =>
      _ch.invokeMethod<String>('download', {'id': id, 'dir': dir});

  static Future<Map> update() async => (await _ch.invokeMethod<Map>('update'))!;
}

void main() => runApp(const PruebaApp());

class PruebaApp extends StatelessWidget {
  const PruebaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DR Music Free',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF08090B),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF22A6F2),
          surface: Color(0xFF121418),
        ),
      ),
      home: const PruebaPage(),
    );
  }
}

class PruebaPage extends StatefulWidget {
  const PruebaPage({super.key});

  @override
  State<PruebaPage> createState() => _PruebaPageState();
}

class _PruebaPageState extends State<PruebaPage> {
  final _player = AudioPlayer(useProxyForRequestHeaders: false);
  final _query = TextEditingController(text: _autotest.isEmpty ? 'Joe Arroyo Rebelion' : _autotest);
  final _log = <String>[];
  List<Map<String, dynamic>> _results = [];
  String _version = '...';
  Map<String, dynamic>? _current;
  double? _dlProgress;
  bool _busy = false;

  void log(String m) {
    final t = DateTime.now().toIso8601String().substring(11, 19);
    debugPrint('DRTEST $m');
    setState(() => _log.insert(0, '$t  $m'));
  }

  @override
  void initState() {
    super.initState();
    YtDlp.progress.receiveBroadcastStream().listen((e) {
      setState(() => _dlProgress = (e['progress'] as num).toDouble());
    });
    _start();
  }

  Future<void> _start() async {
    final sw = Stopwatch()..start();
    try {
      final v = await YtDlp.init();
      setState(() => _version = v ?? '?');
      log('yt-dlp $v listo en ${sw.elapsedMilliseconds} ms');
    } catch (e) {
      log('ERROR init: $e');
      return;
    }
    if (_autotest.isNotEmpty) unawaited(_autoTest());
  }

  Future<void> _search() async {
    setState(() => _busy = true);
    final sw = Stopwatch()..start();
    try {
      final r = await YtDlp.search(_query.text);
      setState(() => _results = r);
      log('búsqueda: ${r.length} resultados en ${sw.elapsedMilliseconds} ms');
    } catch (e) {
      log('ERROR búsqueda: $e');
    } finally {
      setState(() => _busy = false);
    }
  }

  Future<void> _play(Map<String, dynamic> e) async {
    setState(() => _busy = true);
    final sw = Stopwatch()..start();
    try {
      final info = await YtDlp.resolve(e['id']);
      final headers = (info['http_headers'] as Map?)?.map((k, v) => MapEntry('$k', '$v'));
      log('audio: ${info['ext']} ${info['acodec']} ${info['abr']} kbps, '
          '${((info['filesize'] ?? info['filesize_approx'] ?? 0) / 1048576).toStringAsFixed(2)} MB '
          '(resuelto en ${sw.elapsedMilliseconds} ms)');
      setState(() => _current = e);
      await _player.setAudioSource(AudioSource.uri(Uri.parse(info['url']), headers: headers));
      unawaited(_player.play());
      log('reproduciendo "${e['title']}" (inició en ${sw.elapsedMilliseconds} ms)');
    } catch (err) {
      log('ERROR reproducir: $err');
    } finally {
      setState(() => _busy = false);
    }
  }

  Future<void> _download(Map<String, dynamic> e) async {
    final dir = Directory('${(await getExternalStorageDirectory())!.path}/Música');
    await dir.create(recursive: true);
    final sw = Stopwatch()..start();
    setState(() => _dlProgress = 0);
    try {
      final path = await YtDlp.download(e['id'], dir.path);
      final f = File(path!);
      log('descargado: ${f.uri.pathSegments.last} '
          '${(await f.length() / 1048576).toStringAsFixed(2)} MB en ${sw.elapsedMilliseconds} ms');
    } catch (err) {
      log('ERROR descarga: $err');
    } finally {
      setState(() => _dlProgress = null);
    }
  }

  Future<void> _update() async {
    log('actualizando yt-dlp...');
    final sw = Stopwatch()..start();
    try {
      final r = await YtDlp.update();
      setState(() => _version = '${r['version']}');
      log('actualización: ${r['status']} -> ${r['version']} (${sw.elapsedMilliseconds} ms)');
    } catch (e) {
      log('ERROR actualización: $e');
    }
  }

  Future<void> _autoTest() async {
    log('PRUEBA AUTOMÁTICA');
    await _update(); // mismo código que el botón "Actualizar YouTube (yt-dlp)"
    await _search();
    if (_results.isEmpty) return;
    final first = _results.first;
    await _play(first);
    for (var i = 1; i <= 9; i++) {
      await Future.delayed(const Duration(seconds: 10));
      log('posición ${_player.position.inSeconds}s / ${_player.duration?.inSeconds}s, '
          'estado ${_player.processingState.name}, sonando=${_player.playing}');
    }
    final ok = _player.position.inSeconds > 60;
    log(ok ? 'OK: reproducción pasó de 1 minuto' : 'FALLO: no pasó de 1 minuto');
    await _download(first);
    log('FIN PRUEBA');
  }

  String _fmt(Duration? d) => d == null
      ? '--:--'
      : '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('DR Music Free · prueba yt-dlp'),
        backgroundColor: const Color(0xFF121418),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                Expanded(child: Text('yt-dlp $_version', style: const TextStyle(color: Color(0xFFA3ABB8)))),
                TextButton(onPressed: _update, child: const Text('Actualizar YouTube (yt-dlp)')),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: _query,
                    onSubmitted: (_) => _search(),
                    decoration: const InputDecoration(hintText: 'Buscar en YouTube'),
                  ),
                ),
                IconButton(onPressed: _busy ? null : _search, icon: const Icon(Icons.search)),
              ]),
            ),
            if (_busy || _dlProgress != null)
              LinearProgressIndicator(value: _dlProgress == null ? null : _dlProgress! / 100),
            if (_current != null)
              StreamBuilder<Duration>(
                stream: _player.positionStream,
                builder: (context, s) => ListTile(
                  title: Text('${_current!['title']}', maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text('${_fmt(s.data)} / ${_fmt(_player.duration)}'),
                  trailing: IconButton(
                    icon: Icon(_player.playing ? Icons.pause : Icons.play_arrow),
                    onPressed: () => _player.playing ? _player.pause() : _player.play(),
                  ),
                ),
              ),
            Expanded(
              flex: 3,
              child: ListView(
                children: [
                  for (final e in _results)
                    ListTile(
                      dense: true,
                      title: Text('${e['title']}', maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text('${e['channel'] ?? e['uploader'] ?? ''} · ${_fmt(Duration(seconds: (e['duration'] as num?)?.toInt() ?? 0))}'),
                      onTap: () => _play(e),
                      trailing: IconButton(icon: const Icon(Icons.download), onPressed: () => _download(e)),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              flex: 2,
              child: ListView(
                padding: const EdgeInsets.all(8),
                children: [
                  for (final l in _log)
                    Text(l, style: const TextStyle(fontSize: 11, fontFamily: 'monospace', color: Color(0xFFA3ABB8))),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
