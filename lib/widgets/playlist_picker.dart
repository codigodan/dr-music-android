import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../data/models/track.dart';
import '../player/player_providers.dart';

/// Pide un nombre (crear o renombrar lista, nuevo género). Devuelve null si se cancela.
Future<String?> promptName(BuildContext context,
        {required String title, String initial = '', String action = 'Guardar', String hint = 'Nombre'}) =>
    showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(title: title, initial: initial, action: action, hint: hint),
    );

/// El diálogo es dueño de su controlador: lo libera cuando el diálogo se destruye
/// (después de la animación de cierre), no al devolver el resultado.
class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.title, required this.initial, required this.action, required this.hint});
  final String title;
  final String initial;
  final String action;
  final String hint;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final v = _controller.text.trim();
    if (v.isNotEmpty) Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        maxLength: 60,
        decoration: InputDecoration(hintText: widget.hint),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: _submit, child: Text(widget.action)),
      ],
    );
  }
}

/// Confirmación simple (borrar). Devuelve true si se acepta.
Future<bool> confirm(BuildContext context, {required String title, required String text, String action = 'Borrar'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(text),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.danger, foregroundColor: Colors.white),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// "Añadir a una lista": elige una lista o crea una nueva.
Future<void> showPlaylistPicker(BuildContext context, WidgetRef ref, List<Track> tracks) async {
  final library = ref.read(libraryProvider);
  final messenger = ScaffoldMessenger.of(context);
  final lists = await library.playlists();
  if (!context.mounted) return;

  Future<void> addTo(int id, String name) async {
    var added = 0;
    for (final t in tracks) {
      if (await library.addToPlaylist(id, t)) added++;
    }
    final text = tracks.length == 1
        ? (added == 1 ? 'Añadida a "$name"' : 'Ya estaba en "$name"')
        : 'Se añadieron $added canciones a "$name"';
    messenger.showSnackBar(SnackBar(content: Text(text)));
  }

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * .7),
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text('Añadir a una lista', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            ),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: AppColors.accentSoft,
                child: Icon(LucideIcons.plus, color: AppColors.accent),
              ),
              title: const Text('Nueva lista'),
              onTap: () async {
                Navigator.pop(ctx);
                final name = await promptName(context, title: 'Nueva lista', action: 'Crear');
                if (name == null) return;
                final id = await library.createPlaylist(name);
                await addTo(id, name);
              },
            ),
            for (final p in lists)
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.surface3,
                  child: Icon(LucideIcons.listMusic, color: AppColors.textDim),
                ),
                title: Text(p.name),
                subtitle: Text(p.count == 1 ? '1 canción' : '${p.count} canciones'),
                onTap: () {
                  Navigator.pop(ctx);
                  addTo(p.id, p.name);
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    ),
  );
}

/// Asignar género a una canción (o crear uno nuevo).
Future<void> showGenrePicker(BuildContext context, WidgetRef ref, Track t) async {
  final library = ref.read(libraryProvider);
  final genres = await library.genres();
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * .7),
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text('Género', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            ),
            for (final g in genres)
              ListTile(
                leading: Icon(g.name == t.genre ? LucideIcons.circleCheck : LucideIcons.circle,
                    color: g.name == t.genre ? AppColors.accent : AppColors.textFaint),
                title: Text(g.name),
                onTap: () {
                  Navigator.pop(ctx);
                  library.setGenre(t, g.name);
                },
              ),
            if (t.genre != null)
              ListTile(
                leading: const Icon(LucideIcons.x),
                title: const Text('Quitar género'),
                onTap: () {
                  Navigator.pop(ctx);
                  library.setGenre(t, null);
                },
              ),
            ListTile(
              leading: const Icon(LucideIcons.plus),
              title: const Text('Nuevo género'),
              onTap: () async {
                Navigator.pop(ctx);
                final name = await promptName(context, title: 'Nuevo género', action: 'Crear');
                if (name == null) return;
                await library.createGenre(name);
                await library.setGenre(t, name);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    ),
  );
}
