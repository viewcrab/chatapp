import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:itv/api/user.api.dart';
import 'package:itv/pages/home/components/message_user_controller.dart'
    show UserItem;

/// 成员选择器：从用户列表多选成员，点击右上角「确定(N)」返回所选用户
/// 返回 `List<UserItem>`（通过 Get.back(result)）
class MemberPickerPage extends StatefulWidget {
  /// 排除的用户 id（如已入群成员、自己）
  final List<String> excludeIds;
  const MemberPickerPage({super.key, this.excludeIds = const []});

  @override
  State<MemberPickerPage> createState() => _MemberPickerPageState();
}

class _MemberPickerPageState extends State<MemberPickerPage> {
  final List<UserItem> _users = [];
  final Set<String> _selected = {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await UserApi.getUsers(page: 1, pageSize: 1000);
      final data = res['data'];
      final list = data is Map ? data['list'] : null;
      if (res['code'] == 200 && list != null) {
        final exclude = widget.excludeIds.toSet();
        _users
          ..clear()
          ..addAll(
            (list as List)
                .map((e) => UserItem.fromJson(e as Map<String, dynamic>))
                .where((u) => !exclude.contains(u.id)),
          );
      } else {
        _error = '获取用户列表失败';
      }
    } catch (e) {
      _error = '获取用户列表失败: $e';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.blue,
        title: const Text('选择成员', style: TextStyle(color: Colors.white)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Get.back(),
        ),
        actions: [
          TextButton(
            onPressed: () {
              final picked = _users.where((u) => _selected.contains(u.id)).toList();
              Get.back(result: picked);
            },
            child: Text(
              '确定(${_selected.length})',
              style: const TextStyle(color: Colors.white, fontSize: 15),
            ),
          ),
        ],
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
              : ListView.builder(
                  itemCount: _users.length,
                  itemBuilder: (context, index) {
                    final user = _users[index];
                    final checked = _selected.contains(user.id);
                    return CheckboxListTile(
                      value: checked,
                      title: Text(user.name),
                      subtitle: Text(user.mobile ?? user.userCode),
                      secondary: CircleAvatar(
                        backgroundColor: Colors.blue.shade100,
                        backgroundImage: user.avatar != null && user.avatar!.isNotEmpty
                            ? NetworkImage(user.avatar!)
                            : null,
                        child: user.avatar == null || user.avatar!.isEmpty
                            ? Text(
                                user.name.isNotEmpty ? user.name[0] : '?',
                                style: const TextStyle(color: Colors.blue),
                              )
                            : null,
                      ),
                      onChanged: (v) {
                        setState(() {
                          if (v == true) {
                            _selected.add(user.id);
                          } else {
                            _selected.remove(user.id);
                          }
                        });
                      },
                    );
                  },
                ),
    );
  }
}
