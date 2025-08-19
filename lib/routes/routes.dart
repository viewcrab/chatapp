import 'package:go_router/go_router.dart';
import '../pages/home/home_page.dart';
import '../pages/settings_page.dart';
import '../pages/profile_page.dart';
import '../pages/index_page.dart';
import '../pages/browser/browser_page.dart';
import '../pages/waterfall/waterfall_page.dart';
import '../pages/loading/loading_page.dart';
import '../pages/side_item/side_item.dart';
import '../pages/wechat/wechat_page.dart';
import '../pages/sql/sql_page.dart';

// GoRouter configuration
final RouteList = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(
      name:
          'index', // Optional, add name to your routes. Allows you navigate by name instead of path
      path: '/',
      builder: (context, state) => const IndexPage(),
    ),
    GoRoute(
      name:
          'browser', // Optional, add name to your routes. Allows you navigate by name instead of path
      path: '/browser',
      builder: (context, state) => const BrowserPage(),
    ),
    GoRoute(
      name:
          'wechat', // Optional, add name to your routes. Allows you navigate by name instead of path
      path: '/wechat',
      builder: (context, state) => const WeChat(),
    ),
    GoRoute(
      name:
          'sql', // Optional, add name to your routes. Allows you navigate by name instead of path
      path: '/sql',
      builder: (context, state) => const SqlPage(),
    ),
    GoRoute(
      name:
          'sideItem', // Optional, add name to your routes. Allows you navigate by name instead of path
      path: '/side/item',
      builder: (context, state) => SideItem(),
    ),
    GoRoute(
      name:
          'waterfall', // Optional, add name to your routes. Allows you navigate by name instead of path
      path: '/waterfall',
      builder: (context, state) => const Waterfall(),
    ),
    GoRoute(
      name:
          'loading', // Optional, add name to your routes. Allows you navigate by name instead of path
      path: '/loading',
      builder: (context, state) => const LoadingPage(),
    ),
    GoRoute(
      name:
          'home', // Optional, add name to your routes. Allows you navigate by name instead of path
      path: '/home',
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
