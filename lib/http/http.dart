import 'dart:math';

import 'package:dio/dio.dart';
import 'package:dio/browser.dart'; 
import 'package:flutter/foundation.dart';
import 'package:itv/config/config.dart';
import 'package:itv/global/global.dart';
import 'package:itv/utils/toast_utils.dart';
import 'package:get_storage/get_storage.dart';
class HttpUtil {
  static final HttpUtil _instance = HttpUtil._internal();
  factory HttpUtil() => _instance;
  late Dio dio;
  final box = GetStorage();
   static const String USER_KEY = 'user_data';
  // 基础配置
  static const int connectTimeout = 15000; // 15秒
  static const int receiveTimeout = 15000; // 15秒
  

  // 防止同时刷新多次的锁
  bool _isRefreshing = false;
  // 存储等待重试的请求队列
  final List<RequestOptions> _retryQueue = [];

  HttpUtil._internal() {
    // 初始化 Dio
    BaseOptions options = BaseOptions(
      baseUrl: CONFIG['apiUrl'],
      connectTimeout: Duration(milliseconds: connectTimeout),
      receiveTimeout: Duration(milliseconds: receiveTimeout),
      headers: {
        'Accept': 'application/json',
      },
      contentType: 'application/json; charset=utf-8',
      responseType: ResponseType.json,
    );

    dio = Dio(options);

    if (kIsWeb) {
      (dio.httpClientAdapter as BrowserHttpClientAdapter).withCredentials = true;
    }
    // 添加自定义拦截器（这里添加 Token 刷新逻辑）
    dio.interceptors.add(_tokenInterceptor);

    // 添加日志拦截器（调试模式）
    if (kDebugMode) {
      dio.interceptors.add(LogInterceptor(
        request: true,
        requestHeader: true,
        requestBody: true,
        responseHeader: true,
        responseBody: true,
        error: true,
      ));
    }
  }

  // Token 刷新拦截器
  Interceptor get _tokenInterceptor => InterceptorsWrapper(
    onRequest: (RequestOptions options, RequestInterceptorHandler handler) {
      // 请求前统一添加头部
      final userData = box.read(USER_KEY);
      options.headers['Authorization'] = 'Bearer your_token_here';
      options.headers['Platform'] = 'Flutter';
      options.headers['App-Version'] = '1.0.0';
      
      options.headers['x-access-token'] = userData != null && userData['token'] != null ? userData['token'] ?? '' : ''; 
      if (kDebugMode) {
        print('sendUrl:${options.uri}');
        print('sendData:${options.data}');
      }
      return handler.next(options);
    },
    onResponse: (Response response, ResponseInterceptorHandler handler) {
      if (kDebugMode) {
        print('Response Status: ${response.statusCode}');
        print('Response Data: ${response.data}');
      }
      return handler.next(response);
    },
    onError: (DioException error, ErrorInterceptorHandler handler) async {
      // 1. 判断是否是 Token 过期 (假设后端 401 表示未授权)
      if (error.response?.statusCode == 401) {
        final options = error.requestOptions;

        // 如果刷新 Token 的接口本身都 401 了，说明 RefreshToken 也过期了
        if (options.path.contains('/api/refresh/token')) {
          _goToLoginPage();
          return handler.next(error);
        }

        // 2. 尝试刷新 Token
        try {
          if (_isRefreshing) {
            // 如果正在刷新，把当前请求加入等待队列
            _retryQueue.add(options);
            return;
          }

          _isRefreshing = true;

          // 3. 调用刷新接口
          final refreshToken = await _getLocalRefreshToken();
          final response = await dio.post(
            '/api/refresh/token',
            data: {'refreshToken': refreshToken},
          );

          // 4. 保存新 Token
          final newAccessToken = response.data['accessToken'];
          await _saveLocalToken(newAccessToken);

          // 5. 刷新成功！重试所有队列中的请求
          _isRefreshing = false;

          // 重试当前失败的请求（使用新 Token）
          final newOptions = options..headers['Authorization'] = 'Bearer $newAccessToken';
          final retryResponse = await dio.request(
            newOptions.path,
            options: Options(
              method: newOptions.method,
              headers: newOptions.headers,
            ),
            data: newOptions.data,
            queryParameters: newOptions.queryParameters,
          );
          return handler.resolve(retryResponse);

        } catch (e) {
          // 6. 刷新失败，清除本地数据，跳转到登录页
          _isRefreshing = false;
          _retryQueue.clear();
          _goToLoginPage();
          return handler.next(error);
        }
      }

      // 非 401 错误，直接放行给 UI 处理
      return handler.next(error);
    },
  );

  // 模拟获取本地 RefreshToken
  Future<String> _getLocalRefreshToken() async {
    // 从本地存储获取 RefreshToken
    // 例如：SharedPreferences 或 GetStorage
    return 'your_refresh_token_here';
  }

  // 模拟保存 Token
  Future<void> _saveLocalToken(String token) async {
    // 保存 Token 到本地存储
    // 例如：SharedPreferences 或 GetStorage
    Global().token = token;
  }

  // 跳转到登录页
  void _goToLoginPage() {
    // 实现跳转逻辑
    // 例如：Get.offAllNamed('/login');
    print('跳转到登录页');
  }

  // GET 请求
  Future<Response> get(
      String path, {
        Map<String, dynamic>? queryParameters,
        Options? options,
        CancelToken? cancelToken,
      }) async {
    try {
      final Response response = await dio.get(
        path,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
      );
      return response;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // POST 请求
  Future<Response> post(
      String path, {
        dynamic data,
        Map<String, dynamic>? queryParameters,
        Options? options,
        CancelToken? cancelToken,
      }) async {
    try {
      final Response response = await dio.post(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
      );
      return response;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // PUT 请求
  Future<Response> put(
      String path, {
        dynamic data,
        Map<String, dynamic>? queryParameters,
        Options? options,
        CancelToken? cancelToken,
      }) async {
    try {
      final Response response = await dio.put(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
      );
      return response;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // DELETE 请求
  Future<Response> delete(
      String path, {
        dynamic data,
        Map<String, dynamic>? queryParameters,
        Options? options,
        CancelToken? cancelToken,
      }) async {
    try {
      final Response response = await dio.delete(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
      );
      return response;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // 错误处理
  dynamic _handleError(DioException error) {
    print('错误类型3: ${error.type}');
    
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
        throw '连接超时';
      case DioExceptionType.sendTimeout:
        throw '发送超时';
      case DioExceptionType.receiveTimeout:
        throw '接收超时';
      case DioExceptionType.transformTimeout:
        throw '数据处理超时';
      case DioExceptionType.badCertificate:
        throw '证书错误';
      case DioExceptionType.badResponse:
        if (error.response?.statusCode == 401) {
          throw '未授权，请登录';
        } else if (error.response?.statusCode == 403) {
          throw '拒绝访问';
        } else if (error.response?.statusCode == 404) {
          throw '请求地址不存在';
        } else if (error.response?.statusCode == 500) {
          throw '服务器内部错误';
        } else if(error.response?.statusCode == 400) {
          throw error.response?.data?['message'] ?? '请求失败';
        } else {
          throw '网络错误: ${error.response?.statusCode}';
        }
      case DioExceptionType.cancel:
        throw '请求已取消';
      case DioExceptionType.connectionError:
        throw '连接错误';
      case DioExceptionType.unknown:
        throw '未知错误: ${error.message}';
    }
  }
}

final http = HttpUtil();