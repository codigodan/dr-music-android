import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/app_settings.dart';
import '../../core/format.dart';
import '../../data/models/track.dart';
import '../../l10n/l10n.dart';
import '../../player/player_providers.dart';
import '../../widgets/artwork.dart';
import '../../widgets/app_sheet.dart';

/// Panel "A continuación": toca para saltar, desliza para quitar.
Future<void> showQueueSheet(BuildContext context) {
  return showAppSheet<void>(
      scroll: false,
    context: context,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: .7,
      maxChildSize: .95,
      builder: (_, scroll) => _QueueList(scroll: scroll),
    ),
  );
}

class _QueueList extends ConsumerWidget {
  const _QueueList({required this.scroll});
  final ScrollController scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queue = ref.watch(queueProvider).value ?? const [];
    final index = ref.watch(playbackStateProvider.select((s) => s.value?.queueIndex)) ?? -1;
    final h = ref.read(audioHandlerProvider);
    final upcoming = queue.length - index - 1;
    final autoFrom = h.autoFrom;
    final autoplay = ref.watch(appSettingsProvider.select((s) => s.autoplay));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.l10n.queueTitle, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    if (h.radioName != null)
                      Text(context.l10n.queueRadioFills(h.radioName!),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: AppColors.accent, fontSize: 13)),
                  ],
                ),
              ),
              Text(upcoming > 0 ? context.l10n.commonSongCount(upcoming) : '',
                  style: const TextStyle(color: AppColors.textDim)),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            controller: scroll,
            itemCount: queue.length + 1,
            itemBuilder: (_, i) {
              if (i == queue.length) {
                // Al final: qué pasa cuando se acabe la cola.
                if (h.radioName != null) return const SizedBox(height: 16);
                return Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  child: Text(
                    autoplay
                        ? context.l10n.queueAutoplayOn
                        : context.l10n.queueAutoplayOff,
                    style: const TextStyle(color: AppColors.textFaint, fontSize: 13),
                  ),
                );
              }
              final t = Track.fromMediaItem(queue[i]);
              final isCurrent = i == index;
              final tile = ListTile(
                key: ValueKey('q$i${t.id}'),
                leading: Artwork(track: t, size: 44),
                title: Text(t.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isCurrent ? AppColors.accent : (i < index ? AppColors.textFaint : AppColors.text),
                      fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                    )),
                subtitle: Text([artistLabel(t.artist), formatDuration(t.duration)].join(' · '),
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: isCurrent ? const Icon(LucideIcons.audioLines, color: AppColors.accent, size: 20) : null,
                onTap: isCurrent ? null : () => h.skipToQueueItem(i),
              );
              if (isCurrent) return _withAutoLabel(context, i == autoFrom, tile);
              return _withAutoLabel(context, i == autoFrom, Dismissible(
                key: ValueKey('d$i${t.id}'),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 24),
                  color: AppColors.danger.withValues(alpha: .18),
                  child: const Icon(LucideIcons.trash2, color: AppColors.danger),
                ),
                onDismissed: (_) => h.removeQueueItemAt(i),
                child: tile,
              ));
            },
          ),
        ),
      ],
    );
  }

  /// Encabezado "Reproducción automática" antes de la primera canción que se añadió sola.
  Widget _withAutoLabel(BuildContext context, bool show, Widget tile) => !show
      ? tile
      : Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Row(
                children: [
                  const Icon(LucideIcons.infinity, size: 16, color: AppColors.accent),
                  const SizedBox(width: 8),
                  Text(context.l10n.queueAutoplayHeader,
                      style: const TextStyle(color: AppColors.accent, fontWeight: FontWeight.w700, fontSize: 13)),
                ],
              ),
            ),
            tile,
          ],
        );
}
