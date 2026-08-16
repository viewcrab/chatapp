import '../http/http.dart';

/// 扫码登录 PC 端 / 管理后台 接口
///
/// App 已登录用户持有 x-access-token（temp token），全局 http 拦截器自动携带。
/// 后端用 AuthGuard('jwt') 校验该 token，req.user.id 即扫码用户 id。
/// 响应被 WrapResponseInterceptor 包成 { data, code: 200, message }。
class QrLoginApi {
  /// 标记「已扫码」，让 PC 端显示「已扫码，请在手机上确认」
  static Future<Map<String, dynamic>> scan(String ticket) async {
    final response = await http.post(
      '/api/user/login/qr/scan',
      data: {'ticket': ticket},
    );
    return response.data as Map<String, dynamic>;
  }

  /// 确认登录，PC 端随后轮询拿到 PC token
  static Future<Map<String, dynamic>> confirm(String ticket) async {
    final response = await http.post(
      '/api/user/login/qr/confirm',
      data: {'ticket': ticket},
    );
    return response.data as Map<String, dynamic>;
  }
}
