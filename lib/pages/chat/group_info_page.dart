import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:itv/api/chat.api.dart';
import 'package:itv/controllers/auth_controller.dart';
import 'package:itv/pages/home/components/message_user_controller.dart'
    show UserItem;
import 'member_picker_page.dart';

/// 群信息页：群名、成员列表、拉人、移除成员、退群
class GroupInfoPage extends StatefulWidget {
  final String groupId;
  final String groupName;
  const GroupInfoPage({
    super.key,
    required this.groupId,
    required this.groupName,
  });

  @override
  State<GroupInfoPage> createState() => _GroupInfoPageState();
}

class _GroupInfoPageState extends State<GroupInfoPage> {
  String _groupName = '';
  List<Map<String, dynamic>> _members = [];
  bool _loading = true;
  String? _error;

  String get _myId => Get.find<AuthController>().userInfo?.id ?? '';

  /// 我是否是群主/管理员
  bool get _canManage {
    Map<String, dynamic>? me;
    for (final m in _members) {
      if (m['userId'] == _myId) {
        me = m;
        break;
      }
    }
    return me != null && (me['role'] == 'owner' || me['role'] == 'admin');
  }

  @override
  void initState() {
    super.initState();
    _groupName = widget.groupName;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ChatApi.getGroupDetail(widget.groupId);
      final data = res['data'];
      if (res['code'] == 200 && data is Map) {
        final group = data['group'] is Map
            ? Map<String, dynamic>.from(data['group'] as Map)
            : {};
        final members = data['members'] is List
            ? (data['members'] as List)
                .map((e) => Map<String, dynamic>.from(e as Map))
                .toList()
            : <Map<String, dynamic>>[];
        setState(() {
          _groupName = group['name']?.toString() ?? _groupName;
          _members = members;
        });
      } else {
        _error = '获取群信息失败';
      }
    } catch (e) {
      _error = '获取群信息失败: $e';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _rename() async {
    final ctrl = TextEditingController(text: _groupName);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('修改群名'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 50,
          decoration: const InputDecoration(hintText: '请输入群名'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('确定'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    try {
      await ChatApi.updateGroup(widget.groupId, name: name);
      setState(() => _groupName = name);
    } catch (e) {
      Get.snackbar('提示', '修改群名失败: $e');
    }
  }

  Future<void> _addMembers() async {
    final excludeIds = _members.map((m) => m['userId']?.toString() ?? '').toList();
    final picked = await Get.to<List<UserItem>>(
      () => MemberPickerPage(excludeIds: excludeIds),
    );
    if (picked == null || picked.isEmpty) return;
    try {
      await ChatApi.addGroupMembers(
        widget.groupId,
        picked.map((u) => u.id).toList(),
      );
      Get.snackbar('提示', '已添加成员');
      _load();
    } catch (e) {
      Get.snackbar('提示', '添加成员失败: $e');
    }
  }

  Future<void> _removeMember(Map<String, dynamic> member) async {
    final name = member['displayName']?.toString() ?? '该成员';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('移除成员'),
        content: Text('确定将 $name 移出群聊？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('移除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ChatApi.removeGroupMember(
        widget.groupId,
        member['userId']?.toString() ?? '',
      );
      _load();
    } catch (e) {
      Get.snackbar('提示', '移除成员失败: $e');
    }
  }

  Future<void> _leave() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('退出群聊'),
        content: const Text('确定退出该群聊？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('退出', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ChatApi.leaveGroup(widget.groupId);
      Get.back();
    } catch (e) {
      Get.snackbar('提示', '退出群聊失败: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.blue,
        title: const Text('群信息', style: TextStyle(color: Colors.white)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Get.back(),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(_error!, style: const TextStyle(color: Colors.grey)),
                      const SizedBox(height: 8),
                      ElevatedButton(onPressed: _load, child: const Text('重试')),
                    ],
                  ),
                )
              : ListView(
                  children: [
                    // 群名
                    ListTile(
                      title: const Text('群名', style: TextStyle(fontSize: 14)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_groupName, style: const TextStyle(fontSize: 15)),
                          if (_canManage)
                            IconButton(
                              icon: const Icon(Icons.edit, size: 18),
                              onPressed: _rename,
                            ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    // 成员
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: Row(
                        children: [
                          Text('群成员 (${_members.length})',
                              style: const TextStyle(fontSize: 14)),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: _addMembers,
                            icon: const Icon(Icons.person_add, size: 18),
                            label: const Text('添加'),
                          ),
                        ],
                      ),
                    ),
                    ..._members.map((m) {
                      final isOwner = m['role'] == 'owner';
                      final canRemove = _canManage && !isOwner;
                      final roleLabel = isOwner
                          ? '群主'
                          : (m['role'] == 'admin' ? '管理员' : '');
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.blue.shade100,
                          backgroundImage:
                              (m['avatar'] != null && m['avatar'].toString().isNotEmpty)
                                  ? NetworkImage(m['avatar'].toString())
                                  : null,
                          child: (m['avatar'] == null || m['avatar'].toString().isEmpty)
                              ? Text(
                                  (m['displayName']?.toString().isNotEmpty ?? false)
                                      ? m['displayName'].toString()[0]
                                      : '?',
                                  style: const TextStyle(color: Colors.blue),
                                )
                              : null,
                        ),
                        title: Row(
                          children: [
                            Text(m['displayName']?.toString() ?? ''),
                            if (roleLabel.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 5, vertical: 1),
                                decoration: BoxDecoration(
                                  color: Colors.blue.shade50,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(roleLabel,
                                    style: TextStyle(
                                        fontSize: 10, color: Colors.blue.shade600)),
                              ),
                            ],
                          ],
                        ),
                        trailing: canRemove
                            ? IconButton(
                                icon: const Icon(Icons.person_remove,
                                    color: Colors.red, size: 20),
                                onPressed: () => _removeMember(m),
                              )
                            : null,
                      );
                    }),
                    const SizedBox(height: 24),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: OutlinedButton(
                        onPressed: _leave,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                        ),
                        child: const Text('退出群聊'),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
    );
  }
}
