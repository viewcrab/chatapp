import 'dart:io';

import 'package:dio/dio.dart';
import '../http/http.dart';
import 'package:itv/utils/rsa.dart';

class CommonApi {
  static Future<Map<String, dynamic>> createUser({
    required String name,
    required String email,
  }) async {
    final response = await http.post(
      '/api-saas-auth/core/public/pwd/login2r',
      data: {
        'name': name,
        'email': email,
      },
    );
    return response.data;
  }


  static Future<Map<String, dynamic>> loginUser({
    required String account,
    required String secrectKey,
  }) async {
    final key = await Rsa.setEncrypt(secrectKey);
    final response = await http.post(
      '/api/user/login',
      data: {
        'userCode': account,
        'pwd': key,
      },
    );
    return response.data;
  }

  /// 退出登录：清除后端 user 表中的 app_refresh_token
  /// http 拦截器自动带 x-access-token，无需手动传 token
  static Future<Map<String, dynamic>> logout() async {
    final response = await http.post('/api/user/logout');
    return response.data;
  }

  static Future<Map<String, dynamic>> getUserMessage({
    required String userCode
  }) async {
    final response = await http.get(
      '/api-lmes/user/token',
      queryParameters: {
        'loginName': userCode,
        'timezoneOffset': 0,
      },
    );
    return response.data;
  }



  static Future<Map<String, dynamic>> getMessage({
    required String industryParkCode
  }) async {
    final response = await http.post(
      '/api-lmes/msgTaskAllocation/msgCenter',
      data: {
        'industryParkCode': industryParkCode
      },
    );
    return response.data;
  }

  /// 上传语音文件并转永久：
  /// 1) POST /api/file/upload (multipart, permanentIntent=Y) → 拿 tempId
  /// 2) POST /api/file/confirm { tempId } → 拿 permanentUrl (/api/file/perm-stream/{id})
  /// 返回永久流地址（公开可访问，无需 JWT）。
  /// http 拦截器自动带 x-access-token；dio 对 FormData 自动设 multipart 边界。
  static Future<String> uploadAudioPermanent(File file) async {
    final fileName = 'voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
    final form = FormData.fromMap({
      'file': await MultipartFile.fromFile(file.path, filename: fileName),
      'permanentIntent': 'Y',
    });
    final up = await http.post('/api/file/upload', data: form);
    // 响应被 WrapResponseInterceptor 包成 {data:{...}, code:200}
    final upData = up.data is Map ? up.data['data'] : null;
    final tempId = upData is Map ? upData['tempId']?.toString() : null;
    if (tempId == null || tempId.isEmpty) throw '语音上传失败';

    final cf = await http.post('/api/file/confirm', data: {'tempId': tempId});
    final cfData = cf.data is Map ? cf.data['data'] : null;
    final url = cfData is Map ? cfData['permanentUrl']?.toString() : null;
    if (url == null || url.isEmpty) throw '语音转永久失败';
    return url;
  }
}


