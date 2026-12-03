import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:rxdart/rxdart.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/downloads/download_manager.dart';
import '../data/library/library_repository.dart';
import '../data/models/track.dart';

import '../data/youtube/youtube_repository.dart';
import 'dr_audio_handler.dart';

/// Se reemplazan en main() con las instancias reales.
final prefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError());
final youtubeRepositoryProvider = Provider<YoutubeRepository>((ref) => throw UnimplementedError());
final audioHandlerProvider = Provider<DrAudioHandler>((ref) => throw UnimplementedError());

final mediaItemProvider = StreamProvider<MediaItem?>((ref) => ref.watch(audioHandlerProvider).mediaItem);
final playbackStateProvider =
    StreamProvider<PlaybackState>((ref) => ref.watch(audioHandlerProvider).playbackState);
final queueProvider = StreamProvider<List<MediaItem>>((ref) => ref.watch(audioHandlerProvider).queue);
final preparingProvider = StreamProvider<Preparing?>((ref) => ref.watch(audioHandlerProvider).preparing);
final positionProvider = StreamProvider<Duration>((ref) => ref.watch(audioHandlerProvider).positionStream);
final startTimingsProvider =
    StreamProvider<List<StartTiming>>((ref) => ref.watch(audioHandlerProvider).startTimings);

// ------------------------------------------------------------------ biblioteca (F2)

final libraryProvider = Provider<LibraryRepository>((ref) => throw UnimplementedError());
final downloadManagerProvider = ChangeNotifierProvider<DownloadManager>((ref) => throw UnimplementedError());

/// Cambia cada vez que la biblioteca cambia: las pantallas lo miran para refrescarse.
final libraryRevisionProvider = StreamProvider<int>((ref) {
  final lib = ref.watch(libraryProvider);
  return lib.changes.startWith(lib.revision);
});

final playlistsProvider = FutureProvider<List<Playlist>>((ref) {
  ref.watch(libraryRevisionProvider);
  return ref.watch(libraryProvider).playlists();
});

final genresProvider = FutureProvider<List<LibraryGroup>>((ref) {
  ref.watch(libraryRevisionProvider);
  return ref.watch(libraryProvider).genres();
});

final mixesProvider = FutureProvider<List<Mix>>((ref) {
  ref.watch(libraryRevisionProvider);
  return ref.watch(libraryProvider).mixes();
});

final recentlyPlayedProvider = FutureProvider<List<Track>>((ref) {
  ref.watch(libraryRevisionProvider);
  return ref.watch(libraryProvider).recentlyPlayed();
});

final historyProvider = FutureProvider<List<PlayRecord>>((ref) {
  ref.watch(libraryRevisionProvider);
  return ref.watch(libraryProvider).history();
});

final playlistTracksProvider = FutureProvider.family<List<PlaylistEntry>, int>((ref, id) {
  ref.watch(libraryRevisionProvider);
  return ref.watch(libraryProvider).playlistTracks(id);
});
