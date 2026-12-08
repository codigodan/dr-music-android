import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../data/backup/backup_service.dart';
import '../../data/covers/cover_finder.dart';
import '../../system/files_channel.dart';
import '../../core/app_settings.dart';
import '../../core/backgrounds.dart';
import '../../data/youtube/youtube_repository.dart';
import '../../player/player_providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final bg = ref.watch(backgroundStatusProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const _Header('YouTube'),
          const _YtDlpTile(),
          const _Header('Reproducción en segundo plano'),
          ListTile(
            leading: const Icon(LucideIcons.batteryCharging),
            title: const Text('Que la música no se corte'),
            subtitle: Text(bg == null
                ? 'Comprobando…'
                : bg.allOk
                    ? 'Todo listo'
                    : 'Falta ajustar la batería${bg.device.isXiaomi ? ' o el inicio automático' : ''}'),
            trailing: Icon(
              bg?.allOk == true ? LucideIcons.circleCheck : LucideIcons.circleAlert,
              color: bg?.allOk == true ? AppColors.accent : AppColors.warn,
            ),
            onTap: () => context.push('/ajustes/bateria'),
          ),
          const _Header('Reproducción'),
          SwitchListTile(
            secondary: const Icon(LucideIcons.infinity),
            title: const Text('Reproducción automática'),
            subtitle: const Text(
                'Cuando se acaba la cola, sigue con canciones parecidas a la última (como en YouTube). '
                'No repite lo que escuchaste en los últimos 7 días.'),
            value: settings.autoplay,
            onChanged: ref.read(appSettingsProvider.notifier).setAutoplay,
          ),
          const _Header('Rendimiento'),
          SwitchListTile(
            secondary: const Icon(LucideIcons.zap),
            title: const Text('Precargar el primer resultado'),
            subtitle: const Text(
                'Al buscar, prepara en segundo plano el primer resultado para que empiece antes. '
                'Usa un poco más de batería y datos.'),
            value: settings.prefetchSearch,
            onChanged: ref.read(appSettingsProvider.notifier).setPrefetchSearch,
          ),
          const _StartTimings(),
          const _Header('Letras'),
          SwitchListTile(
            secondary: const Icon(LucideIcons.micVocal),
            title: const Text('Buscar letras en internet'),
            subtitle: const Text(
                'Letras sincronizadas de LRCLIB (lrclib.net) para la pantalla de letra y el karaoke. '
                'Las ya guardadas se ven aunque esté apagado y sin internet.'),
            value: settings.lyricsEnabled,
            onChanged: ref.read(appSettingsProvider.notifier).setLyricsEnabled,
          ),
          const _Header('Personalización'),
          const _PersonalTiles(),
          const _Header('Carátulas de tu música'),
          const _CoverTiles(),
          const _Header('Copia de seguridad'),
          const _BackupTiles(),
          const _Header('Información'),
          ListTile(
            leading: const Icon(LucideIcons.info),
            title: const Text('Acerca de y aviso legal'),
            subtitle: const Text('Versión, licencia y uso responsable'),
            onTap: () => context.push('/ajustes/acerca'),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 6),
        child: Text(text.toUpperCase(),
            style: const TextStyle(
                fontSize: 12, letterSpacing: 1.2, fontWeight: FontWeight.w700, color: AppColors.accent)),
      );
}

class _YtDlpTile extends ConsumerWidget {
  const _YtDlpTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(youtubeRepositoryProvider);
    return ValueListenableBuilder<YtDlpStatus>(
      valueListenable: repo.status,
      builder: (context, s, _) {
        final last = s.lastCheck;
        final when = last == null
            ? 'nunca'
            : '${last.day}/${last.month}/${last.year} ${last.hour}:${last.minute.toString().padLeft(2, '0')}';
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Card(
            color: AppColors.surface2,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.version ?? 'yt-dlp', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  const SizedBox(height: 4),
                  Text(
                    'YouTube cambia seguido. Si algo deja de sonar, actualiza.\n'
                    'Última comprobación: $when${s.lastResult == null ? '' : ' · ${s.lastResult}'}',
                    style: const TextStyle(color: AppColors.textDim, fontSize: 13, height: 1.4),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: s.updating
                          ? null
                          : () async {
                              final messenger = ScaffoldMessenger.of(context);
                              try {
                                final r = await repo.updateYtDlp();
                                messenger.showSnackBar(SnackBar(content: Text(r)));
                              } catch (e) {
                                messenger.showSnackBar(SnackBar(content: Text('No se pudo actualizar: $e')));
                              }
                            },
                      icon: s.updating
                          ? const SizedBox(
                              width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(LucideIcons.refreshCw, size: 18),
                      label: Text(s.updating ? 'Actualizando…' : 'Actualizar YouTube (yt-dlp)'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _StartTimings extends ConsumerWidget {
  const _StartTimings();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timings = ref.watch(startTimingsProvider).value ?? const [];
    return ExpansionTile(
      leading: const Icon(LucideIcons.timer),
      title: const Text('Tiempos de inicio'),
      subtitle: Text(timings.isEmpty
          ? 'Aún no hay datos'
          : 'Última: ${(timings.first.elapsed.inMilliseconds / 1000).toStringAsFixed(1)} s'),
      children: [
        for (final t in timings)
          ListTile(
            dense: true,
            title: Text(t.track.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(t.source.label),
            trailing: Text('${(t.elapsed.inMilliseconds / 1000).toStringAsFixed(1)} s',
                style: const TextStyle(fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()])),
          ),
      ],
    );
  }
}

/// Exportar e importar me gusta, listas, historial, emisoras favoritas y ajustes.
class _BackupTiles extends ConsumerStatefulWidget {
  const _BackupTiles();

  @override
  ConsumerState<_BackupTiles> createState() => _BackupTilesState();
}

class _BackupTilesState extends ConsumerState<_BackupTiles> {
  bool _busy = false;

  void _snack(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _export() async {
    setState(() => _busy = true);
    try {
      final backup = ref.read(backupProvider);
      final json = await backup.exportJson();
      final summary = BackupService.summary(BackupService.parse(json));
      final d = DateTime.now();
      final name = 'dr-music-free-copia-${d.year}-${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}.json';
      final saved = await FilesChannel.saveText(name, json);
      if (saved != null) _snack('Copia guardada: $summary');
    } catch (e) {
      _snack('No se pudo guardar la copia: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    setState(() => _busy = true);
    try {
      final text = await FilesChannel.openText();
      if (text == null || !mounted) return;
      final data = BackupService.parse(text);
      final s = BackupService.summary(data);
      final when = s.exportedAt == null
          ? ''
          : ' del ${s.exportedAt!.day}/${s.exportedAt!.month}/${s.exportedAt!.year}';
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('¿Importar esta copia?'),
          content: Text('Copia$when con $s.\n\n'
              'Reemplaza tus me gusta, listas, historial, emisoras favoritas y ajustes actuales. '
              'Tus canciones descargadas en este celular se conservan.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Importar')),
          ],
        ),
      );
      if (ok != true) return;
      await ref.read(backupProvider).import(data);
      ref.invalidate(appSettingsProvider);
      ref.invalidate(radioCountryProvider);
      ref.invalidate(forYouProvider);
      unawaited(ref.read(downloadManagerProvider).verifyFiles());
      _snack('Copia importada: $s');
    } on BackupException catch (e) {
      _snack(e.message);
    } catch (e) {
      _snack('No se pudo importar: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
        children: [
          ListTile(
            leading: const Icon(LucideIcons.hardDriveUpload),
            title: const Text('Exportar copia de seguridad'),
            subtitle: const Text('Guarda en un archivo tus me gusta, listas, historial, emisoras favoritas, '
                'letras corregidas y ajustes. No incluye los archivos de música.'),
            trailing: _busy ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)) : null,
            onTap: _busy ? null : _export,
          ),
          ListTile(
            leading: const Icon(LucideIcons.hardDriveDownload),
            title: const Text('Importar copia de seguridad'),
            subtitle: const Text('Recupera todo desde un archivo exportado (en este u otro celular).'),
            onTap: _busy ? null : _import,
          ),
        ],
      );
}

/// Nombre para el saludo y fondo de "Reproduciendo".
class _PersonalTiles extends ConsumerWidget {
  const _PersonalTiles();

  Future<void> _editName(BuildContext context, WidgetRef ref) async {
    final c = TextEditingController(text: ref.read(appSettingsProvider).userName);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tu nombre'),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLength: 24,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'Cómo quieres que te saludemos', counterText: ''),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Guardar')),
        ],
      ),
    );
    if (name != null) ref.read(appSettingsProvider.notifier).setUserName(name);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appSettingsProvider);
    final bg = NowPlayingBackground.byId(s.background);
    return Column(
      children: [
        ListTile(
          leading: const Icon(LucideIcons.userRound),
          title: const Text('Tu nombre'),
          subtitle: Text(s.userName.isEmpty ? 'Sin nombre: el saludo es solo "Buenas tardes"' : s.userName),
          onTap: () => _editName(context, ref),
        ),
        ListTile(
          leading: const Icon(LucideIcons.palette),
          title: const Text('Fondo de Reproduciendo'),
          subtitle: Text(bg.label),
          onTap: () => showBackgroundPicker(context),
        ),
      ],
    );
  }
}

/// Elegir el fondo de "Reproduciendo".
Future<void> showBackgroundPicker(BuildContext context) =>
    showModalBottomSheet<void>(context: context, builder: (_) => const _BackgroundSheet());

class _BackgroundSheet extends ConsumerWidget {
  const _BackgroundSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(appSettingsProvider.select((s) => s.background));
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 8, 4, 14),
              child: Text('Fondo de Reproduciendo', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
            Wrap(
              spacing: 12,
              runSpacing: 14,
              children: [
                for (final b in NowPlayingBackground.all)
                  _BackgroundChoice(
                    background: b,
                    selected: b.id == current,
                    onTap: () => ref.read(appSettingsProvider.notifier).setBackground(b.id),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BackgroundChoice extends StatelessWidget {
  const _BackgroundChoice({required this.background, required this.selected, required this.onTap});
  final NowPlayingBackground background;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = background.colors;
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 100,
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 120,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: selected ? AppColors.accent : AppColors.border, width: selected ? 2.5 : 1),
                gradient: colors == null
                    // "Colores de la carátula": una muestra con varios tonos.
                    ? const SweepGradient(colors: [Color(0xFF7C3AED), Color(0xFFF97316), Color(0xFF10B981), Color(0xFF22A6F2), Color(0xFF7C3AED)])
                    : RadialGradient(center: const Alignment(0, -.6), radius: 1.2, colors: colors, stops: const [0, .45, 1]),
              ),
              child: colors == null
                  ? const Center(child: Icon(LucideIcons.image, color: Colors.white, size: 28))
                  : null,
            ),
            const SizedBox(height: 6),
            Text(background.label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: TextStyle(fontSize: 12.5, fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}

/// Carátulas para la música del celular: buscarlas en internet y guardarlas en los archivos.
class _CoverTiles extends ConsumerStatefulWidget {
  const _CoverTiles();

  @override
  ConsumerState<_CoverTiles> createState() => _CoverTilesState();
}

class _CoverTilesState extends ConsumerState<_CoverTiles> {
  bool _busy = false;
  int? _pending;

  @override
  void initState() {
    super.initState();
    _count();
  }

  Future<void> _count() async {
    final n = (await coverFinder.pendingEmbeds()).length;
    if (mounted) setState(() => _pending = n);
  }

  Future<void> _toggleEmbed(bool on) async {
    if (!on) {
      ref.read(appSettingsProvider.notifier).setEmbedCovers(false);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Guardar carátulas en los archivos?'),
        content: const Text(
          'Las carátulas encontradas en internet se guardarán dentro de cada archivo de música '
          '(con FFmpeg), para que también se vean en otros reproductores y en el PC.\n\n'
          'Esto modifica tus archivos. Android te pedirá permiso antes de cambiarlos; '
          'el audio no se toca.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Activar')),
        ],
      ),
    );
    if (ok != true) return;
    ref.read(appSettingsProvider.notifier).setEmbedCovers(true);
    await _embedNow();
  }

  Future<void> _embedNow() async {
    final items = await coverFinder.pendingEmbeds();
    if (items.isEmpty) {
      _snack('No hay carátulas pendientes: se guardarán cuando se encuentren nuevas.');
      return;
    }
    setState(() => _busy = true);
    try {
      final r = await FilesChannel.embedCovers([
        for (final i in items) {'uri': i['uri']!, 'cover': i['cover']!},
      ]);
      if (r['cancelled'] == true) {
        _snack('No se modificó ningún archivo.');
        return;
      }
      final failed = {for (final f in (r['failed'] as List? ?? const [])) (f as Map)['uri'] as String};
      await coverFinder.markEmbedded([for (final i in items) if (!failed.contains(i['uri'])) i['id']!]);
      _snack('Carátulas guardadas en ${r['ok']} archivos'
          '${failed.isEmpty ? '' : '; ${failed.length} no se pudieron (formato no compatible o archivo protegido)'}.');
    } catch (e) {
      _snack('No se pudieron guardar: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
      await _count();
    }
  }

  void _snack(String t) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appSettingsProvider);
    return Column(
      children: [
        SwitchListTile(
          secondary: const Icon(LucideIcons.imageDown),
          title: const Text('Buscar carátulas en internet'),
          subtitle: const Text('Para la música del celular que no trae carátula: se buscan por título y artista '
              '(Deezer, iTunes o YouTube) y se guardan para verlas sin internet.'),
          value: s.onlineCovers,
          onChanged: ref.read(appSettingsProvider.notifier).setOnlineCovers,
        ),
        SwitchListTile(
          secondary: const Icon(LucideIcons.fileImage),
          title: const Text('Guardar carátulas en los archivos'),
          subtitle: const Text('Las mete dentro de cada canción para verlas también en otros reproductores. '
              'Pide confirmación antes de modificar los archivos.'),
          value: s.embedCovers,
          onChanged: _busy ? null : _toggleEmbed,
        ),
        if (s.embedCovers && (_pending ?? 0) > 0)
          ListTile(
            leading: _busy
                ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(LucideIcons.save),
            title: Text(_busy ? 'Guardando carátulas…' : 'Guardar ahora ($_pending pendientes)'),
            onTap: _busy ? null : _embedNow,
          ),
      ],
    );
  }
}
