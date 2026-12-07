import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../library/library_repository.dart';
import '../radio/radio_repository.dart';

/// Resumen de una copia (para mostrar antes de importar y después de exportar).
class BackupSummary {
  const BackupSummary({
    required this.liked,
    required this.playlists,
    required this.plays,
    required this.stations,
    this.exportedAt,
  });

  final int liked;
  final int playlists;
  final int plays;
  final int stations;
  final DateTime? exportedAt;

  @override
  String toString() => [
        '$liked ${liked == 1 ? 'me gusta' : 'me gusta'}',
        '$playlists ${playlists == 1 ? 'lista' : 'listas'}',
        '$plays ${plays == 1 ? 'escucha' : 'escuchas'} en el historial',
        '$stations ${stations == 1 ? 'emisora favorita' : 'emisoras favoritas'}',
      ].join(' · ');
}

class BackupException implements Exception {
  const BackupException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Copia de seguridad en un archivo JSON: me gusta, listas, historial, emisoras, letras
/// guardadas (con correcciones y sincronía) y ajustes. No incluye archivos de música.
class BackupService {
  BackupService(this._library, this._radio, this._prefs);

  final LibraryRepository _library;
  final RadioRepository _radio;
  final SharedPreferences _prefs;

  static const format = 'dr-music-free-backup';
  static const version = 1;

  /// En orden: primero lo que otras tablas referencian.
  static const _tables = ['songs', 'genres', 'playlists', 'playlist_items', 'plays', 'radio_stations', 'lyrics', 'lyrics_queries'];

  /// Ajustes que viajan en la copia (no los internos: yt-dlp, actualizaciones, caché de "Para ti").
  static bool _isUserPref(String k) =>
      k.startsWith('settings.') || k == 'search.recent' || k == 'radio.country';

  Database get _db => _library.database;

  Future<String> exportJson() async {
    final tables = <String, List<Map<String, Object?>>>{};
    for (final t in _tables) {
      tables[t] = await _db.query(t);
    }
    final prefs = <String, Object?>{
      for (final k in _prefs.getKeys().where(_isUserPref)) k: _prefs.get(k),
    };
    return const JsonEncoder.withIndent(' ').convert({
      'format': format,
      'version': version,
      'dbVersion': await _db.getVersion(),
      'exportedAt': DateTime.now().toIso8601String(),
      'tables': tables,
      'settings': prefs,
    });
  }

  /// Lee y comprueba una copia sin aplicarla.
  static Map<String, dynamic> parse(String text) {
    final Object? j;
    try {
      j = jsonDecode(text);
    } catch (_) {
      throw const BackupException('El archivo no es una copia de DR Music Free.');
    }
    if (j is! Map<String, dynamic> || j['format'] != format || j['tables'] is! Map) {
      throw const BackupException('El archivo no es una copia de DR Music Free.');
    }
    if ((j['version'] as num? ?? 0) > version) {
      throw const BackupException('La copia es de una versión más nueva de la app. Actualiza la app primero.');
    }
    return j;
  }

  static BackupSummary summary(Map<String, dynamic> j) {
    List<Map> rows(String t) => ((j['tables'] as Map)[t] as List? ?? const []).whereType<Map>().toList();
    return BackupSummary(
      liked: rows('songs').where((r) => r['liked'] == 1).length,
      playlists: rows('playlists').length,
      plays: rows('plays').length,
      stations: rows('radio_stations').where((r) => r['favorite'] == 1).length,
      exportedAt: DateTime.tryParse('${j['exportedAt']}'),
    );
  }

  Future<BackupSummary> currentSummary() async => summary(parse(await exportJson()));

  /// Reemplaza la biblioteca por la de la copia. Las canciones descargadas en este
  /// celular se conservan (aunque no estén en la copia) y sus archivos no se tocan.
  Future<void> import(Map<String, dynamic> j) async {
    final data = (j['tables'] as Map).cast<String, dynamic>();
    // Descargas de este celular: se conservan con su archivo.
    final localFiles = {
      for (final r in await _db.query('songs', where: 'file_uri IS NOT NULL')) r['id'] as String: r,
    };
    await _db.transaction((txn) async {
      for (final t in _tables.reversed) {
        await txn.delete(t);
      }
      for (final t in _tables) {
        final columns = {
          for (final c in await txn.rawQuery('PRAGMA table_info($t)')) c['name'] as String,
        };
        if (columns.isEmpty) continue;
        final imported = <String>{};
        for (final raw in (data[t] as List? ?? const []).whereType<Map>()) {
          final row = {
            for (final e in raw.entries)
              if (columns.contains(e.key)) e.key as String: e.value,
          };
          if (t == 'songs') {
            final id = row['id'] as String?;
            if (id == null) continue;
            imported.add(id);
            final here = localFiles[id];
            if (here != null) {
              for (final k in ['file_uri', 'file_size', 'file_ext', 'downloaded_at']) {
                row[k] = here[k];
              }
            }
          }
          await txn.insert(t, row, conflictAlgorithm: ConflictAlgorithm.replace);
        }
        if (t == 'songs') {
          for (final e in localFiles.entries) {
            if (!imported.contains(e.key)) await txn.insert('songs', e.value);
          }
        }
      }
    });
    final settings = (j['settings'] as Map? ?? const {}).cast<String, dynamic>();
    for (final e in settings.entries) {
      if (!_isUserPref(e.key)) continue;
      final v = e.value;
      if (v is bool) {
        await _prefs.setBool(e.key, v);
      } else if (v is int) {
        await _prefs.setInt(e.key, v);
      } else if (v is double) {
        await _prefs.setDouble(e.key, v);
      } else if (v is String) {
        await _prefs.setString(e.key, v);
      } else if (v is List) {
        await _prefs.setStringList(e.key, v.map((x) => '$x').toList());
      }
    }
    await _prefs.remove('foryou.v1'); // "Para ti" se vuelve a armar con el historial importado
    await _library.reloadAll();
    await _radio.load();
  }
}
