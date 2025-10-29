class PageRestart {
  // 单例实例
  static final PageRestart _instance = PageRestart._internal();

  // 工厂构造函数
  factory PageRestart() => _instance;

  // 私有构造函数
  PageRestart._internal();
  // 全局数据
  bool myApp = false;

  void updateMyApp(bool value) {
    myApp = value;
  }
}

/**
 * AppData().userName;
    AppData().updateUser("New User");
 */