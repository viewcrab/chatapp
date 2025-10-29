import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:itv/config/config.dart';
import 'package:itv/global/global.dart';
class HttpUtil {
  static final HttpUtil _instance = HttpUtil._internal();
  factory HttpUtil() => _instance;
  late Dio dio;

  // 基础配置
  static const int connectTimeout = 15000; // 15秒
  static const int receiveTimeout = 15000; // 15秒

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

    // 添加拦截器
    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (RequestOptions options, RequestInterceptorHandler handler) {
        // 请求前统一添加头部
        options.headers['Authorization'] = 'Bearer your_token_here';
        options.headers['Platform'] = 'Flutter';
        options.headers['App-Version'] = '1.0.0';
        options.headers['AccessToken'] = Global().token;
        print('sendUrl:${options.uri}');
        print('sendData:${options.data}');
        // if (kDebugMode) {
        //   print('Request URL: ${options.uri}');
        //   print('Request Headers: ${options.headers}');
        //   if (options.data != null) {
        //     print('Request Body: ${options.data}');
        //   }
        // }

        return handler.next(options);
      },
      onResponse: (Response response, ResponseInterceptorHandler handler) {
        if (kDebugMode) {
          print('Response Status: ${response.statusCode}');
          print('Response Data: ${response.data}');
        }
        return handler.next(response);
      },
      onError: (DioException error, ErrorInterceptorHandler handler) {
        if (kDebugMode) {
          print('Error: ${error.message}');
          print('Error Response: ${error.response?.data}');
        }
        print('----------------------error------------');
        return handler.next(error);
      },
    ));

    // 添加日志拦截器（仅调试模式）
    // if (kDebugMode) {
    //   dio.interceptors.add(LogInterceptor(
    //     request: true,
    //     requestHeader: true,
    //     requestBody: true,
    //     responseHeader: true,
    //     responseBody: true,
    //     error: true,
    //   ));
    // }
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
    // Fluttertoast.showToast(
    //   msg: "错误信息错误信息错误信息错误信息错误信息",
    //   toastLength: Toast.LENGTH_SHORT,
    //   gravity: ToastGravity.CENTER,
    //   timeInSecForIosWeb: 1,
    //   backgroundColor: Colors.blue,
    //   textColor: Colors.white,
    //   webBgColor: 'rgba(0,0,0,0.5)',
    //   webPosition: 'bottom',
    //   fontSize: 16.0,
    // );
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
        throw '连接超时';
      case DioExceptionType.sendTimeout:
        throw '发送超时';
      case DioExceptionType.receiveTimeout:
        throw '接收超时';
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
/**
 * 方法传入header
 * options: Options(
        headers: {
          'Custom-Header': 'custom-value',
          'Another-Header': 'another-value',
        },
      ),
 * 
 */