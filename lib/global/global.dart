import 'package:shared_preferences/shared_preferences.dart';
class Global {
  // 单例实例
  static final Global _instance = Global._internal();
  static Global get instance => _instance;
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
  String refreshToken = '';

  static SharedPreferences? _prefs;



  // 初始化时加载本地数据
  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    await instance._loadFromStorage();
  }

  // 从本地存储加载数据到内存
  Future<void> _loadFromStorage() async {
    if (_prefs == null) return;

    userName = _prefs!.getString('userName') ?? '';
    themeMode = _prefs!.getInt('themeMode') ?? 0;
    token = _prefs!.getString('token') ?? '';
    userCode = _prefs!.getString('userCode') ?? '';
    parkCode = _prefs!.getString('parkCode') ?? '';
    orgId = _prefs!.getString('orgId') ?? '';
    orgName = _prefs!.getString('orgName') ?? '';
    userId = _prefs!.getString('userId') ?? '';
    refreshToken = _prefs!.getString('refreshToken') ?? '';
  }

  Future<void> updateUserInfo({
    required String userName,
    required String token,
    required String userCode,
    required String refreshToken,
    String parkCode = '',
    String orgId = '',
    String orgName = '',
    String userId = '',
    List<Map<String, dynamic>> parkList = const [],
  }) async {
    this.userName = userName;
    this.token = token;
    this.userCode = userCode;
    this.parkCode = parkCode;
    this.orgId = orgId;
    this.orgName = orgName;
    this.userId = userId;
    this.refreshToken = refreshToken;

    // 批量写入本地存储
    final prefs = _prefs!;
    await prefs.setString('userName', userName);
    await prefs.setString('token', token);
    await prefs.setString('userCode', userCode);
    await prefs.setString('parkCode', parkCode);
    await prefs.setString('orgId', orgId);
    await prefs.setString('orgName', orgName);
    await prefs.setString('userId', userId);
    await prefs.setString('refreshToken', parkList.toString());
  }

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

