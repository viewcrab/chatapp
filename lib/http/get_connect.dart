import 'package:get/get.dart';
import 'package:get/get_connect/connect.dart';
import 'package:get/get_core/src/get_main.dart';


class TokenManager {
  static final GetStorage _storage = GetStorage();
  static const String _tokenKey = 'access_token';

  // 保存 Token
  static void saveToken(String token) {
    _storage.write(_tokenKey, token);
  }

  // 获取 Token
  static String? getToken() {
    return _storage.read<String>(_tokenKey);
  }

  // 清除 Token
  static void clearToken() {
    _storage.remove(_tokenKey);
  }

  // 检查是否已登录
  static bool isLoggedIn() {
    final token = getToken();
    return token != null && token.isNotEmpty;
  }
}

class ApiService extends GetConnect {
  @override
  void onInit() {
    super.onInit();
    this.baseUrl = 'https://api.example.com';;
    this.timeout = Duration(seconds: 30);
    
    // ----- 请求拦截器 -----
    httpClient.addRequestModifier<dynamic>((request) {
      // 1. 添加 Token
      final token = TokenManager.getToken();
      if (token != null) {
        request.headers['Authorization'] = 'Bearer $token';
      }
      
      // 2. 添加设备信息等公共参数
      request.headers['App-Version'] = '1.0.0';
      request.headers['Platform'] = 'iOS';
      
      // 3. 记录请求开始时间（用于性能监控）
      request.headers['X-Request-Start-Time'] = DateTime.now().millisecondsSinceEpoch.toString();
      
      print('📤 请求: ${request.method} ${request.url}');
      return request;
    });
    
    // ----- 响应拦截器 -----
    httpClient.addResponseModifier((request, response) {
      print('📥 响应: ${response.statusCode} ${request.url}');
      
      // 处理 401 未授权
      if (response.statusCode == 401) {
        // 触发 Token 刷新逻辑或跳转登录
        _handleUnauthorized();
        return response;
      }
      
      // 处理 500 服务器错误
      if (response.statusCode >= 500) {
        Get.snackbar('服务器错误', '请稍后重试');
        return response;
      }
      
      return response;
    });
    
    // ----- 错误拦截器（可选）-----
    httpClient.addErrorInterceptor((error) {
      print('❌ 网络错误: $error');
      // 统一处理网络超时、无网络等情况
      Get.snackbar('网络异常', '请检查网络连接');
      return error;
    });
  }
  
  void _handleUnauthorized() {
    // 清空 Token 并跳转到登录页
    TokenManager.clearToken();
    Get.offAllNamed('/login');
  }
}