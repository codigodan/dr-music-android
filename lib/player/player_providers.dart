import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
