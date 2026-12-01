import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'screens/home_screen.dart';
import 'screens/journal_editor_screen.dart';
import 'screens/journal_list_screen.dart';
import 'screens/mood_screen.dart';
import 'screens/resources_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/sign_in_screen.dart';
import 'screens/trends_screen.dart';
import 'services/app_services.dart';
import 'services/auth_service.dart';
import 'services/remote_config_service.dart';

final scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

class MentalZenApp extends StatefulWidget {
  const MentalZenApp({super.key});
  @override
  State<MentalZenApp> createState() => _MentalZenAppState();
}

class _MentalZenAppState extends State<MentalZenApp> {
  late final GoRouter _router;
  final _subs = <StreamSubscription>[];

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthService>();
    final services = context.read<AppServices>();
    _router = buildRouter(auth);

    // Deep links from tapped notifications.
    _subs.add(services.notifications.routeRequests.listen((route) {
      if (auth.signedIn) _router.go(route);
    }));
    // Foreground push: show an in-app banner instead of a system notification.
    _subs.add(services.notifications.foregroundMessages.listen((m) {
      final route = m.data['route'] as String?;
      scaffoldMessengerKey.currentState?.showSnackBar(SnackBar(
        content: Text(m.notification?.body ?? m.notification?.title ?? 'New message'),
        action: route == null ? null : SnackBarAction(label: 'Open', onPressed: () => _router.go(route)),
      ));
    }));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final winter = context.watch<RemoteConfigService>().seasonalTheme == 'winter';
    final seed = winter ? const Color(0xFF3B6EA8) : const Color(0xFF5B8C7A);
    ThemeData theme(Brightness b) => ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: b),
          useMaterial3: true,
        );
    return MaterialApp.router(
      title: winter ? 'Mental Zen ❄' : 'Mental Zen',
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      routerConfig: _router,
      scaffoldMessengerKey: scaffoldMessengerKey,
      debugShowCheckedModeBanner: false,
    );
  }
}

GoRouter buildRouter(AuthService auth) => GoRouter(
      initialLocation: '/',
      refreshListenable: auth,
      redirect: (context, state) {
        if (!auth.ready) return state.matchedLocation == '/loading' ? null : '/loading';
        final atSignIn = state.matchedLocation == '/sign-in';
        if (!auth.signedIn) return atSignIn ? null : '/sign-in';
        if (atSignIn || state.matchedLocation == '/loading') return '/';
        return null;
      },
      routes: [
        GoRoute(path: '/loading', builder: (_, _) => const Scaffold(body: Center(child: CircularProgressIndicator()))),
        GoRoute(path: '/sign-in', builder: (_, _) => const SignInScreen()),
        GoRoute(path: '/mood', builder: (_, _) => const MoodScreen()),
        GoRoute(
          path: '/journal/:id',
          builder: (_, s) => JournalEditorScreen(entryId: s.pathParameters['id']!, prompt: s.extra as String?),
        ),
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) => _Shell(shell: shell),
          branches: [
            StatefulShellBranch(routes: [GoRoute(path: '/', builder: (_, _) => const HomeScreen())]),
            StatefulShellBranch(routes: [GoRoute(path: '/journal', builder: (_, _) => const JournalListScreen())]),
            StatefulShellBranch(routes: [GoRoute(path: '/trends', builder: (_, _) => const TrendsScreen())]),
            StatefulShellBranch(routes: [GoRoute(path: '/resources', builder: (_, _) => const ResourcesScreen())]),
            StatefulShellBranch(routes: [GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen())]),
          ],
        ),
      ],
    );

class _Shell extends StatelessWidget {
  const _Shell({required this.shell});
  final StatefulNavigationShell shell;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: shell,
        bottomNavigationBar: NavigationBar(
          selectedIndex: shell.currentIndex,
          onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.spa_outlined), label: 'Today'),
            NavigationDestination(icon: Icon(Icons.book_outlined), label: 'Journal'),
            NavigationDestination(icon: Icon(Icons.insights_outlined), label: 'Trends'),
            NavigationDestination(icon: Icon(Icons.support_outlined), label: 'Resources'),
            NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'Settings'),
          ],
        ),
      );
}
