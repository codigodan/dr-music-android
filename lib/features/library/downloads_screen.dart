import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../data/downloads/download_manager.dart';
import '../../player/player_providers.dart';
import '../../widgets/artwork.dart';
import '../../widgets/playlist_picker.dart';
import '../../widgets/track_tile.dart';
import 'collection_widgets.dart';

/// Descargas: la cola con su progreso y las canciones ya descargadas.
class DownloadsScreen extends ConsumerWidget {
  const DownloadsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(libraryRevisionProvider);
    final manager = ref.watch(downloadManagerProvider);
    final done = ref.read(libraryProvider).downloadedSongs;
    final tasks = manager.tasks;
    final failed = tasks.where((t) => t.status == DownloadStatus.failed).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Descargas'),
        actions: [
          if (tasks.isNotEmpty)
            PopupMenuButton<String>(
              icon: const Icon(LucideIcons.ellipsisVertical),
              onSelected: (v) async {
                if (v == 'cancel' &&
                    await confirm(context,
                        title: 'Cancelar descargas', text: '¿Cancelar todas las descargas pendientes?', action: 'Cancelar todas')) {
                  await manager.cancelAll();
                }
                if (v == 'clear') manager.clearFailed();
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'cancel', child: Text('Cancelar todas')),
                if (failed > 0) const PopupMenuItem(value: 'clear', child: Text('Quitar las fallidas')),
              ],
            ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          if (tasks.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                child: Text(
                  manager.pending > 0 ? 'Descargando · ${countText(manager.pending)} en cola' : 'Con errores',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
            ),
            SliverList.builder(
              itemCount: tasks.length,
              itemBuilder: (_, i) => _TaskTile(task: tasks[i], manager: manager),
            ),
            const SliverToBoxAdapter(child: Divider(height: 24)),
          ],
          SliverToBoxAdapter(
            child: CollectionHeader(
              title: 'Descargadas',
              tracks: done,
              kind: 'Suenan sin internet',
              icon: LucideIcons.circleArrowDown,
              extraInfo: 'Música/DR Music Free',
            ),
          ),
          if (done.isEmpty)
            const SliverToBoxAdapter(
              child: EmptyMessage(
                icon: LucideIcons.download,
                title: 'Aún no hay descargas',
                text: 'Abre el menú ⋮ de una canción y toca "Descargar". Se guardan en M4A con carátula '
                    'en la carpeta Música/DR Music Free.',
              ),
            ),
          SliverList.builder(
            itemCount: done.length,
            itemBuilder: (_, i) => TrackTile(
              track: done[i],
              onTap: () => playCollection(ref, done, start: i),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}

class _TaskTile extends StatelessWidget {
  const _TaskTile({required this.task, required this.manager});
  final DownloadTask task;
  final DownloadManager manager;

  @override
  Widget build(BuildContext context) {
    final t = task.track;
    final failed = task.status == DownloadStatus.failed;
    final text = switch (task.status) {
      DownloadStatus.queued => 'En cola',
      DownloadStatus.downloading =>
        task.progress > 0 ? 'Descargando ${task.progress.round()} %' : 'Preparando (yt-dlp)…',
      DownloadStatus.processing => 'Guardando con carátula…',
      DownloadStatus.failed => task.error ?? 'Error',
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 4, 6),
      child: Row(
        children: [
          Artwork(track: t, size: 48),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: failed ? AppColors.danger : AppColors.textDim)),
                if (!failed) ...[
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: switch (task.status) {
                      DownloadStatus.queued => 0,
                      DownloadStatus.downloading => task.progress > 0 ? task.progress / 100 : null,
                      _ => null,
                    },
                    minHeight: 3,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ],
              ],
            ),
          ),
          if (failed)
            IconButton(tooltip: 'Reintentar', icon: const Icon(LucideIcons.rotateCw), onPressed: () => manager.retry(t.id)),
          IconButton(
            tooltip: failed ? 'Quitar' : 'Cancelar',
            icon: const Icon(LucideIcons.x),
            onPressed: () => manager.cancel(t.id),
          ),
        ],
      ),
    );
  }
}
