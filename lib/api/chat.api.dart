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
}
