import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Géneros iniciales (los mismos del escritorio).
const defaultGenres = ['Salsa', 'Reguetón', 'Vallenato', 'Electrónica', 'Popular', 'Pop', 'Rap'];

/// Base de datos SQLite de la biblioteca (esquema basado en backend/db.py del escritorio).
Future<Database> openAppDatabase() async {
  final dir = await getDatabasesPath();
  return openDatabase(
    p.join(dir, 'dr_music.db'),
    version: 5,
    // v2 (F3): emisoras de radio favoritas y recientes. v3 (F4): letras.
    // v4: correcciones de búsqueda de letra ("Buscar letra" a mano).
    onUpgrade: (db, oldVersion, _) async {
      if (oldVersion < 2) await _createRadio(db);
      if (oldVersion < 3) await _createLyrics(db);
      if (oldVersion < 4) await _createLyricsQueries(db);
      if (oldVersion < 5) await _createCovers(db);
    },
    onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
    onCreate: (db, _) async {
      final b = db.batch();
      b.execute('''
        CREATE TABLE songs (
          id TEXT PRIMARY KEY,               -- id de YouTube
          title TEXT NOT NULL,
          artist TEXT NOT NULL,
          album TEXT,
          genre TEXT,
          duration_ms INTEGER,
          label TEXT,                        -- "Álbum completo" / "En vivo"
          liked INTEGER NOT NULL DEFAULT 0,
          liked_at INTEGER,
          file_uri TEXT,                     -- content:// del M4A descargado
          file_size INTEGER,
          file_ext TEXT,
          downloaded_at INTEGER,
          play_count INTEGER NOT NULL DEFAULT 0,
          last_played_at INTEGER,
          created_at INTEGER NOT NULL
        )''');
      b.execute('''
        CREATE TABLE plays (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          song_id TEXT REFERENCES songs(id) ON DELETE SET NULL,
          title TEXT NOT NULL,
          artist TEXT NOT NULL,
          started_at INTEGER NOT NULL,
          listened_ms INTEGER NOT NULL,
          duration_ms INTEGER,
          end_reason TEXT NOT NULL,          -- ended / skipped / closed
          counted INTEGER NOT NULL,          -- 1 si se oyó >= 30 s o la mitad
          offline INTEGER NOT NULL DEFAULT 0
        )''');
      b.execute('CREATE INDEX plays_started ON plays(started_at)');
      b.execute('''
        CREATE TABLE playlists (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )''');
      b.execute('''
        CREATE TABLE playlist_items (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          playlist_id INTEGER NOT NULL REFERENCES playlists(id) ON DELETE CASCADE,
          song_id TEXT NOT NULL REFERENCES songs(id) ON DELETE CASCADE,
          position INTEGER NOT NULL,
          added_at INTEGER NOT NULL
        )''');
      b.execute('CREATE INDEX items_playlist ON playlist_items(playlist_id, position)');
      b.execute('''
        CREATE TABLE genres (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL UNIQUE,
          position INTEGER NOT NULL
        )''');
      for (var i = 0; i < defaultGenres.length; i++) {
        b.insert('genres', {'name': defaultGenres[i], 'position': i});
      }
      await b.commit(noResult: true);
      await _createRadio(db);
      await _createLyrics(db);
      await _createLyricsQueries(db);
      await _createCovers(db);
    },
  );
}

Future<void> _createRadio(Database db) => db.execute('''
  CREATE TABLE radio_stations (
    uuid TEXT PRIMARY KEY,                 -- stationuuid de Radio Browser
    name TEXT NOT NULL,
    url TEXT NOT NULL,
    favicon TEXT,
    country TEXT,
    country_code TEXT,
    tags TEXT,
    codec TEXT,
    bitrate INTEGER,
    favorite INTEGER NOT NULL DEFAULT 0,
    favorite_at INTEGER,
    last_played_at INTEGER
  )''');

/// v5: carátulas buscadas en internet para la música del celular (path null = no se encontró).
Future<void> _createCovers(Database db) => db.execute('''
  CREATE TABLE covers (
    key TEXT PRIMARY KEY,                  -- id de la canción (local:123)
    path TEXT,                             -- imagen guardada en el celular
    source TEXT,                           -- deezer / itunes / youtube
    fetched_at INTEGER NOT NULL,
    embedded_at INTEGER                    -- cuándo se guardó dentro del archivo
  )''');

Future<void> _createLyricsQueries(Database db) => db.execute('''
  CREATE TABLE lyrics_queries (
    key TEXT PRIMARY KEY,                  -- id de la canción
    title TEXT NOT NULL,                   -- título corregido por el usuario
    artist TEXT NOT NULL                   -- artista corregido (puede ser vacío)
  )''');

Future<void> _createLyrics(Database db) => db.execute('''
  CREATE TABLE lyrics (
    key TEXT PRIMARY KEY,                  -- id de la canción (YouTube o local:)
    status TEXT NOT NULL,                  -- synced / plain / instrumental / none
    synced TEXT,                           -- LRC con tiempos
    plain TEXT,
    lrclib_id INTEGER,
    fetched_at INTEGER NOT NULL,
    offset_ms INTEGER NOT NULL DEFAULT 0   -- ajuste de sincronía del usuario
  )''');
