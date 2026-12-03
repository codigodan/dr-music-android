import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'radio_station.dart';

/// Cliente de la API abierta de Radio Browser (https://api.radio-browser.info).
///
/// all.api.radio-browser.info reparte entre los servidores de la comunidad; si
/// falla se prueban otros. Se identifica con un User-Agent propio, como pide la API.
class RadioBrowser {
  static const _servers = [
    'all.api.radio-browser.info',
    'de1.api.radio-browser.info',
    'de2.api.radio-browser.info',
    'fi1.api.radio-browser.info',
  ];
  static const _userAgent = 'DRMusicFree/1.0 (Android)';

  final _http = HttpClient()
    ..connectionTimeout = const Duration(seconds: 8)
    ..userAgent = _userAgent;
  int _server = 0;

  Future<Object?> _get(String path, [Map<String, String>? query]) async {
    Object? lastError;
    for (var attempt = 0; attempt < _servers.length; attempt++) {
      final host = _servers[(_server + attempt) % _servers.length];
      try {
        final req = await _http.getUrl(Uri.https(host, path, query));
        final res = await req.close().timeout(const Duration(seconds: 12));
        if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
        final body = await res.transform(utf8.decoder).join().timeout(const Duration(seconds: 15));
        _server = (_server + attempt) % _servers.length;
        return jsonDecode(body);
      } catch (e) {
        debugPrint('DRRADIO $host falló: $e');
        lastError = e;
      }
    }
    throw Exception('Sin conexión con Radio Browser ($lastError)');
  }

  Future<List<RadioStation>> _stations(Map<String, String> query) async {
    final data = await _get('/json/stations/search', {
      'hidebroken': 'true',
      'order': 'clickcount',
      'reverse': 'true',
      'limit': '80',
      ...query,
    });
    final seen = <String>{};
    return [
      for (final j in (data as List).cast<Map<String, dynamic>>())
        if ((j['url_resolved'] ?? j['url'] ?? '').toString().isNotEmpty && seen.add(j['stationuuid'] as String))
          RadioStation.fromApi(j),
    ];
  }

  /// Las más escuchadas de un país.
  Future<List<RadioStation>> top(String countryCode) => _stations({'countrycode': countryCode});

  /// Por género (etiqueta), opcionalmente en un país.
  Future<List<RadioStation>> byTag(String tag, {String? countryCode}) =>
      _stations({'tag': tag, 'countrycode': ?countryCode});

  /// Por nombre o género a la vez (lo que escriba el usuario).
  Future<List<RadioStation>> search(String text, {String? countryCode}) async {
    final results = await Future.wait([
      _stations({'name': text, 'countrycode': ?countryCode}),
      _stations({'tag': text.toLowerCase(), 'countrycode': ?countryCode}),
    ]);
    final seen = <String>{};
    return [
      for (final s in [...results[0], ...results[1]])
        if (seen.add(s.uuid)) s,
    ];
  }

  /// Países con emisoras, ordenados por nombre en español.
  Future<List<RadioCountry>> countries() async {
    final data = await _get('/json/countries', {'hidebroken': 'true'});
    final list = [
      for (final j in (data as List).cast<Map<String, dynamic>>())
        if ((j['iso_3166_1'] as String?)?.length == 2 && ((j['stationcount'] as num?) ?? 0) > 0)
          RadioCountry(
            (j['iso_3166_1'] as String).toUpperCase(),
            countryName(j['iso_3166_1'] as String, j['name'] as String),
            (j['stationcount'] as num).toInt(),
          ),
    ];
    final byCode = <String, RadioCountry>{};
    for (final c in list) {
      final prev = byCode[c.code];
      if (prev == null || c.stations > prev.stations) byCode[c.code] = c;
    }
    return byCode.values.toList()..sort((a, b) => _plain(a.name).compareTo(_plain(b.name)));
  }

  /// Avisa a Radio Browser que se escuchó la emisora (así ordena las populares).
  void click(String uuid) => unawaited(_get('/json/url/$uuid').then((_) {}, onError: (_) {}));

  static String _plain(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[áä]'), 'a')
      .replaceAll(RegExp('[éë]'), 'e')
      .replaceAll(RegExp('[íï]'), 'i')
      .replaceAll(RegExp('[óö]'), 'o')
      .replaceAll(RegExp('[úü]'), 'u');
}
