import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/home/home_screen.dart';
import '../features/library/collection_screens.dart';
import '../features/library/downloads_screen.dart';
import '../features/library/history_screen.dart';
import '../features/library/library_screen.dart';
import '../features/library/phone_music_screen.dart';
import '../features/library/playlist_screen.dart';
import '../features/lyrics/karaoke_screen.dart';
import '../features/lyrics/lyrics_screen.dart';
import '../features/now_playing/now_playing_screen.dart';
import '../features/radio/radio_screen.dart';
import '../features/radio/world_screen.dart';
import '../features/search/search_screen.dart';
import '../features/settings/about_screen.dart';
import '../features/settings/battery_guide_screen.dart';
import '../features/settings/settings_screen.dart';
import 'shell.dart';
import 'theme.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

final appRouter = GoRouter(
  navigatorKey: rootNavigatorKey,
  initialLocation: '/',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => AppShell(shell: shell),
      branches: [
        StatefulShellBranch(routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const HomeScreen(),
            routes: [
              GoRoute(path: 'mix/:id', builder: (_, s) => MixScreen(id: s.pathParameters['id']!)),
            ],
          ),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(
            path: '/buscar',
            builder: (_, state) => SearchScreen(query: state.uri.queryParameters['q']),
          ),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(
            path: '/radio',
            builder: (_, _) => const RadioScreen(),
            routes: [
              GoRoute(
                path: 'mundo',
                builder: (_, _) => const WorldScreen(),
                routes: [
                  GoRoute(path: ':code', builder: (_, s) => CountryStationsScreen(code: s.pathParameters['code']!)),
                ],
              ),
            ],
          ),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(
            path: '/biblioteca',
            builder: (_, _) => const LibraryScreen(),
            routes: [
              GoRoute(path: 'megusta', builder: (_, _) => const LikedScreen()),
              GoRoute(path: 'descargas', builder: (_, _) => const DownloadsScreen()),
              GoRoute(path: 'celular', builder: (_, _) => const PhoneMusicScreen()),
              GoRoute(path: 'historial', builder: (_, _) => const HistoryScreen()),
              GoRoute(path: 'lista/:id', builder: (_, s) => PlaylistScreen(id: int.parse(s.pathParameters['id']!))),
              GoRoute(
                path: 'artistas',
                builder: (_, _) => const GroupsScreen(kind: 'artistas'),
                routes: [GoRoute(path: ':name', builder: (_, s) => ArtistScreen(name: s.pathParameters['name']!))],
              ),
              GoRoute(
                path: 'albumes',
                builder: (_, _) => const GroupsScreen(kind: 'albumes'),
                routes: [GoRoute(path: ':name', builder: (_, s) => AlbumScreen(name: s.pathParameters['name']!))],
              ),
              GoRoute(
                path: 'generos',
                builder: (_, _) => const GroupsScreen(kind: 'generos'),
                routes: [GoRoute(path: ':name', builder: (_, s) => GenreScreen(name: s.pathParameters['name']!))],
              ),
            ],
          ),
        ]),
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
      path: '/letra',
      parentNavigatorKey: rootNavigatorKey,
      builder: (_, _) => const LyricsScreen(),
    ),
    GoRoute(
      path: '/karaoke',
      parentNavigatorKey: rootNavigatorKey,
      pageBuilder: (_, state) => CustomTransitionPage(
        key: state.pageKey,
        child: const KaraokeScreen(),
        transitionsBuilder: (_, animation, _, child) => FadeTransition(opacity: animation, child: child),
      ),
    ),
    GoRoute(
      path: '/reproduciendo',
      parentNavigatorKey: rootNavigatorKey,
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
