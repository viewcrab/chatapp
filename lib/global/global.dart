class Global {
  // 单例实例
  static final Global _instance = Global._internal();

  // 工厂构造函数
  factory Global() => _instance;

  // 私有构造函数
  Global._internal();

  // 全局数据
  String userName = '';
  int themeMode = 0;
  String token = '';
  String userCode = '';
  String parkCode = '';
  String orgId = '';
  String orgName = '';
  String userId = '';

  List<Map<String, dynamic>> parkList = [];


  void updateUserName(String value) {
    userName = value;
  }
  // 数据操作方法
  void updateUser(String name) {
    userName = name;
    // 可以在这里添加通知监听者的逻辑
  }

  void updateToken(String value) {
    token = value;
  }

  void updateUserCode(String value) {
    userCode = value;
  }

  void updateParkCode (String value) {
    parkCode = value;
  }

  void updateParkList(List<Map<String, dynamic>> value) {
    parkList = value;
  }
  void updateOrgId (String value) {
    orgId = value;
  }
  void updateOrgName(String value) {
    orgName = value;
  }
  void updateUserId(String value) {
    userId = value;
  }
}

/**
 * AppData().userName;
    AppData().updateUser("New User");
 */