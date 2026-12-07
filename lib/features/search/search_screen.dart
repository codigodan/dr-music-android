import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/app_settings.dart';
import '../../data/models/track.dart';
import '../../data/youtube/browse_models.dart';
import '../../player/player_providers.dart';
import '../../widgets/artwork.dart';
import '../../widgets/radio_actions.dart';
import '../../widgets/track_tile.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key, this.query});

  /// Búsqueda pedida desde otra pantalla (/buscar?q=...).
  final String? query;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

/// Álbumes de la búsqueda: los oficiales del artista que más coincide.
typedef _Albums = ({YtArtist? artist, List<YtPlaylist> albums});

class _SearchScreenState extends ConsumerState<SearchScreen> with SingleTickerProviderStateMixin {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  late final TabController _tabs = TabController(length: 4, vsync: this)..addListener(_onTab);
  String? _query;
  int _token = 0;

  // Canciones, por páginas (scroll infinito).
  final _songs = <Track>[];
  final _long = <Track>[]; // álbumes completos y conciertos: van a la pestaña Álbumes
  final _seen = <String>{};
  int _page = 0;
  bool _loadingSongs = false;
  bool _songsDone = false;
  String? _songsError;

  // Las otras pestañas se buscan al abrirlas.
  Future<List<YtArtist>>? _artists;
  Future<List<YtPlaylist>>? _playlists;
  Future<_Albums>? _albums;

  static const _maxPages = 10; // 200 resultados

  @override
  void initState() {
    super.initState();
    _runFromRoute();
  }

  @override
  void didUpdateWidget(SearchScreen old) {
    super.didUpdateWidget(old);
    if (widget.query != old.query) _runFromRoute();
  }

  void _runFromRoute() {
    final q = widget.query?.trim();
    if (q != null && q.isNotEmpty && q != _query) {
      _controller.text = q;
      WidgetsBinding.instance.addPostFrameCallback((_) => _search(q));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    _tabs.dispose();
    super.dispose();
  }

  void _search(String raw) {
    final q = raw.trim();
    if (q.isEmpty) return;
    _focus.unfocus();
    ref.read(appSettingsProvider.notifier).addRecentSearch(q);
    setState(() {
      _query = q;
      _token++;
      _songs.clear();
      _long.clear();
      _seen.clear();
      _page = 0;
      _songsDone = false;
      _songsError = null;
      _loadingSongs = false;
      _artists = null;
      _playlists = null;
      _albums = null;
    });
    _tabs.index = 0;
    _loadMore();
  }

  /// Siguiente página de canciones.
  Future<void> _loadMore() async {
    final q = _query;
    if (q == null || _loadingSongs || _songsDone) return;
    final token = _token;
    final page = _page;
    setState(() {
      _loadingSongs = true;
      _songsError = null;
    });
    try {
      final found = await ref.read(youtubeRepositoryProvider).searchPage(q, page);
      if (token != _token || !mounted) return;
      final fresh = found.where((t) => _seen.add(t.id)).toList();
      setState(() {
        _page++;
        _songs.addAll(fresh.where((t) => !t.isLong));
        _long.addAll(fresh.where((t) => t.isLong));
        _songsDone = fresh.isEmpty || _page >= _maxPages;
        _loadingSongs = false;
      });
      // Precarga especulativa: el primer resultado suele ser el que se toca.
      if (page == 0 && _songs.isNotEmpty && ref.read(appSettingsProvider).prefetchSearch) {
        ref.read(youtubeRepositoryProvider).prefetch(_songs.first.id);
      }
      // Pocas canciones en la primera página (muchos álbumes completos): se pide otra ya.
      if (_songs.length < 15 && !_songsDone) _loadMore();
    } catch (e) {
      if (token != _token || !mounted) return;
      setState(() {
        _songsError = '$e';
        _loadingSongs = false;
      });
    }
  }

  void _onTab() {
    final q = _query;
    if (q == null) return;
    final yt = ref.read(youtubeRepositoryProvider);
    switch (_tabs.index) {
      case 1:
        _artists ??= yt.searchArtists(q);
      case 2:
        _playlists ??= yt.searchPlaylists(q);
      case 3:
        _albums ??= () async {
          final artists = await (_artists ??= yt.searchArtists(q));
          // El artista buscado; si la búsqueda no es un artista, el primero verificado.
          final a = artists.where((a) => sameArtist(a.name, q)).firstOrNull ??
              artists.where((a) => a.verified).firstOrNull;
          if (a == null) return (artist: null, albums: const <YtPlaylist>[]);
          return (artist: a, albums: await yt.artistAlbums(a.id));
        }();
    }
    setState(() {});
  }

  void _retryTab(int i) {
    setState(() {
      if (i == 1) _artists = null;
      if (i == 2) _playlists = null;
      if (i == 3) _albums = null;
    });
    _onTab();
  }

  @override
  Widget build(BuildContext context) {
    final recent = ref.watch(appSettingsProvider.select((s) => s.recentSearches));
    final searching = _query != null;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 76,
        titleSpacing: 16,
        title: TextField(
          controller: _controller,
          focusNode: _focus,
          textInputAction: TextInputAction.search,
          onSubmitted: _search,
          style: const TextStyle(fontSize: 16),
          decoration: InputDecoration(
            hintText: '¿Qué quieres escuchar?',
            prefixIcon: const Icon(LucideIcons.search, size: 20, color: AppColors.textDim),
            suffixIcon: ListenableBuilder(
              listenable: _controller,
              builder: (_, _) => _controller.text.isEmpty
                  ? const SizedBox.shrink()
                  : IconButton(
                      tooltip: 'Borrar',
                      icon: const Icon(LucideIcons.x, size: 18),
                      onPressed: () {
                        _controller.clear();
                        _focus.requestFocus();
                      },
                    ),
            ),
          ),
        ),
        bottom: searching
            ? TabBar(
                controller: _tabs,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                indicatorColor: AppColors.accent,
                labelColor: AppColors.accent,
                unselectedLabelColor: AppColors.textDim,
                labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                tabs: const [Tab(text: 'Canciones'), Tab(text: 'Artistas'), Tab(text: 'Listas'), Tab(text: 'Álbumes')],
              )
            : null,
      ),
      body: !searching
          ? _Recent(
              recent: recent,
              onPick: (q) {
                _controller.text = q;
                _search(q);
              },
            )
          : TabBarView(
              controller: _tabs,
              children: [
                _songsTab(),
                _futureTab<List<YtArtist>>(_artists, 1, _artistsList),
                _futureTab<List<YtPlaylist>>(_playlists, 2, _playlistsList),
                _futureTab<_Albums>(_albums, 3, _albumsList),
              ],
            ),
    );
  }

  // ---------------------------------------------------------------- canciones

  void _play(int i) => ref.read(audioHandlerProvider).playTracks(List.of(_songs), i);

  Widget _songsTab() {
    if (_songs.isEmpty) {
      if (_songsError != null) {
        return _Message(
          icon: LucideIcons.circleAlert,
          title: 'No se pudo buscar',
          text: _songsError!,
          action: FilledButton(onPressed: _loadMore, child: const Text('Reintentar')),
        );
      }
      if (_loadingSongs || !_songsDone) {
        return const _Message(icon: LucideIcons.search, title: 'Buscando en YouTube…', text: '', loading: true);
      }
      return const _Message(icon: LucideIcons.searchX, title: 'Sin resultados', text: 'Prueba con otras palabras.');
    }
    return NotificationListener<ScrollNotification>(
      // Scroll infinito: cerca del final se pide la siguiente página.
      onNotification: (n) {
        if (n.metrics.extentAfter < 900) _loadMore();
        return false;
      },
      child: ListView.builder(
        padding: const EdgeInsets.only(top: 4, bottom: 16),
        itemCount: _songs.length + 1,
        itemBuilder: (_, i) {
          if (i < _songs.length) return TrackTile(track: _songs[i], onTap: () => _play(i));
          return _Footer(
            loading: _loadingSongs,
            done: _songsDone,
            error: _songsError,
            onRetry: _loadMore,
            count: _songs.length,
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------- otras pestañas

  Widget _futureTab<T>(Future<T>? future, int tab, Widget Function(T) builder) {
    if (future == null) {
      return const _Message(icon: LucideIcons.search, title: 'Buscando en YouTube…', text: '', loading: true);
    }
    return FutureBuilder<T>(
      future: future,
      builder: (_, snap) {
        if (snap.hasError) {
          return _Message(
            icon: LucideIcons.circleAlert,
            title: 'No se pudo buscar',
            text: '${snap.error}',
            action: FilledButton(onPressed: () => _retryTab(tab), child: const Text('Reintentar')),
          );
        }
        if (!snap.hasData) {
          return const _Message(icon: LucideIcons.search, title: 'Buscando en YouTube…', text: '', loading: true);
        }
        return builder(snap.data as T);
      },
    );
  }

  Widget _artistsList(List<YtArtist> artists) {
    if (artists.isEmpty) {
      return const _Message(icon: LucideIcons.userX, title: 'Sin artistas', text: 'Prueba con otras palabras.');
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: artists.length,
      itemBuilder: (_, i) {
        final a = artists[i];
        return ListTile(
          contentPadding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
          leading: _RoundImage(url: a.thumbnail, size: 56, icon: LucideIcons.mic),
          title: Row(
            children: [
              Flexible(
                child: Text(a.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
              ),
              if (a.verified) ...[
                const SizedBox(width: 6),
                const Icon(LucideIcons.badgeCheck, size: 16, color: AppColors.accent),
              ],
            ],
          ),
          subtitle: Text(a.followersText, style: const TextStyle(color: AppColors.textDim, fontSize: 13)),
          trailing: IconButton(
            tooltip: 'Más opciones',
            icon: const Icon(LucideIcons.ellipsisVertical, size: 20, color: AppColors.textDim),
            onPressed: () => showArtistMenu(context, ref, a.name, channel: a),
          ),
          onTap: () => openYtArtist(context, a),
          onLongPress: () => showArtistMenu(context, ref, a.name, channel: a),
        );
      },
    );
  }

  Widget _playlistsList(List<YtPlaylist> lists) {
    if (lists.isEmpty) {
      return const _Message(icon: LucideIcons.listX, title: 'Sin listas', text: 'Prueba con otras palabras.');
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: lists.length,
      itemBuilder: (_, i) => PlaylistTile(playlist: lists[i]),
    );
  }

  Widget _albumsList(_Albums data) {
    final albums = data.albums;
    if (albums.isEmpty && _long.isEmpty) {
      return const _Message(
        icon: LucideIcons.discAlbum,
        title: 'Sin álbumes',
        text: 'Busca el nombre de un artista para ver sus álbumes.',
      );
    }
    return ListView(
      padding: const EdgeInsets.only(top: 8, bottom: 16),
      children: [
        if (albums.isNotEmpty) ...[
          _SectionLabel('Álbumes de ${data.artist!.name}'),
          for (final a in albums) PlaylistTile(playlist: a),
        ],
        if (_long.isNotEmpty) ...[
          const _SectionLabel('Álbumes completos y en vivo (un solo video)'),
          for (final t in _long)
            TrackTile(track: t, onTap: () => ref.read(audioHandlerProvider).playTracks([t], 0)),
        ],
      ],
    );
  }
}

/// Lista o álbum de YouTube.
class PlaylistTile extends StatelessWidget {
  const PlaylistTile({super.key, required this.playlist});
  final YtPlaylist playlist;

  @override
  Widget build(BuildContext context) {
    final p = playlist;
    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      // Tamaño fijo: el degradado sin carátula no tiene tamaño propio y ocuparía toda la fila.
      leading: SizedBox.square(
        dimension: 56,
        child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: p.thumbnail == null
            ? CoverPlaceholder(size: 56, icon: p.isAlbum ? LucideIcons.discAlbum : LucideIcons.listMusic)
            : CachedNetworkImage(
                imageUrl: p.thumbnail!,
                width: 56,
                height: 56,
                fit: BoxFit.cover,
                errorWidget: (_, _, _) => const CoverPlaceholder(size: 56, icon: LucideIcons.listMusic),
              ),
        ),
      ),
      title: Text(p.title,
          maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(
        [p.isAlbum ? 'Álbum' : 'Lista', ?p.owner].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: AppColors.textDim, fontSize: 13),
      ),
      trailing: const Icon(LucideIcons.chevronRight, color: AppColors.textDim),
      onTap: () => openYtPlaylist(context, p),
    );
  }
}

/// Foto redonda de un artista.
class _RoundImage extends StatelessWidget {
  const _RoundImage({required this.url, required this.size, required this.icon});
  final String? url;
  final double size;
  final IconData icon;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: ClipOval(
        child: url == null
            ? CoverPlaceholder(size: size, icon: icon)
            : CachedNetworkImage(
                imageUrl: url!,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorWidget: (_, _, _) => CoverPlaceholder(size: size, icon: icon),
              ),
        ),
      );
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: AppColors.textDim)),
      );
}

/// Pie de la lista de canciones: cargando más, error o fin.
class _Footer extends StatelessWidget {
  const _Footer({required this.loading, required this.done, required this.error, required this.onRetry, required this.count});
  final bool loading;
  final bool done;
  final String? error;
  final VoidCallback onRetry;
  final int count;

  @override
  Widget build(BuildContext context) {
    final Widget child;
    if (error != null) {
      child = TextButton.icon(
        onPressed: onRetry,
        icon: const Icon(LucideIcons.refreshCw, size: 18),
        label: const Text('No se pudieron cargar más. Reintentar'),
      );
    } else if (done) {
      child = Text('$count canciones · no hay más resultados',
          style: const TextStyle(color: AppColors.textFaint, fontSize: 13));
    } else {
      child = Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.accent)),
          const SizedBox(width: 12),
          Text(loading ? 'Cargando más canciones…' : 'Desliza para ver más',
              style: const TextStyle(color: AppColors.textDim, fontSize: 13)),
        ],
      );
    }
    return Padding(padding: const EdgeInsets.symmetric(vertical: 20), child: Center(child: child));
  }
}

class _Recent extends ConsumerWidget {
  const _Recent({required this.recent, required this.onPick});
  final List<String> recent;
  final void Function(String) onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (recent.isEmpty) {
      return const _Message(
        icon: LucideIcons.music,
        title: 'Busca canciones, artistas o álbumes',
        text: 'Los resultados vienen de YouTube.',
      );
    }
    return ListView(
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 4),
          child: Text('Búsquedas recientes', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        ),
        for (final q in recent)
          ListTile(
            leading: const Icon(LucideIcons.history, size: 20),
            title: Text(q),
            trailing: IconButton(
              tooltip: 'Quitar',
              icon: const Icon(LucideIcons.x, size: 18),
              onPressed: () => ref.read(appSettingsProvider.notifier).removeRecentSearch(q),
            ),
            onTap: () => onPick(q),
          ),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.title, required this.text, this.action, this.loading = false});

  final IconData icon;
  final String title;
  final String text;
  final Widget? action;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (loading)
              const SizedBox.square(dimension: 36, child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.accent))
            else
              Icon(icon, size: 40, color: AppColors.textFaint),
            const SizedBox(height: 14),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            if (text.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textDim)),
            ],
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}

/// Para enlazar desde otras pantallas.
void goSearch(BuildContext context, String q) => context.go('/buscar?q=${Uri.encodeQueryComponent(q)}');

