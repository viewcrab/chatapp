// lib/pages/webapp/micro_app_switcher.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'micro_app_instance.dart';
import 'micro_app_manager.dart';
import '../home/components/my_app_controller.dart';

/// MicroAppSwitcher：多任务切换面板（BottomSheet）
///
/// 展示所有运行中的 instance（按 lastActiveAt 倒序）：
/// - 点击 → switchTo 切前台 + 关闭 sheet
/// - 关闭叉 → close 该 instance，若一个不剩则连 host 一起弹出
///
/// 图标复用 MyAppController.iconUrl + favorites 数据。
class MicroAppSwitcher extends StatelessWidget {
  const MicroAppSwitcher({super.key});

  @override
  Widget build(BuildContext context) {
    final manager = Get.find<MicroAppManager>();
    final myApp = Get.find<MyAppController>();

    return Obx(() {
      final list = [...manager.instances]
        ..sort((a, b) => b.lastActiveAt.compareTo(a.lastActiveAt));

      return Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.6,
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 顶部拖拽指示条
            Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const Text(
              '运行中的小程序',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            if (list.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 30),
                child: Text('暂无运行中的小程序',
                    style: TextStyle(color: Colors.grey, fontSize: 13)),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final ins = list[i];
                    // 从 favorites 找图标 file id
                    String? iconFileId;
                    for (final f in myApp.favorites) {
                      if (f['app_id'].toString() == ins.appId) {
                        iconFileId = f['icon_file_id']?.toString();
                        break;
                      }
                    }
                    final iconUrl = myApp.iconUrl(iconFileId);
                    final isActive = ins.appId == manager.activeAppId.value;

                    return ListTile(
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          iconUrl,
                          width: 40,
                          height: 40,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Image.asset(
                            'assets/logo_round.png',
                            width: 40,
                            height: 40,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      title: Row(
                        children: [
                          Flexible(
                            child: Text(
                              ins.appName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: isActive
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                              ),
                            ),
                          ),
                          if (isActive) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.blue.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                '前台',
                                style: TextStyle(
                                    fontSize: 10, color: Colors.blue),
                              ),
                            ),
                          ],
                        ],
                      ),
                      subtitle: Text(
                        _relativeTime(ins.lastActiveAt),
                        style: const TextStyle(
                            fontSize: 11, color: Colors.grey),
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.close, size: 20),
                        onPressed: () {
                          manager.close(ins.appId);
                          // 一个不剩时连 host 一起弹出
                          if (manager.instances.isEmpty) {
                            Get.back(); // 关闭 BottomSheet
                          }
                        },
                      ),
                      onTap: () {
                        manager.switchTo(ins.appId);
                        Get.back(); // 关闭 BottomSheet
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      );
    });
  }

  /// 相对时间：刚刚 / x 分钟前 / x 小时前
  String _relativeTime(DateTime t) {
    final diff = DateTime.now().difference(t);
    if (diff.inSeconds < 60) return '刚刚';
    if (diff.inMinutes < 60) return '${diff.inMinutes}分钟前';
    if (diff.inHours < 24) return '${diff.inHours}小时前';
    return '${diff.inDays}天前';
  }
}
