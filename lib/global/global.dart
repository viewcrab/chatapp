import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:itv/http/http.dart';

/// App 启动时鉴权结果
enum BootAuthResult {
  authenticated, // token 有效，或刷新成功
  needLogin,     // 无 token / refresh 失败，需要登录
}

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
    await prefs.setString('refreshToken', refreshToken);
  }

  void updateUserName(String value) {
    final prefs = _prefs!;
    prefs.setString('userName', value);
    userName = value;

  }

  void updateToken(String value) {
    final prefs = _prefs!;
    prefs.setString('token', value);
    token = value;
  }

  void updateUserCode(String value) {
    final prefs = _prefs!;
    prefs.setString('userCode', value);
    userCode = value;
  }

  void updateParkCode (String value) {
    final prefs = _prefs!;
    prefs.setString('parkCode', value);
    parkCode = value;
  }

  void updateOrgId (String value) {
    final prefs = _prefs!;
    prefs.setString('orgId', value);
    orgId = value;
  }
  void updateOrgName(String value) {
    final prefs = _prefs!;
    prefs.setString('orgName', value);
    orgName = value;
  }
  void updateUserId(String value) {
    final prefs = _prefs!;
    prefs.setString('userId', value);
    userId = value;
  }
  void updateRefreshToken(String value) {
    final prefs = _prefs!;
    prefs.setString('refreshToken', value);
    refreshToken = value;
  }
}

