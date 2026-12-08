import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../player/player_providers.dart';
import '../../widgets/playlist_picker.dart';
import 'collection_screens.dart';
import 'collection_widgets.dart';

/// Biblioteca: Tus me gusta, Descargas, En tu celular, Historial, listas, artistas, álbumes y géneros.
class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(libraryRevisionProvider);
    final lib = ref.read(libraryProvider);
    final pending = ref.watch(downloadManagerProvider.select((m) => m.pending));
    final playlists = ref.watch(playlistsProvider).value ?? const [];
    final genres = ref.watch(genresProvider).value ?? const [];
    final liked = lib.likedSongs;
    final downloaded = lib.downloadedSongs;

    Future<void> newPlaylist() async {
      final name = await promptName(context, title: 'Nueva lista', action: 'Crear');
      if (name == null) return;
      final id = await lib.createPlaylist(name);
      if (context.mounted) context.push('/biblioteca/lista/$id');
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tu biblioteca'),
        actions: [
          IconButton(
            tooltip: 'Buscar en tu música',
            icon: const Icon(LucideIcons.search),
            onPressed: () => context.push('/biblioteca/buscar'),
          ),
          IconButton(tooltip: 'Nueva lista', icon: const Icon(LucideIcons.plus), onPressed: newPlaylist),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: _BigTile(
                    title: 'Tus me gusta',
                    subtitle: countText(liked.length),
                    icon: Icons.favorite_rounded,
                    gradient: likedGradient,
                    onTap: () => context.push('/biblioteca/megusta'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _BigTile(
                    title: 'Descargas',
                    subtitle: pending > 0 ? 'Descargando $pending…' : countText(downloaded.length),
                    icon: pending > 0 ? LucideIcons.loaderCircle : LucideIcons.circleArrowDown,
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF1B6FB5), AppColors.accent],
                    ),
                    onTap: () => context.push('/biblioteca/descargas'),
                  ),
                ),
              ],
            ),
          ),
          _Row(
            icon: LucideIcons.smartphone,
            title: 'En tu celular',
            trailing: '${lib.offlineSongs.length}',
            onTap: () => context.push('/biblioteca/celular'),
          ),
          _Row(icon: LucideIcons.history, title: 'Historial', onTap: () => context.push('/biblioteca/historial')),
          _Row(
            icon: LucideIcons.mic,
            title: 'Artistas',
            trailing: '${lib.artists.length}',
            onTap: () => context.push('/biblioteca/artistas'),
          ),
          _Row(
            icon: LucideIcons.disc3,
            title: 'Álbumes',
            trailing: '${lib.albums.length}',
            onTap: () => context.push('/biblioteca/albumes'),
          ),
          _Row(
            icon: LucideIcons.tag,
            title: 'Géneros',
            trailing: '${genres.length}',
            onTap: () => context.push('/biblioteca/generos'),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 8, 4),
            child: Row(
              children: [
                const Expanded(
                  child: Text('Tus listas', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                ),
                TextButton.icon(onPressed: newPlaylist, icon: const Icon(LucideIcons.plus, size: 18), label: const Text('Nueva')),
              ],
            ),
          ),
          if (playlists.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Text('Crea una lista con "Nueva" o desde el menú ⋮ de cualquier canción.',
                  style: TextStyle(color: AppColors.textDim)),
            ),
          for (final p in playlists)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
              leading: CoverGrid(ids: p.coverIds, icon: LucideIcons.listMusic),
              title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text('Lista · ${countText(p.count)}'),
              onTap: () => context.push('/biblioteca/lista/${p.id}'),
            ),
        ],
      ),
    );
  }
}

class _BigTile extends StatelessWidget {
  const _BigTile({required this.title, required this.subtitle, required this.icon, required this.gradient, required this.onTap});
  final String title;
  final String subtitle;
  final IconData icon;
  final Gradient gradient;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(gradient: gradient),
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: 104,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, color: Colors.white, size: 26),
                    const Spacer(),
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Colors.white)),
                    Text(subtitle, style: const TextStyle(fontSize: 13, color: Colors.white70)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.title, required this.onTap, this.trailing});
  final IconData icon;
  final String title;
  final String? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20),
        leading: Icon(icon, color: AppColors.textDim),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (trailing != null) Text(trailing!, style: const TextStyle(color: AppColors.textFaint)),
            const SizedBox(width: 6),
            const Icon(LucideIcons.chevronRight, color: AppColors.textFaint, size: 20),
          ],
        ),
        onTap: onTap,
      );
}
