import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:itv/pages/home/components/message_user_controller.dart';
import 'package:itv/style/text_style.dart';

/// 消息 Tab - 用户列表页面
/// 获取所有用户，在线用户排在最前面
/// 顶部下拉超过阈值后展开「我使用的小程序」抽屉（由 HomePage 的
/// MiniProgramPullDown 包裹整个内容区统一处理）
class TabMessage extends GetView<MessageUserController> {
  const TabMessage({super.key});

  @override
  Widget build(BuildContext context) {
    // 注入控制器（如果尚未注入）
    Get.put(MessageUserController());

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'message'.tr,
          style: const TextStyle(color: Colors.white, fontSize: 20),
        ),
        backgroundColor: Colors.blue,
        elevation: 10,
        centerTitle: true,
      ),
      body: Obx(() {
        // 加载中且无数据
        if (controller.isLoading.value && controller.sortedUsers.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        // 无数据
        if (controller.sortedUsers.isEmpty) {
          return ListView(
            physics: const ClampingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            children: const [
              SizedBox(
                height: 300,
                child: Center(
                  child:
                      Text('暂无用户数据', style: TextStyle(color: Colors.grey)),
                ),
              ),
            ],
          );
        }

        // ClampingScrollPhysics：到顶后停止并持续产生 OverscrollNotification
        // 以便外层 HomePage 的 MiniProgramPullDown 检测下拉手势
        return ListView.builder(
          physics: const ClampingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          itemCount: controller.sortedUsers.length,
          itemBuilder: (context, index) {
            final user = controller.sortedUsers[index];
            return _buildUserItem(user);
          },
        );
      }),
    );
  }

  /// 最近一条消息预览：语音显示"[语音]"，文本截断显示，无消息回退到 mobile/userCode
  String _lastMessagePreview(UserItem user) {
    final type = user.lastMessageType ?? 'NORMAL';
    if (type == 'VOICE' || type == 'AUDIO') {
      return '[语音]';
    }
    final content = user.lastContent;
    if (content == null || content.isEmpty) {
      return user.mobile ?? user.userCode;
    }
    return content;
  }

  /// 格式化最近消息时间：今天 HH:mm / 昨天 / 周X / M/D
  String _formatLastTime(int? lastTime) {
    if (lastTime == null || lastTime == 0) return '';
    final dt = DateTime.fromMillisecondsSinceEpoch(lastTime * 1000);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(dt.year, dt.month, dt.day);
    final diffDays = today.difference(target).inDays;
    if (diffDays == 0) {
      return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } else if (diffDays == 1) {
      return '昨天';
    } else if (diffDays < 7) {
      const weekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
      return weekdays[dt.weekday - 1];
    } else {
      return '${dt.month}/${dt.day}';
    }
  }

  /// 构建单个用户项
  Widget _buildUserItem(UserItem user) {
    return InkWell(
      onTap: () => controller.openChat(user),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(
            bottom: BorderSide(color: Color(0xfff0f0f0), width: 0.5),
          ),
        ),
        child: Row(
          children: [
            // 头像 + 在线状态指示器
            Stack(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: Colors.blue.shade100,
                  backgroundImage: user.avatar != null && user.avatar!.isNotEmpty
                      ? NetworkImage(user.avatar!)
                      : null,
                  child: user.avatar == null || user.avatar!.isEmpty
                      ? Text(
                          user.name.isNotEmpty ? user.name[0] : '?',
                          style: const TextStyle(
                            fontSize: 20,
                            color: Colors.blue,
                          ),
                        )
                      : null,
                ),
                // 在线状态绿点
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: user.isOnline ? Colors.green : Colors.grey,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 12),
            // 用户信息
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          user.name,
                          style: FontStyle.largetTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (user.isOnline) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.green.shade50,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: Colors.green.shade200,
                              width: 0.5,
                            ),
                          ),
                          child: Text(
                            '在线',
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.green.shade600,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(width: 8),
                      Text(
                        _formatLastTime(user.lastTime),
                        style: const TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _lastMessagePreview(user),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
            // 未读消息红点
            if ((user.unread ?? 0) > 0)
              Container(
                margin: const EdgeInsets.only(right: 6),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  user.unread! > 99 ? '99+' : '${user.unread}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                  ),
                ),
              ),
            // 右侧箭头
            const Icon(Icons.chevron_right, color: Colors.grey, size: 20),
          ],
        ),
      ),
    );
  }
}
