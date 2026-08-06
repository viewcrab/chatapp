import '../http/http.dart';
import '../service/web_socket_service.dart';

class UserApi {
  /// 获取用户列表（支持分页和搜索）
  ///
  /// [keyword] 通用关键字，后端 OR 匹配 userCode/name/mobile 任一字段，
  /// 适合通讯录"单搜索框"场景；[userCode]/[name]/[mobile] 是 AND 精确筛选，互不干扰。
  static Future<Map<String, dynamic>> getUsers({
    int page = 1,
    int pageSize = 1000,
    String? userCode,
    String? name,
    String? mobile,
    String? keyword,
    String? excludeUserId,
  }) async {
    final response = await http.get(
      '/api/user/query',
      queryParameters: {
        'page': page,
        'pageSize': pageSize,
        if (userCode != null) 'userCode': userCode,
        if (name != null) 'name': name,
        if (mobile != null) 'mobile': mobile,
        if (keyword != null && keyword.isNotEmpty) 'keyword': keyword,
        if (excludeUserId != null && excludeUserId.isNotEmpty)
          'excludeUserId': excludeUserId,
      },
    );
    return response.data;
  }

  /// 获取用户详情
  static Future<UserDetailItem> getUserDetail(String userId) async {
    final response = await http.get(
      '/api/user/detail',
      queryParameters: {'id': userId},
    );
    final data = response.data is Map<String, dynamic>
        ? response.data
        : (response.data is Map && (response.data as Map).containsKey('data')
            ? (response.data as Map)['data']
            : response.data);
    return UserDetailItem.fromJson(Map<String, dynamic>.from(data as Map));
  }
}
