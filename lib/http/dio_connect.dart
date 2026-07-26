import 'package:dio/dio.dart';

class TokenInterceptor extends Interceptor {
  // 防止同时刷新多次的锁
  bool _isRefreshing = false;
  // 存储等待重试的请求队列
  final List<RequestOptions> _retryQueue = [];

  @override
  void onError(DioError err, ErrorInterceptorHandler handler) async {
    // 1. 判断是否是 Token 过期 (假设后端 401 表示未授权)
    if (err.response?.statusCode == 401) {
      // 拿不到 requestOptions 说明是空指针，直接放行给用户报错
      final options = err.requestOptions;
      if (options.path.contains('/refresh')) {
        // 如果刷新 Token 的接口本身都 401 了，说明 RefreshToken 也过期了，直接踢回登录页
        _goToLoginPage();
        return handler.next(err);
      }

      // 2. 尝试刷新 Token
      try {
        if (_isRefreshing) {
          // 如果正在刷新，把当前请求加入等待队列，不报错
          _retryQueue.add(options);
          return; 
        }

        _isRefreshing = true;
        
        // 3. 调用刷新接口 (这里假设你有一个 RefreshToken)
        final refreshToken = await getLocalRefreshToken(); 
        final response = await Dio().post('/api/refresh', data: {'refresh': refreshToken});
        
        // 4. 保存新 Token
        final newAccessToken = response.data['access_token'];
        await saveLocalToken(newAccessToken);
        
        // 5. 刷新成功！重试所有队列中的请求
        _isRefreshing = false;
        
        // 重试当前失败的请求（使用新 Token）
        final newOptions = options..headers['Authorization'] = 'Bearer $newAccessToken';
        final retryResponse = await _dio.request(
          newOptions.path,
          options: Options(
            method: newOptions.method,
            headers: newOptions.headers,
          ),
          data: newOptions.data,
        );
        return handler.resolve(retryResponse);
        
      } catch (e) {
        // 6. 刷新失败（说明 RefreshToken 也挂了），清除本地数据，跳转到登录页
        _isRefreshing = false;
        _goToLoginPage();
        return handler.next(err);
      }
    }
    
    // 非 401 错误，直接放行给 UI 处理
    return handler.next(err);
  }

  void _goToLoginPage() {
    // 清空本地存储，跳转到登录页
    Get.offAllNamed('/login');
  }
}