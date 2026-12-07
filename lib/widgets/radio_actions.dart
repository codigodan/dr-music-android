import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models/track.dart';
import '../data/youtube/browse_models.dart';
import '../player/player_providers.dart';

/// "Iniciar radio" de una canción: suena ella y la cola se llena con parecidas.
void startTrackRadio(BuildContext context, WidgetRef ref, Track t) {
  final messenger = ScaffoldMessenger.of(context);
  ref.read(audioHandlerProvider).startRadio(t, name: 'Radio de ${t.title}');
  messenger.showSnackBar(
      SnackBar(content: Text('Radio de "${t.title}": se irá llenando con canciones parecidas')));
}

/// "Iniciar radio" de un artista: empieza con su canción más conocida y sigue con parecidas.
Future<void> startArtistRadio(BuildContext context, WidgetRef ref, String name) async {
  final messenger = ScaffoldMessenger.of(context);
  messenger.showSnackBar(SnackBar(content: Text('Preparando la radio de $name…')));
  try {
    final seed = await ref.read(recommenderProvider).artistSeed(name);
    if (seed == null) {
      messenger.showSnackBar(SnackBar(content: Text('No se encontraron canciones de $name.')));
      return;
    }
    await ref.read(audioHandlerProvider).startRadio(seed, name: 'Radio de $name');
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('No se pudo iniciar la radio: $e')));
  }
}

/// Menú ⋮ de un artista.
Future<void> showArtistMenu(BuildContext context, WidgetRef ref, String name, {YtArtist? channel}) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(LucideIcons.mic),
            title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: channel == null ? null : Text(channel.followersText),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(LucideIcons.radio),
            title: const Text('Iniciar radio'),
            subtitle: const Text('Sus canciones y otras parecidas, sin fin'),
            onTap: () {
              Navigator.pop(ctx);
              startArtistRadio(context, ref, name);
            },
          ),
          if (channel != null)
            ListTile(
              leading: const Icon(LucideIcons.user),
              title: const Text('Ver artista'),
              onTap: () {
                Navigator.pop(ctx);
                openYtArtist(context, channel);
              },
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

/// Pantalla de un artista de YouTube.
void openYtArtist(BuildContext context, YtArtist a) => context.push(Uri(
      path: '/buscar/artista/${a.id}',
      queryParameters: {'nombre': a.name, 'foto': ?a.thumbnail, 'seg': ?a.followers?.toString()},
    ).toString());

/// Pantalla de una lista o álbum de YouTube.
void openYtPlaylist(BuildContext context, YtPlaylist p) => context.push(Uri(
      path: '/buscar/lista/${p.id}',
      queryParameters: {'titulo': p.title, 'autor': ?p.owner, 'foto': ?p.thumbnail, if (p.isAlbum) 'album': '1'},
    ).toString());
