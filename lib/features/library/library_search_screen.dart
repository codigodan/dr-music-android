import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/title_parser.dart';
import '../../data/models/track.dart';
import '../../player/player_providers.dart';
import '../../widgets/track_tile.dart';
import 'collection_widgets.dart';

enum LibrarySort { name, artist, recent }

/// Buscar en tu música: título, artista y álbum, en todo lo tuyo (celular, descargas,
/// me gusta y listas). Se puede ordenar y, en listas largas, saltar por letra.
class LibrarySearchScreen extends ConsumerStatefulWidget {
  const LibrarySearchScreen({super.key, this.initialQuery = '', this.initialSort = LibrarySort.name});
  final String initialQuery;
  final LibrarySort initialSort;

  @override
  ConsumerState<LibrarySearchScreen> createState() => _LibrarySearchScreenState();
}

class _LibrarySearchScreenState extends ConsumerState<LibrarySearchScreen> {
  static const _rowHeight = 76.0;

  late final _query = TextEditingController(text: widget.initialQuery);
  final _scroll = ScrollController();
  List<Track>? _all;
  int _revision = -1;
  late var _sort = widget.initialSort;
  String? _letter; // letra que se está mostrando al arrastrar

  @override
  void dispose() {
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final songs = await ref.read(libraryProvider).searchableSongs();
    if (mounted) setState(() => _all = songs);
  }

  List<Track> _results() {
    final lib = ref.read(libraryProvider);
    final words = normalizeName(_query.text).split(' ').where((w) => w.isNotEmpty).toList();
    final list = [
      for (final t in _all ?? const <Track>[])
        if (words.isEmpty || _matches(normalizeName('${t.title} ${t.artist} ${t.album ?? ''}'), words)) t,
    ];
    int byName(Track a, Track b) => normalizeName(a.title).compareTo(normalizeName(b.title));
    switch (_sort) {
      case LibrarySort.name:
        list.sort(byName);
      case LibrarySort.artist:
        list.sort((a, b) {
          final c = normalizeName(a.artist).compareTo(normalizeName(b.artist));
          return c != 0 ? c : byName(a, b);
        });
      case LibrarySort.recent:
        list.sort((a, b) => lib.addedAt(b).compareTo(lib.addedAt(a)));
    }
    return list;
  }

  static bool _matches(String text, List<String> words) => words.every(text.contains);

  /// Letra con la que se agrupa una canción en el orden actual ("#" si empieza con número o signo).
  String _keyOf(Track t) {
    final s = normalizeName(_sort == LibrarySort.artist ? t.artist : t.title);
    final c = s.isEmpty ? '#' : s[0].toUpperCase();
    return RegExp('[A-Z]').hasMatch(c) ? c : '#';
  }

  void _jump(List<Track> list, String letter) {
    final i = list.indexWhere((t) => _keyOf(t) == letter);
    if (i < 0) return;
    final max = _scroll.position.maxScrollExtent;
    _scroll.jumpTo((i * _rowHeight).clamp(0, max));
  }

  @override
  Widget build(BuildContext context) {
    final rev = ref.watch(libraryRevisionProvider).value ?? 0;
    if (rev != _revision) {
      _revision = rev;
      _load();
    }
    final list = _results();
    final letters = _sort == LibrarySort.recent || list.length < 30
        ? const <String>[]
        : list.map(_keyOf).toSet().toList();

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _query,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Busca en tu música',
            border: InputBorder.none,
            suffixIcon: _query.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Borrar',
                    icon: const Icon(LucideIcons.x, size: 20),
                    onPressed: () => setState(_query.clear),
                  ),
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
            child: Row(
              children: [
                for (final (s, label) in [
                  (LibrarySort.name, 'Nombre'),
                  (LibrarySort.artist, 'Artista'),
                  (LibrarySort.recent, 'Recién agregadas'),
                ]) ...[
                  ChoiceChip(
                    label: Text(label),
                    selected: _sort == s,
                    onSelected: (_) {
                      setState(() => _sort = s);
                      if (_scroll.hasClients) _scroll.jumpTo(0);
                    },
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _all == null ? 'Cargando…' : countText(list.length),
                style: const TextStyle(color: AppColors.textFaint, fontSize: 12),
              ),
            ),
          ),
          Expanded(
            child: list.isEmpty && _all != null
                ? EmptyMessage(
                    icon: LucideIcons.searchX,
                    title: _query.text.isEmpty ? 'Tu biblioteca está vacía' : 'Sin resultados',
                    text: _query.text.isEmpty
                        ? 'Aquí aparece tu música del celular, tus descargas, tus me gusta y tus listas.'
                        : 'No hay canciones con "${_query.text}" en el título, el artista o el álbum.',
                  )
                : Stack(
                    children: [
                      ListView.builder(
                        controller: _scroll,
                        itemExtent: _rowHeight,
                        padding: EdgeInsets.only(right: letters.isEmpty ? 0 : 20, bottom: 24),
                        itemCount: list.length,
                        itemBuilder: (_, i) => TrackTile(
                          track: list[i],
                          onTap: () => playCollection(ref, list, start: i),
                        ),
                      ),
                      if (letters.isNotEmpty)
                        Positioned(
                          right: 0,
                          top: 0,
                          bottom: 0,
                          child: _LetterBar(
                            letters: letters,
                            onLetter: (l) {
                              if (l != _letter) setState(() => _letter = l);
                              _jump(list, l);
                            },
                            onEnd: () => setState(() => _letter = null),
                          ),
                        ),
                      if (_letter != null)
                        Center(
                          child: Container(
                            width: 72,
                            height: 72,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.accent,
                              borderRadius: BorderRadius.circular(AppRadius.lg),
                            ),
                            child: Text(_letter!,
                                style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: Colors.white)),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// Barra de letras a la derecha: tocar o arrastrar salta a esa letra.
class _LetterBar extends StatelessWidget {
  const _LetterBar({required this.letters, required this.onLetter, required this.onEnd});
  final List<String> letters;
  final ValueChanged<String> onLetter;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final h = box.maxHeight / letters.length;
          void pick(double y) => onLetter(letters[(y / h).floor().clamp(0, letters.length - 1)]);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragStart: (d) => pick(d.localPosition.dy),
            onVerticalDragUpdate: (d) => pick(d.localPosition.dy),
            onVerticalDragEnd: (_) => onEnd(),
            onTapDown: (d) => pick(d.localPosition.dy),
            onTapUp: (_) => onEnd(),
            child: SizedBox(
              width: 22,
              child: Column(
                children: [
                  for (final l in letters)
                    SizedBox(
                      height: h,
                      child: Center(
                        child: Text(l,
                            style: TextStyle(
                                fontSize: h.clamp(8.0, 12.0),
                                fontWeight: FontWeight.w700,
                                color: AppColors.textDim)),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      );
}
