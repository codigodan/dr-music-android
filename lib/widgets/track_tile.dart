import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../core/format.dart';
import '../data/models/track.dart';
import '../player/player_providers.dart';
import 'artwork.dart';

/// Fila de canción: carátula, título, artista · duración y menú.
class TrackTile extends ConsumerWidget {
  const TrackTile({super.key, required this.track, required this.onTap});

  final Track track;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isCurrent = ref.watch(mediaItemProvider.select((m) => m.value?.id == track.id));
    return InkWell(
      onTap: onTap,
      onLongPress: () => showTrackMenu(context, ref, track),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
        child: Row(
          children: [
            Artwork(track: track, size: 52),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    track.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                      color: isCurrent ? AppColors.accent : AppColors.text,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    [track.artist, if (track.duration != null) formatDuration(track.duration)].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, color: AppColors.textDim),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Más opciones',
              icon: const Icon(LucideIcons.ellipsisVertical, size: 20, color: AppColors.textDim),
              onPressed: () => showTrackMenu(context, ref, track),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showTrackMenu(BuildContext context, WidgetRef ref, Track track) {
  final handler = ref.read(audioHandlerProvider);
  final messenger = ScaffoldMessenger.of(context);
  return showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: Artwork(track: track, size: 44),
            title: Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(track.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(LucideIcons.listPlus),
            title: const Text('Reproducir después'),
            onTap: () {
              Navigator.pop(ctx);
              handler.playNext(track);
              messenger.showSnackBar(const SnackBar(content: Text('Sonará después de la actual')));
            },
          ),
          ListTile(
            leading: const Icon(LucideIcons.listEnd),
            title: const Text('Añadir a la cola'),
            onTap: () {
              Navigator.pop(ctx);
              handler.addToQueue(track);
              messenger.showSnackBar(const SnackBar(content: Text('Añadida al final de la cola')));
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}
