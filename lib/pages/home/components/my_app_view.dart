// views/my_app_view.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'my_app_controller.dart';

/// MyApp 页面（重构后对接 NestJS 应用管理模块）
///
/// 这里只显示用户已添加的「常用应用」。
/// 右上角「全部应用」按钮跳转 /appshop 页面（上面常用、下面待选，加减号添加/删除）。
class MyAppView extends StatelessWidget {
  const MyAppView({super.key});

  @override
  Widget build(BuildContext context) {
    // 确保控制器已注册（permanent 单例，与 /appshop 路由共享同一实例）
    // permanent: true 避免切换 tab 或路由退出时 dispose controller，
    // 保证 home tab 的 MyAppView 与 appshop 数据联动一致
    final MyAppController controller = Get.isRegistered<MyAppController>()
        ? Get.find<MyAppController>()
        : Get.put(MyAppController(), permanent: true);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'myapp'.tr,
          style: const TextStyle(color: Colors.white, fontSize: 20),
        ),
        actions: [
          // 跳转「全部应用」页面（常用 + 待选）
          IconButton(
            icon: const Icon(Icons.apps, color: Colors.white),
            tooltip: '全部应用',
            onPressed: () => Get.toNamed('/appshop'),
          ),
        ],
        backgroundColor: Colors.blue,
        elevation: 10,
        centerTitle: true,
      ),
      body: Obx(() {
        // 首次加载且无数据
        if (controller.isLoading.value && controller.favorites.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (controller.favorites.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.apps_outage,
                    size: 48, color: Colors.grey.shade400),
                const SizedBox(height: 12),
                const Text(
                  '还没有添加应用',
                  style: TextStyle(color: Colors.grey, fontSize: 14),
                ),
                const SizedBox(height: 4),
                const Text(
                  '点击右上角「全部应用」添加',
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            ),
          );
        }

        return GridView.builder(
          padding: const EdgeInsets.all(12),
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            mainAxisSpacing: 16,
            crossAxisSpacing: 4,
            childAspectRatio: 0.82,
          ),
          itemCount: controller.favorites.length,
          itemBuilder: (context, index) =>
              _buildFavoriteItem(controller.favorites[index]),
        );
      }),
    );
  }

  /// 常用应用项（点击打开，loading 覆盖）
  Widget _buildFavoriteItem(Map<String, dynamic> fav) {
    final MyAppController c = Get.find<MyAppController>();
    final appId = fav['app_id'].toString();
    final appName = fav['app_name']?.toString() ?? '';
    final iconUrl = c.iconUrl(fav['icon_file_id']?.toString());
    final bool loading = c.loadingAppIds[appId] ?? false;

    return GestureDetector(
      onTap: loading
          ? null
          : () {
              // 构造 NestJS app 结构供 openApp 使用
              c.openApp({
                'id': appId,
                'appCode': fav['app_code'],
                'appName': appName,
                'iconFileId': fav['icon_file_id'],
              });
            },
      child: Stack(
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  iconUrl,
                  width: 48,
                  height: 48,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Image.asset(
                    'assets/logo_round.png',
                    width: 48,
                    height: 48,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                appName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontSize: 11, color: Color(0xff333333)),
              ),
            ],
          ),
          if (loading)
            Positioned.fill(
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.blue),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
