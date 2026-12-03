import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../data/library/library_repository.dart';
import '../../player/player_providers.dart';
import '../../widgets/playlist_picker.dart';
import '../../widgets/track_tile.dart';
import 'collection_widgets.dart';

/// Una lista de reproducción: reproducir, renombrar, borrar, quitar y reordenar canciones.
class PlaylistScreen extends ConsumerStatefulWidget {
  const PlaylistScreen({super.key, required this.id});
  final int id;

  @override
  ConsumerState<PlaylistScreen> createState() => _PlaylistScreenState();
}

class _PlaylistScreenState extends ConsumerState<PlaylistScreen> {
  /// Orden local mientras se arrastra (para que no "salte" antes de guardar).
  List<PlaylistEntry>? _local;

  @override
  Widget build(BuildContext context) {
    final lists = ref.watch(playlistsProvider).value;
    final playlist = lists?.where((p) => p.id == widget.id).firstOrNull;
    final entries = _local ?? ref.watch(playlistTracksProvider(widget.id)).value;
    final lib = ref.read(libraryProvider);

    if (lists != null && playlist == null) {
      return Scaffold(appBar: AppBar(), body: const Center(child: Text('Esta lista ya no existe')));
    }
    final tracks = [for (final e in entries ?? const <PlaylistEntry>[]) e.track];

    return Scaffold(
      appBar: AppBar(
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Opciones de la lista',
            icon: const Icon(LucideIcons.ellipsisVertical),
            onSelected: (v) async {
              if (v == 'rename') {
                final name = await promptName(context, title: 'Renombrar lista', initial: playlist?.name ?? '');
                if (name != null) await lib.renamePlaylist(widget.id, name);
              } else if (v == 'delete') {
                final ok = await confirm(context,
                    title: 'Borrar lista',
                    text: '¿Borrar "${playlist?.name}"? Las canciones no se borran de tu biblioteca ni de Descargas.');
                if (!ok) return;
                await lib.deletePlaylist(widget.id);
                if (context.mounted) context.pop();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'rename', child: ListTile(leading: Icon(LucideIcons.pencil), title: Text('Renombrar'))),
              PopupMenuItem(value: 'delete', child: ListTile(leading: Icon(LucideIcons.trash2), title: Text('Borrar lista'))),
            ],
          ),
        ],
      ),
      body: entries == null
          ? const Center(child: CircularProgressIndicator())
          : CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: CollectionHeader(
                    title: playlist?.name ?? '',
                    tracks: lib.enrichAll(tracks),
                    kind: 'Lista',
                    icon: LucideIcons.listMusic,
                  ),
                ),
                if (entries.isEmpty)
                  const SliverToBoxAdapter(
                    child: EmptyMessage(
                      icon: LucideIcons.listPlus,
                      title: 'Lista vacía',
                      text: 'Busca una canción, abre su menú ⋮ y elige "Añadir a una lista".',
                    ),
                  )
                else
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(20, 0, 20, 4),
                      child: Text('Mantén presionado ≡ para cambiar el orden. Desliza para quitar.',
                          style: TextStyle(color: AppColors.textFaint, fontSize: 12)),
                    ),
                  ),
                SliverReorderableList(
                  itemCount: entries.length,
                  onReorderItem: (from, to) {
                    final list = List.of(entries);
                    list.insert(to, list.removeAt(from));
                    setState(() => _local = list);
                    lib.reorderPlaylist(widget.id, [for (final e in list) e.itemId]).whenComplete(() {
                      if (mounted) setState(() => _local = null);
                    });
                  },
                  itemBuilder: (_, i) {
                    final e = entries[i];
                    void remove() {
                      lib.removeFromPlaylist(e.itemId);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Quitada: ${e.track.title}'),
                          action: SnackBarAction(
                            label: 'Deshacer',
                            onPressed: () async {
                              await lib.addToPlaylist(widget.id, e.track);
                              final now = await lib.playlistTracks(widget.id);
                              final ids = [for (final x in now) x.itemId];
                              final moved = ids.removeLast();
                              ids.insert(i.clamp(0, ids.length), moved);
                              await lib.reorderPlaylist(widget.id, ids);
                            },
                          ),
                        ),
                      );
                    }

                    return Dismissible(
                      key: ValueKey(e.itemId),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        color: AppColors.danger,
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 24),
                        child: const Icon(LucideIcons.trash2, color: Colors.white),
                      ),
                      onDismissed: (_) {
                        setState(() => _local = List.of(entries)..removeAt(i));
                        remove();
                        Future<void>.delayed(const Duration(milliseconds: 400), () {
                          if (mounted) setState(() => _local = null);
                        });
                      },
                      child: Material(
                        color: Colors.transparent,
                        child: TrackTile(
                          track: e.track,
                          onTap: () => playCollection(ref, lib.enrichAll(tracks), start: i),
                          onRemove: remove,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Más opciones',
                                icon: const Icon(LucideIcons.ellipsisVertical, size: 20, color: AppColors.textDim),
                                onPressed: () => showTrackMenu(context, ref, e.track, onRemove: remove),
                              ),
                              ReorderableDragStartListener(
                                index: i,
                                child: const Padding(
                                  padding: EdgeInsets.fromLTRB(4, 12, 12, 12),
                                  child: Icon(LucideIcons.gripVertical, size: 20, color: AppColors.textFaint),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ),
    );
  }
}
