import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:itv/pages/home/home_page.dart';
import 'package:itv/pages/settings_page.dart';
import 'package:itv/pages/profile_page.dart';
import 'package:itv/pages/index_page.dart';
import 'package:itv/pages/browser/browser_page.dart';
import 'package:itv/pages/waterfall/waterfall_page.dart';
import 'package:itv/pages/loading/loading_page.dart';
import 'package:itv/pages/side_item/side_item.dart';
import 'package:itv/pages/wechat/wechat_page.dart';
import 'package:itv/pages/sql/sql_page.dart';
import 'package:itv/pages/sql/createUser/createUser_page.dart';
import 'package:itv/pages/webapp/webapp.dart';
import 'package:itv/pages/login/login_page.dart';
import 'package:itv/pages/appshop/appshop_page.dart';

// GoRouter configuration
final RouteObserver<ModalRoute<void>> routeObserver = RouteObserver<ModalRoute<void>>();


final RouteList = GoRouter(
  initialLocation: '/',
  observers: [routeObserver],
  routes: [
    GoRoute(
      name: 'index', // Optional, add name to your routes. Allows you navigate by name instead of path
      path: '/',
      builder: (context, state) => const IndexPage(),
      redirect: (context, state) => '/login',
    ),
    GoRoute(
      name: 'home', // Optional, add name to your routes. Allows you navigate by name instead of path
      path: '/home',
      builder: (context, state) => const HomePage(),
      // redirect: (context, state) => '/appshop',
    ),
    GoRoute(
      name: 'appshop', // Optional, add name to your routes. Allows you navigate by name instead of path
      path: '/appshop',
      builder: (context, state) => AppshopPage(),
    ),
    GoRoute(
      name: 'webapp', // Optional, add name to your routes. Allows you navigate by name instead of path
      path: '/webapp/:id',
      builder: (context, state) {
        // final params = state.extra as Map<String, dynamic>;
        final id = state.pathParameters['id'];
        if(id == null) {
           return const HomePage();
        }
        return Webapp(id: int.parse(id));
      },
    ),
    GoRoute(
      name: 'login', // Optional, add name to your routes. Allows you navigate by name instead of path
      path: '/login',
      builder: (context, state) {
        // final params = state.extra as Map<String, dynamic>;
        return LoginPage();
      },
    ),
    GoRoute(
      name: 'browser', // Optional, add name to your routes. Allows you navigate by name instead of path
      path: '/browser',
      builder: (context, state) => const BrowserPage(),
    ),
    GoRoute(
      name: 'wechat', // Optional, add name to your routes. Allows you navigate by name instead of path
      path: '/wechat',
      builder: (context, state) => const WeChat(),
    ),
    GoRoute(
      name: 'sideItem', // Optional, add name to your routes. Allows you navigate by name instead of path
      path: '/side/item',
      builder: (context, state) => SideItem(),
    ),
    GoRoute(
      name: 'waterfall', // Optional, add name to your routes. Allows you navigate by name instead of path
      path: '/waterfall',
      builder: (context, state) => const Waterfall(),
    ),
    GoRoute(
      name: 'loading', // Optional, add name to your routes. Allows you navigate by name instead of path
      path: '/loading',
      builder: (context, state) => const LoadingPage(),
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
    // 数据库路由
    GoRoute(
      name: 'sql', // Optional, add name to your routes. Allows you navigate by name instead of path
      path: '/sql',
      builder: (context, state) => const SqlPage(),
    ),
    GoRoute(
      name: 'createUser', // Optional, add name to your routes. Allows you navigate by name instead of path
      path: '/sql/create/user',
      builder: (context, state) => const CreateUserPage(),
    ),
  ],
);
