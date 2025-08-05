import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

class ApiClient {
  static final ApiClient _instance = ApiClient._internal();
  late Dio _dio;

  factory ApiClient() {
    return _instance;
  }

  ApiClient._internal() {
    _dio = Dio(BaseOptions(
      baseUrl: 'https://your-api.com',
      connectTimeout: 5000,
      receiveTimeout: 3000,
    ));

    // 添加拦截器
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) {
        // 在请求发送之前做一些处理
        debugPrint('REQUEST[${options.method}] => PATH: ${options.path}');
        // 可以在这里添加token等header
        options.headers['Authorization'] = 'Bearer your_token';
        return handler.next(options); // 继续请求
      },
      onResponse: (response, handler) {
        // 对响应数据做一些处理
        debugPrint(
            'RESPONSE[${response.statusCode}] => PATH: ${response.requestOptions.path}');
        return handler.next(response);
      },
      onError: (DioError e, handler) {
        // 对错误做一些处理
        debugPrint(
            'ERROR[${e.response?.statusCode}] => PATH: ${e.requestOptions.path}');
        return handler.next(e);
      },
    ));

    // 添加日志拦截器（仅在调试模式）
    if (kDebugMode) {
      _dio.interceptors.add(LogInterceptor(
        responseBody: true,
        requestBody: true,
      ));
    }
  }

  // GET 请求
  Future<dynamic> get(String path,
      {Map<String, dynamic>? queryParameters}) async {
    try {
      final response = await _dio.get(path, queryParameters: queryParameters);
      return response.data;
    } on DioError catch (e) {
      _handleError(e);
    }
  }

  // POST 请求
  Future<dynamic> post(String path, dynamic data) async {
    try {
      final response = await _dio.post(path, data: data);
      return response.data;
    } on DioError catch (e) {
      _handleError(e);
    }
  }

  // PUT 请求
  Future<dynamic> put(String path, dynamic data) async {
    try {
      final response = await _dio.put(path, data: data);
      return response.data;
    } on DioError catch (e) {
      _handleError(e);
    }
  }

  // DELETE 请求
  Future<dynamic> delete(String path) async {
    try {
      final response = await _dio.delete(path);
      return response.data;
    } on DioError catch (e) {
      _handleError(e);
    }
  }

  // 错误处理
  void _handleError(DioError e) {
    String errorMessage = '未知错误';
    if (e.response != null) {
      errorMessage =
          '服务器错误: ${e.response?.statusCode} - ${e.response?.statusMessage}';
      // 可以根据状态码进行特定处理
      if (e.response?.statusCode == 401) {
        // 处理未授权错误，比如跳转到登录页
      }
    } else {
      errorMessage = '网络错误: ${e.message}';
    }
    throw Exception(errorMessage);
  }
}
