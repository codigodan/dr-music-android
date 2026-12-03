import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../data/library/library_repository.dart';
import '../../data/models/track.dart';
import '../../player/player_providers.dart';
import '../../widgets/track_tile.dart';
import 'collection_widgets.dart';

/// Pantalla de una colección de canciones (me gusta, artista, álbum, género, mix).
class CollectionScreen extends ConsumerWidget {
  const CollectionScreen({
    super.key,
    required this.title,
    required this.tracks,
    this.kind,
    this.icon = LucideIcons.music,
    this.coverColor,
    this.empty,
    this.onRemove,
    this.removeLabel,
  });

  final String title;
  final List<Track> tracks;
  final String? kind;
  final IconData icon;
  final Gradient? coverColor;
  final EmptyMessage? empty;
  final void Function(Track)? onRemove;
  final String? removeLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: CollectionHeader(title: title, tracks: tracks, kind: kind, icon: icon, coverColor: coverColor),
          ),
          if (tracks.isEmpty && empty != null) SliverToBoxAdapter(child: empty),
          SliverList.builder(
            itemCount: tracks.length,
            itemBuilder: (_, i) => TrackTile(
              track: tracks[i],
              onTap: () => playCollection(ref, tracks, start: i),
              onRemove: onRemove == null ? null : () => onRemove!(tracks[i]),
              removeLabel: removeLabel,
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}

const likedGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF5B4CF0), AppColors.like],
);

class LikedScreen extends ConsumerWidget {
  const LikedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(libraryRevisionProvider);
    final lib = ref.read(libraryProvider);
    return CollectionScreen(
      title: 'Tus me gusta',
      kind: 'Lista automática',
      icon: Icons.favorite_rounded,
      coverColor: likedGradient,
      tracks: lib.likedSongs,
      onRemove: lib.toggleLike,
      removeLabel: 'Quitar de Tus me gusta',
      empty: const EmptyMessage(
        icon: LucideIcons.heart,
        title: 'Aún no tienes favoritas',
        text: 'Toca el corazón en una canción, en "Reproduciendo" o en la notificación.',
      ),
    );
  }
}

class ArtistScreen extends ConsumerWidget {
  const ArtistScreen({super.key, required this.name});
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(libraryRevisionProvider);
    return CollectionScreen(
      title: name,
      kind: 'Artista',
      icon: LucideIcons.mic,
      tracks: ref.read(libraryProvider).songsByArtist(name),
    );
  }
}

class AlbumScreen extends ConsumerWidget {
  const AlbumScreen({super.key, required this.name});
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(libraryRevisionProvider);
    return CollectionScreen(
      title: name,
      kind: 'Álbum',
      icon: LucideIcons.disc3,
      tracks: ref.read(libraryProvider).songsByAlbum(name),
    );
  }
}

class GenreScreen extends ConsumerWidget {
  const GenreScreen({super.key, required this.name});
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(libraryRevisionProvider);
    final lib = ref.read(libraryProvider);
    return CollectionScreen(
      title: name,
      kind: 'Género',
      icon: LucideIcons.tag,
      tracks: lib.songsByGenre(name),
      onRemove: (t) => lib.setGenre(t, null),
      removeLabel: 'Quitar de este género',
      empty: const EmptyMessage(
        icon: LucideIcons.tag,
        title: 'Sin canciones en este género',
        text: 'Abre el menú ⋮ de una canción y elige "Género".',
      ),
    );
  }
}

class MixScreen extends ConsumerWidget {
  const MixScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mixes = ref.watch(mixesProvider).value;
    final mix = mixes?.where((m) => m.id == id).firstOrNull;
    if (mix == null) return Scaffold(appBar: AppBar());
    return CollectionScreen(
      title: mix.title,
      kind: 'Mix · ${mix.subtitle}',
      icon: LucideIcons.sparkles,
      tracks: ref.read(libraryProvider).enrichAll(mix.tracks),
    );
  }
}

/// Lista de artistas, álbumes o géneros.
class GroupsScreen extends ConsumerWidget {
  const GroupsScreen({super.key, required this.kind});

  /// 'artistas', 'albumes' o 'generos'.
  final String kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(libraryRevisionProvider);
    final lib = ref.read(libraryProvider);
    final (title, icon, emptyText) = switch (kind) {
      'artistas' => ('Artistas', LucideIcons.mic, 'Aparecen al dar "Me gusta" o descargar canciones.'),
      'albumes' => (
          'Álbumes',
          LucideIcons.disc3,
          'Se llenan con canciones oficiales de YouTube Music que tengas en Me gusta o descargadas.'
        ),
      _ => ('Géneros', LucideIcons.tag, ''),
    };
    final AsyncValue<List<LibraryGroup>> groups = switch (kind) {
      'artistas' => AsyncData(lib.artists),
      'albumes' => AsyncData(lib.albums),
      _ => ref.watch(genresProvider),
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          if (kind == 'generos')
            IconButton(
              tooltip: 'Nuevo género',
              icon: const Icon(LucideIcons.plus),
              onPressed: () async {
                final controller = TextEditingController();
                final name = await showDialog<String>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Nuevo género'),
                    content: TextField(controller: controller, autofocus: true),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
                      FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('Crear')),
                    ],
                  ),
                );
                if (name != null && name.isNotEmpty) await lib.createGenre(name);
              },
            ),
        ],
      ),
      body: switch (groups) {
        AsyncData(:final value) when value.isEmpty =>
          EmptyMessage(icon: icon, title: 'Nada por aquí todavía', text: emptyText),
        AsyncData(:final value) => ListView.builder(
            padding: const EdgeInsets.only(bottom: 24),
            itemCount: value.length,
            itemBuilder: (_, i) {
              final g = value[i];
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                leading: CoverGrid(
                  ids: g.coverIds,
                  icon: icon,
                  radius: kind == 'artistas' ? 26 : null,
                ),
                title: Text(g.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(countText(g.count)),
                onTap: () => context.push('/biblioteca/$kind/${Uri.encodeComponent(g.name)}'),
              );
            },
          ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}
