import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../features/home/home_screen.dart';
import '../features/now_playing/now_playing_screen.dart';
import '../features/search/search_screen.dart';
import '../features/settings/about_screen.dart';
import '../features/settings/battery_guide_screen.dart';
import '../features/settings/settings_screen.dart';
import 'shell.dart';
import 'theme.dart';

final _rootKey = GlobalKey<NavigatorState>();

final appRouter = GoRouter(
  navigatorKey: _rootKey,
  initialLocation: '/',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => AppShell(shell: shell),
      branches: [
        StatefulShellBranch(routes: [GoRoute(path: '/', builder: (_, _) => const HomeScreen())]),
        StatefulShellBranch(routes: [
          GoRoute(
            path: '/buscar',
            builder: (_, state) => SearchScreen(query: state.uri.queryParameters['q']),
          ),
        ]),
        StatefulShellBranch(routes: [GoRoute(path: '/biblioteca', builder: (_, _) => const _LibraryPlaceholder())]),
        StatefulShellBranch(routes: [
          GoRoute(
            path: '/ajustes',
            builder: (_, _) => const SettingsScreen(),
            routes: [
              GoRoute(path: 'bateria', builder: (_, _) => const BatteryGuideScreen()),
              GoRoute(path: 'acerca', builder: (_, _) => const AboutScreen()),
            ],
          ),
        ]),
      ],
    ),
    GoRoute(
      path: '/reproduciendo',
      parentNavigatorKey: _rootKey,
      pageBuilder: (_, state) => CustomTransitionPage(
        key: state.pageKey,
        child: const NowPlayingScreen(),
        transitionDuration: const Duration(milliseconds: 280),
        reverseTransitionDuration: AppMotion.normal,
        transitionsBuilder: (_, animation, _, child) => SlideTransition(
          position: Tween(begin: const Offset(0, 1), end: Offset.zero)
              .animate(CurvedAnimation(parent: animation, curve: AppMotion.curve)),
          child: child,
        ),
      ),
    ),
  ],
);

/// La biblioteca llega en la F2.
class _LibraryPlaceholder extends StatelessWidget {
  const _LibraryPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tu biblioteca')),
      body: const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.library, size: 40, color: AppColors.textFaint),
              SizedBox(height: 14),
              Text('Muy pronto', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              SizedBox(height: 6),
              Text(
                'Tu música del celular, listas, favoritas e historial llegan en la próxima versión.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textDim),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
