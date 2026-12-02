import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../data/models/track.dart';
import '../../player/player_providers.dart';
import '../../widgets/artwork.dart';
import '../../widgets/preparing_label.dart';
import 'queue_sheet.dart';

/// Pantalla completa "Reproduciendo".
class NowPlayingScreen extends ConsumerWidget {
  const NowPlayingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = ref.watch(mediaItemProvider).value;
    final track = item == null ? null : Track.fromMediaItem(item);
    final preparing = ref.watch(preparingProvider).value;

    return Scaffold(
      body: Stack(
        children: [
          // Halo con el acento, como los fondos radiales del escritorio.
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -.55),
                  radius: 1.1,
                  colors: [Color(0x4722A6F2), Color(0x147C3AED), AppColors.bg],
                  stops: [0, .45, 1],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                children: [
                  _TopBar(onQueue: () => showQueueSheet(context)),
                  const Spacer(),
                  LayoutBuilder(
                    builder: (_, c) => Hero(
                      tag: 'artwork',
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(AppRadius.lg),
                          boxShadow: const [
                            BoxShadow(color: Color(0x8C000000), blurRadius: 40, offset: Offset(0, 18)),
                          ],
                        ),
                        child: Artwork(track: track, size: c.maxWidth, radius: AppRadius.lg, large: true),
                      ),
                    ),
                  ),
                  const Spacer(),
                  _Titles(track: track),
                  const SizedBox(height: 18),
                  preparing != null
                      ? SizedBox(
                          height: 60,
                          child: Center(child: PreparingLabel(since: preparing.since, fontSize: 14, center: true)),
                        )
                      : _SeekBar(duration: item?.duration),
                  const SizedBox(height: 8),
                  const _Controls(),
                  const SizedBox(height: 28),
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
  const _TopBar({required this.onQueue});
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
        const Expanded(
          child: Text(
            'REPRODUCIENDO',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, letterSpacing: 1.6, fontWeight: FontWeight.w700, color: AppColors.textDim),
          ),
        ),
        IconButton(tooltip: 'A continuación', icon: const Icon(LucideIcons.listMusic, size: 24), onPressed: onQueue),
      ],
    );
  }
}

class _Titles extends StatelessWidget {
  const _Titles({required this.track});
  final Track? track;

  @override
  Widget build(BuildContext context) {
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
              Text(formatDuration(Duration(milliseconds: value.round())),
                  style: const TextStyle(color: AppColors.textDim, fontSize: 12)),
              Text(formatDuration(widget.duration), style: const TextStyle(color: AppColors.textDim, fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Controls extends ConsumerWidget {
  const _Controls();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final h = ref.read(audioHandlerProvider);
    final state = ref.watch(playbackStateProvider).value;
    final preparing = ref.watch(preparingProvider).value != null;
    final playing = state?.playing ?? false;
    final shuffle = state?.shuffleMode == AudioServiceShuffleMode.all;
    final repeat = state?.repeatMode ?? AudioServiceRepeatMode.none;
    final busy = preparing ||
        state?.processingState == AudioProcessingState.loading ||
        state?.processingState == AudioProcessingState.buffering;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          tooltip: shuffle ? 'Aleatorio: sí' : 'Aleatorio: no',
          icon: Icon(LucideIcons.shuffle, size: 22, color: shuffle ? AppColors.accent : AppColors.textDim),
          onPressed: () =>
              h.setShuffleMode(shuffle ? AudioServiceShuffleMode.none : AudioServiceShuffleMode.all),
        ),
        IconButton(
          tooltip: 'Anterior',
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
                    : Icon(playing ? LucideIcons.pause : LucideIcons.play,
                        size: 34, color: AppColors.bg, fill: 1),
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Siguiente',
          iconSize: 34,
          icon: const Icon(LucideIcons.skipForward, fill: 1),
          onPressed: h.skipToNext,
        ),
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
