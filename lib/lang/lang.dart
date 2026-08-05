import 'package:get/get.dart';

class Lang extends Translations {
  @override
  Map<String, Map<String, String>> get keys => {
    'en': { // 英语
      'hello': 'Hello',
      'welcome': 'Welcome to the app',
      'change_lang': 'Change Language',
      'home': 'Home',
      'message': 'Message',
      'contacts': 'Contacts',
      'user': 'User',
      'my': 'My',
      'myapp': 'App',
      'setting': 'Setting',
    },
    'zh': { // 简体中文
      'hello': '你好',
      'welcome': '欢迎使用应用',
      'change_lang': '切换语言',
      'home': '首页',
      'message': '消息',
      'contacts': '通讯录',
      'user': '帐户',
      'my': '我的',
      'myapp': '我的应用',
      'setting': '设置',
    },
    'ja': { // 日语
      'hello': 'こんにちは',
      'welcome': 'アプリへようこそ',
      'change_lang': '言語を変更',
      'home': 'ホーム',
      'message': '消息2',
      'contacts': '連絡先',
      'userCode': '帐户',
      'my': '我的2',
      'myapp': 'App',
      'setting': '设置'
    },
  };
}