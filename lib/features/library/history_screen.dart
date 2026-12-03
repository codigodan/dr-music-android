import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../player/player_providers.dart';
import '../../widgets/playlist_picker.dart';
import '../../widgets/track_tile.dart';
import 'collection_widgets.dart';

/// Historial de escuchas, agrupado por día.
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  static String _day(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Hoy';
    if (diff == 1) return 'Ayer';
    const months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
    return '${d.day} ${months[d.month - 1]}${d.year != now.year ? ' ${d.year}' : ''}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(historyProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Historial'),
        actions: [
          IconButton(
            tooltip: 'Borrar historial',
            icon: const Icon(LucideIcons.trash2),
            onPressed: () async {
              final ok = await confirm(context,
                  title: 'Borrar historial',
                  text: 'Se borran todas las escuchas y los conteos. Los mixes empezarán de cero.');
              if (ok) await ref.read(libraryProvider).clearHistory();
            },
          ),
        ],
      ),
      body: switch (history) {
        AsyncData(:final value) when value.isEmpty => const EmptyMessage(
            icon: LucideIcons.history,
            title: 'Historial vacío',
            text: 'Aquí aparecen las canciones que escuchas.',
          ),
        AsyncData(:final value) => ListView.builder(
            padding: const EdgeInsets.only(bottom: 24),
            itemCount: value.length,
            itemBuilder: (_, i) {
              final r = value[i];
              final day = _day(r.startedAt);
              final showHeader = i == 0 || _day(value[i - 1].startedAt) != day;
              final time =
                  '${r.startedAt.hour.toString().padLeft(2, '0')}:${r.startedAt.minute.toString().padLeft(2, '0')}';
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (showHeader)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                      child: Text(day, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    ),
                  TrackTile(
                    track: r.track,
                    subtitle: '${r.track.artist} · $time${r.counted ? '' : ' · saltada'}',
                    onTap: () => playCollection(ref, [r.track]),
                  ),
                ],
              );
            },
          ),
        AsyncError(:final error) => Center(child: Text('$error', style: const TextStyle(color: AppColors.danger))),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}
