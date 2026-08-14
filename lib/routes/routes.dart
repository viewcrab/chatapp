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
import 'package:itv/pages/webapp/micro_app_host.dart';
import 'package:itv/pages/webapp/micro_app_manager.dart';
import 'package:itv/pages/login/login_page.dart';
import 'package:itv/pages/login/login_controller.dart';
import 'package:itv/pages/appshop/appshop_page.dart';
import 'package:itv/pages/home/components/my_app_controller.dart';
import 'package:itv/pages/user/info/user_info.dart';
import 'package:itv/pages/user/code/user_code.dart';
import 'package:itv/pages/user/setting/user_setting.dart';
import 'package:itv/pages/chat/chat_page.dart';
import 'package:itv/pages/chat/group_create_page.dart';
import 'package:itv/pages/ai_chat/ai_chat_page.dart';
import 'package:itv/pages/call/call_page.dart';
import 'package:itv/pages/call/call_controller.dart';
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
    binding: BindingsBuilder(() {
      // 避免重复创建：若已注册则复用。重复 Get.put 会替换旧实例并触发
      // 旧实例的 onClose → dispose TextEditingController，若此时旧页面
      // 仍在 widget tree 中（路由过渡），会报 "TextEditingController
      // was used after being disposed" 及 GlobalKey 复用错误。
      if (!Get.isRegistered<LoginController>()) {
        Get.put(LoginController(), permanent: false);
      }
    }),
  ),
  GetPage(
    name: '/appshop',
    page: () => const AppshopPage(),
    binding: BindingsBuilder(() {
      // 与 home tab 的 MyAppView 共享同一个 MyAppController，
      // 这样 appshop 的加减号操作会实时反映到 home tab 的 MyAppView。
      // permanent: true 避免退出 /appshop 路由时 dispose controller，
      // 保证 home tab 仍能正常使用。
      if (!Get.isRegistered<MyAppController>()) {
        Get.put(MyAppController(), permanent: true);
      }
      // controller 是共享单例，onInit 只在首次创建时触发一次。
      // 从 home tab 进入 appshop 时 controller 已存在，onInit 不会重触发，
      // 所以在 binding（进入路由时执行）里主动刷新全部应用列表，
      // 延迟到下一帧执行，避免在 build 阶段修改 Rx 触发 "setState during build"。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (Get.isRegistered<MyAppController>()) {
          Get.find<MyAppController>().loadAllApps();
        }
      });
    }),
  ),
  GetPage(
    name: '/webapp',
    page: () => const MicroAppHost(),
    binding: BindingsBuilder(() {
      // 非永久：与 host 路由同生命周期，host pop 时 onClose → closeAll
      // isRegistered 守卫：防止重复 put 触发旧实例 onClose 误销毁
      if (!Get.isRegistered<MicroAppManager>()) {
        Get.put(MicroAppManager(), permanent: false);
      }
    }),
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
  //              群聊传 { groupId, groupName }
  GetPage(
    name: '/chat',
    page: () => const ChatPage(),
    transition: Transition.rightToLeft,
  ),
  // 发起群聊页面
  GetPage(
    name: '/group-create',
    page: () => const GroupCreatePage(),
    transition: Transition.rightToLeft,
  ),
  // AI 助手对话页面
  GetPage(
    name: '/ai-chat',
    page: () => const AiChatPage(),
    transition: Transition.rightToLeft,
  ),
  // 通话页面：arguments 由发起方传入 { receiverId, receiverName, callType, direction:'outgoing' }
  //                由来电监听传入 { from, fromName, callType, direction:'incoming' }
  GetPage(
    name: '/call',
    page: () => const CallPage(),
    transition: Transition.fadeIn,
    binding: BindingsBuilder(() {
      // 防止重复 put 触发旧实例 onClose 误销毁（与 /login 同模式）
      if (!Get.isRegistered<CallController>()) {
        Get.put(CallController(), permanent: false);
      }
    }),
  ),
];
