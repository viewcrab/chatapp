import '../http/http.dart';

/// 聊天相关 API
/// 实时收发仍走 WebSocket（WebSocketService），这里只补 REST 查询接口
class ChatApi {
  /// 最近对话人列表
  /// 后端遍历分片表按对端聚合，按最近消息时间倒序返回
  /// 返回结构：{ list: ConversationItem[], total, page, pageSize }
  static Future<Map<String, dynamic>> getRecentConversations({
    int page = 1,
    int pageSize = 20,
  }) async {
    final response = await http.get(
      '/api/chat/recent-conversations',
      queryParameters: {
        'page': page,
        'pageSize': pageSize,
      },
    );
    return response.data;
  }

  /// 批量标记一个会话的未读消息为已读
  /// 用于：进入聊天页时清空未读数
  static Future<void> markConversationRead(String peerId) async {
    await http.post('/api/chat/mark-read', data: {'peerId': peerId});
  }

  // ==================== 群聊 ====================

  /// 创建群聊
  static Future<Map<String, dynamic>> createGroup({
    required String name,
    required List<String> memberIds,
    String? avatar,
  }) async {
    final response = await http.post('/api/chat/group', data: {
      'name': name,
      'memberIds': memberIds,
      if (avatar != null) 'avatar': avatar,
    });
    return response.data;
  }

  /// 我的群聊列表
  static Future<Map<String, dynamic>> getMyGroups() async {
    final response = await http.get('/api/chat/groups');
    return response.data;
  }

  /// 群详情 + 成员
  static Future<Map<String, dynamic>> getGroupDetail(String groupId) async {
    final response = await http.get('/api/chat/group/$groupId');
    return response.data;
  }

  /// 拉人入群
  static Future<Map<String, dynamic>> addGroupMembers(
    String groupId,
    List<String> userIds,
  ) async {
    final response = await http.post(
      '/api/chat/group/$groupId/members',
      data: {'userIds': userIds},
    );
    return response.data;
  }

  /// 移出群成员
  static Future<Map<String, dynamic>> removeGroupMember(
    String groupId,
    String userId,
  ) async {
    final response =
        await http.delete('/api/chat/group/$groupId/members/$userId');
    return response.data;
  }

  /// 退出群聊
  static Future<Map<String, dynamic>> leaveGroup(String groupId) async {
    final response = await http.post('/api/chat/group/$groupId/leave');
    return response.data;
  }

  /// 修改群信息（群名/头像/公告）
  static Future<Map<String, dynamic>> updateGroup(
    String groupId, {
    String? name,
    String? avatar,
    String? announcement,
  }) async {
    final response = await http.put('/api/chat/group/$groupId', data: {
      if (name != null) 'name': name,
      if (avatar != null) 'avatar': avatar,
      if (announcement != null) 'announcement': announcement,
    });
    return response.data;
  }

  /// 群聊历史（分页）
  static Future<Map<String, dynamic>> getGroupHistory(
    String groupId, {
    int page = 1,
    int pageSize = 30,
    int? beforeTime,
  }) async {
    final response = await http.get(
      '/api/chat/group/$groupId/history',
      queryParameters: {
        'page': page,
        'pageSize': pageSize,
        if (beforeTime != null) 'beforeTime': beforeTime,
      },
    );
    return response.data;
  }

  /// 标记群聊已读
  static Future<void> markGroupRead(String groupId) async {
    await http.post('/api/chat/group/$groupId/read');
  }
}
