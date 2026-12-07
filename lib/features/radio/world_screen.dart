import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../data/radio/radio_station.dart';
import '../../data/radio/world.dart';
import '../../player/player_providers.dart';
import 'radio_screen.dart';

String _plain(String s) => s
    .toLowerCase()
    .replaceAll(RegExp('[áàä]'), 'a')
    .replaceAll(RegExp('[éèë]'), 'e')
    .replaceAll(RegExp('[íìï]'), 'i')
    .replaceAll(RegExp('[óòö]'), 'o')
    .replaceAll(RegExp('[úùü]'), 'u')
    .replaceAll('ñ', 'n');

String _count(int n) => n == 1 ? '1 emisora' : '${_thousands(n)} emisoras';
String _thousands(int n) => n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => '.');

/// "Sorpréndeme": una emisora al azar de cualquier país. Si no suena se pasa
/// sola a otra (ver DrAudioHandler.playRadio con skipBroken).
Future<void> surpriseMe(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final list = await ref.read(radioBrowserProvider).random();
    if (list.isEmpty) throw Exception('sin emisoras');
    await ref.read(audioHandlerProvider).playRadio(list, 0, skipBroken: true);
  } catch (_) {
    messenger.showSnackBar(const SnackBar(content: Text('No se pudo buscar emisoras. Revisa tu conexión.')));
  }
}

/// Botón "Sorpréndeme" que muestra que está buscando.
class SurpriseButton extends ConsumerStatefulWidget {
  const SurpriseButton({super.key, this.compact = false});
  final bool compact;

  @override
  ConsumerState<SurpriseButton> createState() => _SurpriseButtonState();
}

class _SurpriseButtonState extends ConsumerState<SurpriseButton> {
  bool _busy = false;

  Future<void> _go() async {
    if (_busy) return;
    setState(() => _busy = true);
    await surpriseMe(context, ref);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final icon = _busy
        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
        : const Icon(LucideIcons.shuffle, size: 18);
    if (widget.compact) {
      return IconButton(tooltip: 'Sorpréndeme', onPressed: _go, icon: icon);
    }
    return _BigButton(
      icon: icon,
      title: 'Sorpréndeme',
      subtitle: 'Emisora al azar',
      onTap: _go,
    );
  }
}

/// Tarjeta "Explorar el mundo".
class ExploreButton extends StatelessWidget {
  const ExploreButton({super.key});

  @override
  Widget build(BuildContext context) => _BigButton(
        icon: const Icon(LucideIcons.globe, size: 18),
        title: 'Explorar el mundo',
        subtitle: 'Radios por país',
        onTap: () => context.push('/radio/mundo'),
      );
}

class _BigButton extends StatelessWidget {
  const _BigButton({required this.icon, required this.title, required this.subtitle, required this.onTap});
  final Widget icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.surface2,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: AppColors.accentSoft, shape: BoxShape.circle),
                  child: IconTheme(data: const IconThemeData(color: AppColors.accent), child: icon),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                      Text(subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: AppColors.textDim, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

/// Explorar el mundo: países con bandera y número de emisoras, por continente.
class WorldScreen extends ConsumerStatefulWidget {
  const WorldScreen({super.key});

  @override
  ConsumerState<WorldScreen> createState() => _WorldScreenState();
}

class _WorldScreenState extends ConsumerState<WorldScreen> {
  String _filter = '';
  String? _continent; // null = todos

  @override
  Widget build(BuildContext context) {
    final countries = ref.watch(radioCountriesProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Explorar el mundo'),
        actions: const [SurpriseButton(compact: true), SizedBox(width: 4)],
      ),
      body: countries.when(
        loading: () => const Center(child: CircularProgressIndicator(color: AppColors.accent)),
        error: (_, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons.wifiOff, color: AppColors.textFaint, size: 32),
              const SizedBox(height: 8),
              const Text('No se pudo cargar la lista de países.', style: TextStyle(color: AppColors.textDim)),
              TextButton(onPressed: () => ref.invalidate(radioCountriesProvider), child: const Text('Reintentar')),
            ],
          ),
        ),
        data: _content,
      ),
    );
  }

  Widget _content(List<RadioCountry> all) {
    final groups = <String, List<RadioCountry>>{};
    for (final c in all) {
      (groups[c.continent] ??= []).add(c);
    }
    final order = [...continents, 'Otros'].where(groups.containsKey).toList();
    final total = all.fold<int>(0, (a, c) => a + c.stations);

    final children = <Widget>[];
    if (_filter.isNotEmpty) {
      final found = all.where((c) => _plain(c.name).contains(_filter) || c.code.toLowerCase() == _filter).toList();
      if (found.isEmpty) {
        children.add(const Padding(
          padding: EdgeInsets.all(24),
          child: Text('Ningún país coincide.', style: TextStyle(color: AppColors.textDim)),
        ));
      }
      children.addAll(found.map((c) => _CountryTile(country: c, showContinent: true)));
    } else {
      for (final name in order) {
        if (_continent != null && _continent != name) continue;
        final list = groups[name]!;
        final stations = list.fold<int>(0, (a, c) => a + c.stations);
        children.add(Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(child: Text(name, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700))),
              Text('${list.length} países · ${_count(stations)}',
                  style: const TextStyle(color: AppColors.textFaint, fontSize: 12)),
            ],
          ),
        ));
        children.addAll(list.map((c) => _CountryTile(country: c)));
      }
    }

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: TextField(
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Buscar país (${all.length} países, ${_count(total)})',
                prefixIcon: const Icon(LucideIcons.search, size: 20),
              ),
              onChanged: (v) => setState(() => _filter = _plain(v.trim())),
            ),
          ),
        ),
        if (_filter.isEmpty)
          SliverToBoxAdapter(
            child: SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                children: [
                  for (final name in [null, ...order])
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ChoiceChip(
                        label: Text(name ?? 'Todos'),
                        selected: _continent == name,
                        onSelected: (_) => setState(() => _continent = name),
                      ),
                    ),
                ],
              ),
            ),
          ),
        SliverList.list(children: children),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }
}

class _CountryTile extends ConsumerWidget {
  const _CountryTile({required this.country, this.showContinent = false});
  final RadioCountry country;
  final bool showContinent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = country;
    final mine = ref.watch(radioCountryProvider) == c.code;
    return ListTile(
      leading: Text(flagOf(c.code), style: const TextStyle(fontSize: 28)),
      title: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [_count(c.stations), if (showContinent) c.continent, if (mine) 'Tu país'].join(' · '),
        style: const TextStyle(color: AppColors.textDim, fontSize: 13),
      ),
      trailing: const Icon(LucideIcons.chevronRight, size: 18, color: AppColors.textFaint),
      onTap: () => context.push('/radio/mundo/${c.code}'),
    );
  }
}

/// Emisoras más escuchadas de un país (sin cambiar "tu país").
class CountryStationsScreen extends ConsumerWidget {
  const CountryStationsScreen({super.key, required this.code});
  final String code;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final top = ref.watch(radioTopProvider(code));
    final mine = ref.watch(radioCountryProvider) == code;
    final name = countryName(code, code);
    return Scaffold(
      appBar: AppBar(
        title: Text('${flagOf(code)}  $name'),
        actions: [
          if (!mine)
            IconButton(
              tooltip: 'Usar como mi país',
              icon: const Icon(LucideIcons.mapPin),
              onPressed: () {
                ref.read(radioCountryProvider.notifier).set(code);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('$name es ahora tu país en Radio.'), duration: const Duration(seconds: 2)),
                );
              },
            ),
        ],
      ),
      body: top.when(
        loading: () => const Center(child: CircularProgressIndicator(color: AppColors.accent)),
        error: (_, _) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(radioTopProvider(code)),
            child: const Text('No se pudo cargar. Reintentar'),
          ),
        ),
        data: (list) => list.isEmpty
            ? const Center(child: Text('No hay emisoras de este país.', style: TextStyle(color: AppColors.textDim)))
            : ListView.builder(
                padding: const EdgeInsets.only(top: 4, bottom: 24),
                itemCount: list.length + 1,
                itemBuilder: (_, i) => i == 0
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                        child: Text('Las más escuchadas de $name (${list.length})',
                            style: const TextStyle(color: AppColors.textDim)),
                      )
                    : StationTile(stations: list, index: i - 1, showCountry: false),
              ),
      ),
    );
  }
}
