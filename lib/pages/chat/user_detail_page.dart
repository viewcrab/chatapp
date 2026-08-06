import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:itv/api/user.api.dart';
import 'package:itv/service/web_socket_service.dart';

/// 用户详情页面（微信风格）
class UserDetailPage extends StatefulWidget {
  final String userId;
  final String? userName;
  final String? userAvatar;

  const UserDetailPage({
    super.key,
    required this.userId,
    this.userName,
    this.userAvatar,
  });

  @override
  State<UserDetailPage> createState() => _UserDetailPageState();
}

class _UserDetailPageState extends State<UserDetailPage> {
  UserDetailItem? _user;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    try {
      setState(() {
        _loading = true;
        _error = null;
      });
      final user = await UserApi.getUserDetail(widget.userId);
      if (mounted) {
        setState(() {
          _user = user;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  String _formatCreateTime(int? ts) {
    if (ts == null) return '-';
    final dt = DateTime.fromMillisecondsSinceEpoch(ts * 1000);
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }

  String _getInitial(String? name) {
    if (name == null || name.isEmpty) return '?';
    return name[0];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text(
          '用户信息',
          style: TextStyle(color: Colors.white, fontSize: 18),
        ),
        backgroundColor: Colors.blue,
        elevation: 4,
        centerTitle: true,
        leading: IconButton(
          onPressed: () => Get.back(),
          icon: const Icon(Icons.arrow_back, color: Colors.white),
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, color: Colors.grey, size: 48),
            const SizedBox(height: 12),
            Text('加载失败：$_error',
                style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadUser,
              child: const Text('重试'),
            ),
          ],
        ),
      );
    }

    final user = _user;
    if (user == null) {
      return const Center(child: Text('用户不存在', style: TextStyle(color: Colors.grey)));
    }

    return ListView(
      children: [
        // 顶部头像+昵称卡片
        _buildHeaderCard(user),
        const SizedBox(height: 10),
        // 账号信息
        _buildInfoCard(user),
        const SizedBox(height: 10),
        // 其他信息
        _buildExtraCard(user),
        const SizedBox(height: 24),
      ],
    );
  }

  /// 顶部：大头像 + 昵称 + 账号
  Widget _buildHeaderCard(UserDetailItem user) {
    final displayName = user.name.isNotEmpty
        ? user.name
        : (user.nickname ?? user.userCode);
    final avatarUrl = user.avatar ?? widget.userAvatar;
    final initial = _getInitial(displayName);

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // 大头像（微信风格 64px）
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              color: Colors.blue.shade100,
            ),
            child: avatarUrl != null && avatarUrl.isNotEmpty
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      avatarUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Center(
                        child: Text(initial,
                            style: const TextStyle(
                                color: Colors.blue,
                                fontSize: 28,
                                fontWeight: FontWeight.w500)),
                      ),
                    ),
                  )
                : Center(
                    child: Text(initial,
                        style: const TextStyle(
                            color: Colors.blue,
                            fontSize: 28,
                            fontWeight: FontWeight.w500)),
                  ),
          ),
          const SizedBox(width: 16),
          // 昵称 + 账号
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87),
                ),
                const SizedBox(height: 6),
                Text(
                  '账号：${user.userCode}',
                  style: const TextStyle(fontSize: 14, color: Colors.grey),
                ),
                if ((user.nickname ?? '').isNotEmpty && user.nickname != user.name) ...[
                  const SizedBox(height: 4),
                  Text(
                    '昵称：${user.nickname}',
                    style: const TextStyle(fontSize: 14, color: Colors.grey),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 信息卡片：手机、注册时间、状态
  Widget _buildInfoCard(UserDetailItem user) {
    return Container(
      color: Colors.white,
      child: Column(
        children: [
          _buildInfoRow(Icons.phone_android, '手机号', user.mobile ?? '-'),
          _buildDivider(),
          _buildInfoRow(Icons.event_note, '注册时间', _formatCreateTime(user.createTime)),
          _buildDivider(),
          _buildInfoRow(
            Icons.circle,
            '账号状态',
            user.enabled == 'Y' ? '正常' : '已停用',
            valueColor: user.enabled == 'Y' ? Colors.green : Colors.red,
          ),
        ],
      ),
    );
  }

  Widget _buildExtraCard(UserDetailItem user) {
    return Container(
      color: Colors.white,
      child: Column(
        children: [
          _buildInfoRow(Icons.badge_outlined, '用户 ID', user.id),
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value,
      {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Colors.grey.shade600),
          const SizedBox(width: 12),
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: const TextStyle(fontSize: 15, color: Colors.black54),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 15,
                color: valueColor ?? Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return Padding(
      padding: const EdgeInsets.only(left: 48),
      child: Divider(height: 1, color: Colors.grey.shade200),
    );
  }
}
