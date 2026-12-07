import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../data/updates/update_checker.dart';
import '../../player/player_providers.dart';

/// "Hay una nueva versión": novedades y botón para descargar el APK.
Future<void> showUpdateDialog(BuildContext context, UpdateAvailable u) {
  final r = u.release;
  final size = r.apkSize == null ? '' : ' (${(r.apkSize! / 1024 / 1024).round()} MB)';
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(LucideIcons.circleArrowUp, color: AppColors.accent, size: 36),
      title: const Text('Hay una nueva versión'),
      content: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * .5),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Versión ${r.version} · tienes la ${u.current}',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              if (r.title != r.version && r.title != 'v${r.version}') ...[
                const SizedBox(height: 4),
                Text(r.title, style: const TextStyle(color: AppColors.textDim)),
              ],
              const SizedBox(height: 14),
              const Text('Novedades', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(r.notes.isEmpty ? 'Sin descripción.' : r.notes,
                  style: const TextStyle(color: AppColors.textDim, height: 1.4)),
              const SizedBox(height: 14),
              const Text(
                'Al descargar, abre el APK desde las notificaciones o la carpeta Descargas para instalarlo. '
                'Tus me gusta, listas y descargas se conservan.',
                style: TextStyle(color: AppColors.textFaint, fontSize: 12, height: 1.35),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Más tarde')),
        if (r.apkUrl == null)
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              launchUrl(Uri.parse(r.pageUrl), mode: LaunchMode.externalApplication);
            },
            child: const Text('Ver en GitHub'),
          )
        else
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              // El navegador descarga el APK; Android pide permiso para instalarlo.
              launchUrl(Uri.parse(r.apkUrl!), mode: LaunchMode.externalApplication);
            },
            icon: const Icon(LucideIcons.download, size: 18),
            label: Text('Descargar APK$size'),
          ),
      ],
    ),
  );
}

/// Botón "Buscar actualizaciones" (Ajustes → Acerca de).
class CheckUpdatesButton extends ConsumerStatefulWidget {
  const CheckUpdatesButton({super.key});

  @override
  ConsumerState<CheckUpdatesButton> createState() => _CheckUpdatesButtonState();
}

class _CheckUpdatesButtonState extends ConsumerState<CheckUpdatesButton> {
  bool _busy = false;

  Future<void> _check() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final r = await ref.read(updateCheckerProvider).check();
    if (!mounted) return;
    setState(() => _busy = false);
    switch (r) {
      case UpdateAvailable():
        await showUpdateDialog(context, r);
      case UpToDate(:final current):
        messenger.showSnackBar(SnackBar(content: Text('Tienes la última versión ($current).')));
      case NoRepository():
        messenger.showSnackBar(const SnackBar(
            content: Text('Las actualizaciones llegarán cuando se publique el repositorio en GitHub.')));
      case UpdateFailed(:final message):
        messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        onPressed: _busy ? null : _check,
        icon: _busy
            ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(LucideIcons.refreshCw, size: 18),
        label: Text(_busy ? 'Buscando…' : 'Buscar actualizaciones'),
      );
}
