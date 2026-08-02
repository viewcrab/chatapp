import '../config/config.dart';
import '../http/http.dart';

/// NestJS 应用管理模块 API（/api/app）
///
/// NestJS 用全局 WrapResponseInterceptor 包裹响应为 { data, code: 200, message }。
/// 应用列表/详情接口已设为公开（无 JWT 守卫），App 端可直接拉取。
/// 注意：全局 http 拦截器会写死 Authorization='Bearer your_token_here'，
/// 但公开接口不校验，所以不受影响；管理类接口仍需 JWT（管理端用）。
class AppNestjsApi {
  /// 分页查询应用列表（含每个应用的 latestVersion）
  /// 返回业务数据：{ list: [...{latestVersion}], total, page, pageSize }
  static Future<Map<String, dynamic>> getAppList({
    int page = 1,
    int pageSize = 100,
    String? appType,
  }) async {
    final response = await http.get(
      '/api/app/query',
      queryParameters: {
        'page': page,
        'pageSize': pageSize,
        if (appType != null) 'appType': appType,
      },
    );
    final body = response.data as Map<String, dynamic>;
    if (body['code'] == 200 && body['data'] != null) {
      return body['data'] as Map<String, dynamic>;
    }
    throw Exception(body['message']?.toString() ?? '获取应用列表失败');
  }

  /// 应用详情（含 latestVersion）
  /// 返回业务数据：{ ...app, latestVersion }
  static Future<Map<String, dynamic>> getAppDetail(String id) async {
    final response = await http.get('/api/app/detail/$id');
    final body = response.data as Map<String, dynamic>;
    if (body['code'] == 200 && body['data'] != null) {
      return body['data'] as Map<String, dynamic>;
    }
    throw Exception(body['message']?.toString() ?? '获取应用详情失败');
  }

  /// 图标 url（perm-stream 不校验 JWT，可直接 Image.network 加载）
  static String iconUrl(String? iconFileId) {
    if (iconFileId == null || iconFileId.isEmpty) return '';
    return '${CONFIG['apiUrl']}/api/file/perm-stream/$iconFileId';
  }

  /// zip 包下载 url（perm-stream 不校验 JWT）
  static String packageUrl(String packageFileId) {
    return '${CONFIG['apiUrl']}/api/file/perm-stream/$packageFileId';
  }
}

