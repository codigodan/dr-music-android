import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../data/lyrics/lrclib.dart';
import '../../data/models/track.dart';
import '../../player/player_providers.dart';

/// "Buscar letra" a mano: corregir título y artista, buscar en LRCLIB y elegir.
/// La corrección se recuerda para esta canción.
Future<void> showManualLyricsSearch(BuildContext context, WidgetRef ref, Track track) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: _ManualSearch(track: track),
      ),
    );

class _ManualSearch extends ConsumerStatefulWidget {
  const _ManualSearch({required this.track});
  final Track track;

  @override
  ConsumerState<_ManualSearch> createState() => _ManualSearchState();
}

class _ManualSearchState extends ConsumerState<_ManualSearch> {
  final _title = TextEditingController();
  final _artist = TextEditingController();
  List<LyricsCandidate>? _results;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final t = widget.track;
    _title.text = cleanLyricsTitle(t.title);
    _artist.text = t.artist == 'Artista desconocido' ? '' : (mainArtist(t.artist) ?? '');
    // Si ya se corrigió antes, se parte de esa corrección.
    ref.read(lyricsStoreProvider).correction(t.id).then((c) {
      if (c == null || !mounted) return;
      _title.text = c.title;
      _artist.text = c.artist;
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _artist.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    if (_title.text.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await ref
          .read(lyricsStoreProvider)
          .searchManual(_title.text, _artist.text, duration: widget.track.duration);
      if (mounted) setState(() => _results = r);
    } catch (e) {
      if (mounted) setState(() => _error = 'No se pudo buscar en LRCLIB. Revisa tu conexión.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _use(LyricsCandidate c) async {
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    await ref.read(lyricsStoreProvider).useCandidate(widget.track, c, title: _title.text, artist: _artist.text);
    nav.pop();
    messenger.showSnackBar(const SnackBar(content: Text('Letra guardada para esta canción')));
  }

  @override
  Widget build(BuildContext context) {
    final secs = widget.track.duration == null ? null : widget.track.duration!.inMilliseconds / 1000;
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .8,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Buscar letra', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  const Text(
                    'Corrige el título o el artista y elige la letra correcta. Se recordará para esta canción.',
                    style: TextStyle(color: AppColors.textDim),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _title,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Título', prefixIcon: Icon(LucideIcons.music, size: 18)),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _artist,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _search(),
                    decoration: const InputDecoration(
                        labelText: 'Artista (opcional)', prefixIcon: Icon(LucideIcons.mic, size: 18)),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _busy ? null : _search,
                      icon: _busy
                          ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(LucideIcons.search, size: 18),
                      label: Text(_busy ? 'Buscando…' : 'Buscar en LRCLIB'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(child: _list(secs)),
          ],
        ),
      ),
    );
  }

  Widget _list(double? secs) {
    if (_error != null) {
      return Center(child: Text(_error!, style: const TextStyle(color: AppColors.textDim)));
    }
    final r = _results;
    if (r == null) return const SizedBox.shrink();
    if (r.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Sin resultados. Prueba con menos palabras o sin el artista.',
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.textDim)),
        ),
      );
    }
    return ListView.builder(
      itemCount: r.length,
      itemBuilder: (_, i) {
        final c = r[i];
        final close = secs != null && c.durationDiff(secs) <= 4;
        final kind = c.instrumental ? 'Instrumental' : (c.synced ? 'Sincronizada' : 'Solo texto');
        return ListTile(
          leading: Icon(
            c.synced ? LucideIcons.micVocal : LucideIcons.fileText,
            color: c.synced ? AppColors.accent : AppColors.textDim,
          ),
          title: Text('${c.title} · ${c.artist}', maxLines: 2, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            [
              [kind, if (c.duration != null) formatDuration(c.duration), if (close) 'misma duración'].join(' · '),
              if (c.preview.isNotEmpty) '“${c.preview}”',
            ].join('\n'),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          isThreeLine: c.preview.isNotEmpty,
          onTap: () => _use(c),
        );
      },
    );
  }
}
