import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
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
import 'package:itv/pages/user/info/user_info.dart';
import 'package:itv/pages/user/code/user_code.dart';
import 'package:itv/pages/user/setting/user_setting.dart';
import 'package:itv/pages/chat/chat_page.dart';
import 'package:get/get.dart'; // 引入 GetX
import 'package:itv/global/global.dart';
import './watch_router.dart';
import 'package:itv/pages/code/scanner_page.dart';





// GoRouter configuration
final WatchRouterObserver routeObserver = WatchRouterObserver();



final RouteList = [
  GetPage(
    name: '/',
    page: () => const HomePage(),
  ),
  GetPage(
    name: '/login', // Opt
    page: () => LoginPage(),
  ),
  GetPage(
    name: '/appshop',
    page: () => AppshopPage(),
  ),
  GetPage(
    name: '/webapp/:id',
    page: () => Webapp(id: 1),
  ),
  GetPage(name: '/browser', page: () => const BrowserPage()),
  GetPage(name: '/wechat', page: () => const WeChat()),
  GetPage(name: '/side/item', page: () => SideItem()),
  GetPage(name: '/waterfall', page: () => const Waterfall()),
  GetPage(name: '/loading', page: () => const LoadingPage()),
  GetPage(name: '/settings', page: () => const SettingsPage()),
  GetPage(name: '/profile', page: () => const ProfilePage()),
  // 数据库路由
  GetPage(name: '/sql', page: () => const SqlPage()),
  GetPage(name: '/sql/create/user', page: () => const CreateUserPage()),
  GetPage(
    name: '/user/info',
    page: () => const UserInfo(),
  ),
  GetPage(
    // Optional, add name to your routes. Allows you navigate by name instead of path
    name: '/user/code',
    page: () => const UserCode(),
  ),
  GetPage(
    name: '/user/setting',
    page: () => const UserSetting(),
  ),
  GetPage(
    name: '/scanner',
    page: () => const ScannerPage(),
    transition: Transition.zoom,
  ),
  // 聊天对话页面：arguments 需要传 { userId, userName, userCode }
  GetPage(
    name: '/chat',
    page: () => const ChatPage(),
    transition: Transition.rightToLeft,
  ),
];
