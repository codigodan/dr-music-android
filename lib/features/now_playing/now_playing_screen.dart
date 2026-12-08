import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/app_settings.dart';
import '../../core/backgrounds.dart';
import '../../core/format.dart';
import '../../data/models/track.dart';
import '../../player/player_providers.dart';
import '../../data/downloads/download_manager.dart';
import '../../widgets/artwork.dart';
import '../../widgets/playlist_picker.dart';
import '../../widgets/track_tile.dart';
import '../../widgets/preparing_label.dart';
import 'queue_sheet.dart';
import 'sleep_timer.dart';

/// Pantalla completa "Reproduciendo".
class NowPlayingScreen extends ConsumerWidget {
  const NowPlayingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = ref.watch(mediaItemProvider).value;
    ref.watch(libraryRevisionProvider);
    final track = item == null ? null : ref.read(libraryProvider).enrich(Track.fromMediaItem(item));
    final preparing = ref.watch(preparingProvider).value;
    final radio = track?.isRadio ?? false;

    return Scaffold(
      body: Stack(
        children: [
          // Halo radial: colores de la carátula o el fondo elegido en Ajustes.
          Positioned.fill(child: NowPlayingBackdrop(trackId: track?.id)),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                children: [
                  _TopBar(
                    radio: radio,
                    radioName: ref.read(audioHandlerProvider).radioName,
                    onQueue: () => showQueueSheet(context),
                  ),
                  // La carátula ocupa lo que quede, sin desbordar en pantallas bajas.
                  Expanded(
                    child: LayoutBuilder(
                      builder: (_, c) {
                        final size = c.maxWidth < c.maxHeight - 32 ? c.maxWidth : c.maxHeight - 32;
                        return Center(
                          child: Hero(
                            tag: 'artwork',
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(AppRadius.lg),
                                boxShadow: const [
                                  BoxShadow(color: Color(0x8C000000), blurRadius: 40, offset: Offset(0, 18)),
                                ],
                              ),
                              child: Artwork(track: track, size: size, radius: AppRadius.lg, large: true),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  _Titles(track: track),
                  const SizedBox(height: 18),
                  preparing != null
                      ? SizedBox(
                          height: 60,
                          child: Center(child: PreparingLabel(since: preparing.since, fontSize: 14, center: true)),
                        )
                      : radio
                      ? const _LiveBadge()
                      : _SeekBar(duration: item?.duration),
                  const SizedBox(height: 8),
                  _Controls(radio: radio),
                  const SizedBox(height: 8),
                  if (track != null && !radio) _Actions(track: track),
                  if (radio) const _StationInfo(),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.radio, required this.onQueue, this.radioName});
  final bool radio;

  /// "Radio de Pink Floyd" (si se inició una radio de canciones).
  final String? radioName;
  final VoidCallback onQueue;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          tooltip: 'Cerrar',
          icon: const Icon(LucideIcons.chevronDown, size: 28),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        Expanded(
          child: Text(
            radio ? 'RADIO EN VIVO' : (radioName?.toUpperCase() ?? 'REPRODUCIENDO'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              letterSpacing: 1.6,
              fontWeight: FontWeight.w700,
              color: AppColors.textDim,
            ),
          ),
        ),
        // Temporizador para dormir (con cuenta regresiva si está activo).
        const SleepTimerButton(),
        if (!radio)
            IconButton(
                tooltip: 'A continuación',
                icon: const Icon(LucideIcons.listMusic, size: 24),
                onPressed: onQueue,
              ),
      ],
    );
  }
}

class _Titles extends ConsumerWidget {
  const _Titles({required this.track});
  final Track? track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = track;
    ref.watch(radioRevisionProvider);
    final station = t != null && t.isRadio ? ref.read(audioHandlerProvider).currentStation : null;
    if (station != null) {
      final fav = ref.read(radioRepositoryProvider).isFavorite(station.uuid);
      return Row(
        children: [
          Expanded(child: _texts()),
          IconButton(
            tooltip: fav ? 'Quitar de emisoras favoritas' : 'Emisora favorita',
            iconSize: 28,
            icon: Icon(
              fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: fav ? AppColors.like : AppColors.textDim,
            ),
            onPressed: () => ref.read(radioRepositoryProvider).toggleFavorite(station),
          ),
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: _texts()),
        if (t != null)
          IconButton(
            tooltip: t.liked ? 'Quitar de Tus me gusta' : 'Me gusta',
            iconSize: 28,
            icon: AnimatedSwitcher(
              duration: AppMotion.normal,
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: Icon(
                t.liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                key: ValueKey(t.liked),
                color: t.liked ? AppColors.like : AppColors.textDim,
              ),
            ),
            onPressed: () => ref.read(audioHandlerProvider).toggleLike(t),
          ),
      ],
    );
  }

  Widget _texts() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          track?.title ?? '',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, height: 1.2, letterSpacing: -.2),
        ),
        const SizedBox(height: 6),
        Text(
          track?.artist ?? '',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 16, color: AppColors.textDim),
        ),
      ],
    );
  }
}

class _SeekBar extends ConsumerStatefulWidget {
  const _SeekBar({required this.duration});
  final Duration? duration;

  @override
  ConsumerState<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends ConsumerState<_SeekBar> {
  double? _dragging;

  @override
  Widget build(BuildContext context) {
    final pos = ref.watch(positionProvider).value ?? Duration.zero;
    final total = widget.duration ?? Duration.zero;
    final max = total.inMilliseconds.toDouble().clamp(1.0, double.infinity);
    final value = (_dragging ?? pos.inMilliseconds.toDouble()).clamp(0.0, max);
    return SizedBox(
      height: 60,
      child: Column(
        children: [
          SliderTheme(
            data: SliderTheme.of(context).copyWith(padding: EdgeInsets.zero),
            child: Slider(
              value: value,
              max: max,
              onChanged: total == Duration.zero ? null : (v) => setState(() => _dragging = v),
              onChangeEnd: (v) {
                ref.read(audioHandlerProvider).seek(Duration(milliseconds: v.round()));
                setState(() => _dragging = null);
              },
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                formatDuration(Duration(milliseconds: value.round())),
                style: const TextStyle(color: AppColors.textDim, fontSize: 12),
              ),
              Text(formatDuration(widget.duration), style: const TextStyle(color: AppColors.textDim, fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Controls extends ConsumerWidget {
  const _Controls({required this.radio});
  final bool radio;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final h = ref.read(audioHandlerProvider);
    final state = ref.watch(playbackStateProvider).value;
    final preparing = ref.watch(preparingProvider).value != null;
    final playing = state?.playing ?? false;
    final shuffle = state?.shuffleMode == AudioServiceShuffleMode.all;
    final repeat = state?.repeatMode ?? AudioServiceRepeatMode.none;
    final busy =
        preparing ||
        state?.processingState == AudioProcessingState.loading ||
        state?.processingState == AudioProcessingState.buffering;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        if (radio)
          const SizedBox(width: 48)
        else
          IconButton(
            tooltip: shuffle ? 'Aleatorio: sí' : 'Aleatorio: no',
            icon: Icon(LucideIcons.shuffle, size: 22, color: shuffle ? AppColors.accent : AppColors.textDim),
            onPressed: () => h.setShuffleMode(shuffle ? AudioServiceShuffleMode.none : AudioServiceShuffleMode.all),
          ),
        IconButton(
          tooltip: radio ? 'Emisora anterior' : 'Anterior',
          iconSize: 34,
          icon: const Icon(LucideIcons.skipBack, fill: 1),
          onPressed: h.skipToPrevious,
        ),
        SizedBox(
          width: 76,
          height: 76,
          child: Material(
            color: AppColors.text,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: playing ? h.pause : h.play,
              child: Center(
                child: busy && playing
                    ? const SizedBox(
                        width: 30,
                        height: 30,
                        child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.bg),
                      )
                    : Icon(playing ? LucideIcons.pause : LucideIcons.play, size: 34, color: AppColors.bg, fill: 1),
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: radio ? 'Emisora siguiente' : 'Siguiente',
          iconSize: 34,
          icon: const Icon(LucideIcons.skipForward, fill: 1),
          onPressed: h.skipToNext,
        ),
        if (radio)
          const SizedBox(width: 48)
        else
          IconButton(
            tooltip: switch (repeat) {
              AudioServiceRepeatMode.one => 'Repetir: una',
              AudioServiceRepeatMode.all => 'Repetir: todas',
              _ => 'Repetir: no',
            },
            icon: Icon(
              repeat == AudioServiceRepeatMode.one ? LucideIcons.repeat1 : LucideIcons.repeat,
              size: 22,
              color: repeat == AudioServiceRepeatMode.none ? AppColors.textDim : AppColors.accent,
            ),
            onPressed: () => h.setRepeatMode(switch (repeat) {
              AudioServiceRepeatMode.none => AudioServiceRepeatMode.all,
              AudioServiceRepeatMode.all => AudioServiceRepeatMode.one,
              _ => AudioServiceRepeatMode.none,
            }),
          ),
      ],
    );
  }
}

/// Descargar, añadir a lista y más opciones de la canción actual.
class _Actions extends ConsumerWidget {
  const _Actions({required this.track});
  final Track track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final task = ref.watch(
      downloadManagerProvider.select((m) {
        final x = m.task(track.id);
        return x == null ? null : (x.status, x.progress.round());
      }),
    );
    final (IconData icon, String label, Color color) = track.isDownloaded
        ? (LucideIcons.circleCheck, 'Descargada', AppColors.accent)
        : switch (task?.$1) {
            null => (LucideIcons.download, 'Descargar', AppColors.textDim),
            DownloadStatus.queued => (LucideIcons.clock, 'En cola', AppColors.textDim),
            DownloadStatus.downloading => (
              LucideIcons.download,
              task!.$2 > 0 ? '${task.$2} %' : 'Preparando',
              AppColors.accent,
            ),
            DownloadStatus.processing => (LucideIcons.download, 'Guardando', AppColors.accent),
            DownloadStatus.failed => (LucideIcons.rotateCw, 'Reintentar', AppColors.danger),
          };
    Widget action(IconData icon, String label, Color color, VoidCallback onTap) => Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            children: [
              Icon(icon, size: 22, color: color),
              const SizedBox(height: 4),
              Text(label, style: TextStyle(fontSize: 12, color: color)),
            ],
          ),
        ),
      ),
    );
    return Row(
      children: [
        action(icon, label, color, () {
          if (track.isDownloaded || (task != null && task.$1 != DownloadStatus.failed)) {
            context.go('/biblioteca/descargas');
            Navigator.of(context).maybePop();
          } else {
            ref.read(downloadManagerProvider).enqueue([track]);
          }
        }),
        action(
          LucideIcons.listPlus,
          'Añadir a lista',
          AppColors.textDim,
          () => showPlaylistPicker(context, ref, [track]),
        ),
        action(LucideIcons.micVocal, 'Letra', AppColors.textDim, () => context.push('/letra')),
        action(LucideIcons.ellipsis, 'Más', AppColors.textDim, () => showTrackMenu(context, ref, track)),
      ],
    );
  }
}

/// En lugar de la barra de tiempo: la radio es en vivo.
class _LiveBadge extends StatelessWidget {
  const _LiveBadge();

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 60,
    child: Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.danger.withValues(alpha: .16),
          borderRadius: BorderRadius.circular(99),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.circle, size: 9, color: AppColors.danger),
            SizedBox(width: 7),
            Text(
              'EN VIVO',
              style: TextStyle(fontSize: 12, letterSpacing: 1.4, fontWeight: FontWeight.w800, color: AppColors.danger),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Datos de la emisora que suena.
class _StationInfo extends ConsumerWidget {
  const _StationInfo();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(mediaItemProvider);
    final s = ref.read(audioHandlerProvider).currentStation;
    if (s == null) return const SizedBox(height: 56);
    return SizedBox(
      height: 56,
      child: Center(
        child: Text(
          [s.name, if (s.details(withPlace: true).isNotEmpty) s.details(withPlace: true)].join('\n'),
          maxLines: 3,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: AppColors.textFaint, fontSize: 12, height: 1.4),
        ),
      ),
    );
  }
}

/// Fondo de "Reproduciendo": cambia suave de una canción a otra.
class NowPlayingBackdrop extends ConsumerWidget {
  const NowPlayingBackdrop({super.key, required this.trackId});
  final String? trackId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final choice = NowPlayingBackground.byId(ref.watch(appSettingsProvider.select((s) => s.background)));
    final id = trackId;
    final colors = choice.colors ??
        (id == null
            ? NowPlayingBackground.fallback
            : ref.watch(coverColorsProvider(id)).value ?? NowPlayingBackground.fallback);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -.55),
          radius: 1.1,
          colors: colors,
          stops: const [0, .45, 1],
        ),
      ),
    );
  }
}
