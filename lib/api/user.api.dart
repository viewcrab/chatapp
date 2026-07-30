import '../http/http.dart';

class UserApi {
  /// 获取用户列表（支持分页和搜索）
  static Future<Map<String, dynamic>> getUsers({
    int page = 1,
    int pageSize = 1000,
    String? userCode,
    String? name,
    String? mobile,
  }) async {
    final response = await http.get(
      '/api/user/query',
      queryParameters: {
        'page': page,
        'pageSize': pageSize,
        if (userCode != null) 'userCode': userCode,
        if (name != null) 'name': name,
        if (mobile != null) 'mobile': mobile,
      },
    );
    return response.data;
  }
}
