import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/app_settings.dart';
import '../../data/models/track.dart';
import '../../player/player_providers.dart';
import '../../widgets/track_tile.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key, this.query});

  /// Búsqueda pedida desde otra pantalla (/buscar?q=...).
  final String? query;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  List<Track>? _results;
  String? _error;
  bool _loading = false;
  int _token = 0;
  String? _lastQuery;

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
    if (q != null && q.isNotEmpty && q != _lastQuery) {
      _controller.text = q;
      WidgetsBinding.instance.addPostFrameCallback((_) => _search(q));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _search(String raw) async {
    final q = raw.trim();
    if (q.isEmpty) return;
    _focus.unfocus();
    _lastQuery = q;
    final token = ++_token;
    setState(() {
      _loading = true;
      _error = null;
    });
    ref.read(appSettingsProvider.notifier).addRecentSearch(q);
    try {
      final found = await ref.read(youtubeRepositoryProvider).search(q);
      // Álbumes completos y conciertos (> 15 min) van después de las canciones.
      final r = [...found.where((t) => !t.isLong), ...found.where((t) => t.isLong)];
      if (token != _token || !mounted) return;
      setState(() => _results = r);
      // Precarga especulativa: el primer resultado suele ser el que se toca.
      if (r.isNotEmpty && ref.read(appSettingsProvider).prefetchSearch) {
        ref.read(youtubeRepositoryProvider).prefetch(r.first.id);
      }
    } catch (e) {
      if (token != _token || !mounted) return;
      setState(() => _error = '$e');
    } finally {
      if (token == _token && mounted) setState(() => _loading = false);
    }
  }

  void _play(int i) {
    final results = _results!;
    final t = results[i];
    // Un álbum completo suena solo; una canción sigue con las demás canciones (sin los videos largos).
    if (t.isLong) {
      ref.read(audioHandlerProvider).playTracks([t], 0);
    } else {
      final songs = results.where((x) => !x.isLong).toList();
      ref.read(audioHandlerProvider).playTracks(songs, songs.indexOf(t));
    }
  }

  @override
  Widget build(BuildContext context) {
    final recent = ref.watch(appSettingsProvider.select((s) => s.recentSearches));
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
      ),
      body: Column(
        children: [
          AnimatedSwitcher(
            duration: AppMotion.normal,
            child: _loading
                ? const LinearProgressIndicator(minHeight: 2, color: AppColors.accent)
                : const SizedBox(height: 2),
          ),
          Expanded(child: _body(recent)),
        ],
      ),
    );
  }

  Widget _body(List<String> recent) {
    if (_error != null) {
      return _Message(
        icon: LucideIcons.circleAlert,
        title: 'No se pudo buscar',
        text: _error!,
        action: FilledButton(onPressed: () => _search(_controller.text), child: const Text('Reintentar')),
      );
    }
    final results = _results;
    if (results == null) {
      if (_loading) return const _Message(icon: LucideIcons.search, title: 'Buscando en YouTube…', text: '');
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
              onTap: () {
                _controller.text = q;
                _search(q);
              },
            ),
        ],
      );
    }
    if (results.isEmpty) {
      return const _Message(icon: LucideIcons.searchX, title: 'Sin resultados', text: 'Prueba con otras palabras.');
    }
    final firstLong = results.indexWhere((t) => t.isLong);
    return ListView.builder(
      padding: const EdgeInsets.only(top: 4, bottom: 16),
      itemCount: results.length,
      itemBuilder: (_, i) {
        final tile = TrackTile(track: results[i], onTap: () => _play(i));
        if (i != firstLong) return tile;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Text('Álbumes completos y en vivo',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: AppColors.textDim)),
            ),
            tile,
          ],
        );
      },
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.title, required this.text, this.action});

  final IconData icon;
  final String title;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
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
