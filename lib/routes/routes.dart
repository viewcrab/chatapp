import 'package:go_router/go_router.dart';
import '../pages/home/home_page.dart';
import '../pages/settings_page.dart';
import '../pages/profile_page.dart';

// GoRouter configuration
final RouteList = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(
      name:
          'home', // Optional, add name to your routes. Allows you navigate by name instead of path
      path: '/',
      builder: (context, state) => const HomePage(),
    ),
    GoRoute(
      name: 'settings',
      path: '/settings',
      builder: (context, state) => const SettingsPage(),
    ),
    GoRoute(
      name: 'profile',
      path: '/profile',
      builder: (context, state) => const ProfilePage(),
    ),
  ],
);
