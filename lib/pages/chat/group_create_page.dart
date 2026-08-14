import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:itv/api/chat.api.dart';
import 'package:itv/pages/home/components/message_user_controller.dart'
    show UserItem;
import 'member_picker_page.dart';

/// 创建群聊页：输入群名 + 多选成员 → 创建群 → 进入群聊
class GroupCreatePage extends StatefulWidget {
  const GroupCreatePage({super.key});

  @override
  State<GroupCreatePage> createState() => _GroupCreatePageState();
}

class _GroupCreatePageState extends State<GroupCreatePage> {
  final TextEditingController _nameCtrl = TextEditingController();
  final List<UserItem> _members = [];
  bool _creating = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickMembers() async {
    final excludeIds = _members.map((m) => m.id).toList();
    final picked = await Get.to<List<UserItem>>(
      () => MemberPickerPage(excludeIds: excludeIds),
    );
    if (picked != null && picked.isNotEmpty) {
      setState(() => _members.addAll(picked));
    }
  }

  Future<void> _create() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      Get.snackbar('提示', '请输入群名');
      return;
    }
    if (_members.isEmpty) {
      Get.snackbar('提示', '请至少选择一位成员');
      return;
    }
    setState(() => _creating = true);
    try {
      final res = await ChatApi.createGroup(
        name: name,
        memberIds: _members.map((m) => m.id).toList(),
      );
      final data = res['data'];
      final groupId = data is Map ? data['groupId']?.toString() ?? '' : '';
      if (res['code'] == 200 && groupId.isNotEmpty) {
        Get.offNamed('/chat', arguments: {
          'groupId': groupId,
          'groupName': name,
        });
      } else {
        Get.snackbar('提示', '创建群聊失败');
      }
    } catch (e) {
      Get.snackbar('提示', '创建群聊失败: $e');
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.blue,
        title: const Text('发起群聊', style: TextStyle(color: Colors.white)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Get.back(),
        ),
        actions: [
          TextButton(
            onPressed: _creating ? null : _create,
            child: _creating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Text('创建', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nameCtrl,
              maxLength: 50,
              decoration: const InputDecoration(
                labelText: '群名',
                hintText: '请输入群名',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Text('群成员', style: TextStyle(fontSize: 15)),
                const Spacer(),
                TextButton.icon(
                  onPressed: _pickMembers,
                  icon: const Icon(Icons.person_add),
                  label: const Text('选择成员'),
                ),
              ],
            ),
            if (_members.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text('尚未选择成员', style: TextStyle(color: Colors.grey)),
                ),
              )
            else
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: _members.map((m) {
                  return Column(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: Colors.blue.shade100,
                        backgroundImage: m.avatar != null && m.avatar!.isNotEmpty
                            ? NetworkImage(m.avatar!)
                            : null,
                        child: m.avatar == null || m.avatar!.isEmpty
                            ? Text(m.name.isNotEmpty ? m.name[0] : '?',
                                style: const TextStyle(color: Colors.blue))
                            : null,
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        width: 56,
                        child: Text(
                          m.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
          ],
        ),
      ),
    );
  }
}
