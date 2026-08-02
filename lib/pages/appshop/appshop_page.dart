import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:itv/pages/home/components/my_app_controller.dart';
import 'package:itv/style/text_style.dart';

/// 全部应用页面（GetX GetView 模式）
///
/// 共享 MyAppController（与 home tab 的 MyAppView 联动，加减号实时同步）。
/// 上半部「常用应用」：用户已添加的（点击打开）
/// 下半部「全部应用」：NestJS 待选列表，右上角加号/减号添加/移除常用
///
/// 数据刷新在路由 binding 里触发（见 routes.dart 的 /appshop binding），
/// 因为 controller 是共享单例，onInit 只触发一次，
/// 每次进入 appshop 需要 binding 主动调用 loadAllApps 刷新待选列表。
class AppshopPage extends GetView<MyAppController> {
  const AppshopPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('全部应用', style: FontStyle.pageName),
        backgroundColor: Colors.blue,
        elevation: 10,
        centerTitle: true,
      ),
      body: Obx(() {
        // 首次加载且无数据
        if (controller.isLoading.value &&
            controller.allApps.isEmpty &&
            controller.favorites.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        return CustomScrollView(
          slivers: [
            // ===== 常用应用 =====
            SliverToBoxAdapter(child: _buildSectionTitle('常用应用')),
            if (controller.favorites.isEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text('暂无常用应用',
                        style: TextStyle(color: Colors.grey, fontSize: 13)),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                sliver: SliverGrid(
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 4,
                    childAspectRatio: 0.82,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) =>
                        _buildFavoriteItem(controller.favorites[index]),
                    childCount: controller.favorites.length,
                  ),
                ),
              ),

            // ===== 全部应用（待选） =====
            SliverToBoxAdapter(child: _buildSectionTitle('全部应用')),
            if (controller.allApps.isEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text('暂无应用',
                        style: TextStyle(color: Colors.grey, fontSize: 13)),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                sliver: SliverGrid(
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 4,
                    childAspectRatio: 0.82,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) =>
                        _buildAllAppItem(controller.allApps[index]),
                    childCount: controller.allApps.length,
                  ),
                ),
              ),
          ],
        );
      }),
    );
  }

  /// 分区标题
  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: Color(0xff444444),
        ),
      ),
    );
  }

  /// 常用应用项（点击打开，loading 覆盖）
  Widget _buildFavoriteItem(Map<String, dynamic> fav) {
    final appId = fav['app_id'].toString();
    final appName = fav['app_name']?.toString() ?? '';
    final iconUrl = controller.iconUrl(fav['icon_file_id']?.toString());
    final bool loading = controller.loadingAppIds[appId] ?? false;

    return GestureDetector(
      onTap: loading
          ? null
          : () {
              controller.openApp({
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
          // 右上角减号：从常用移除
          Positioned(
            right: 0,
            top: 0,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: loading
                  ? null
                  : () {
                      controller.removeFromFavorites(appId);
                    },
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                ),
                child: const Icon(
                  Icons.remove_circle,
                  size: 20,
                  color: Colors.red,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 全部应用（待选）项：未添加→右上角加号；已添加→不显示加减号（点击图标直接打开）
  Widget _buildAllAppItem(Map<String, dynamic> app) {
    final appId = app['id'].toString();
    final appName = app['appName']?.toString() ?? '';
    final iconUrl = controller.iconUrl(app['iconFileId']?.toString());
    final bool isFav = controller.isFavorite(appId);

    return Stack(
      children: [
        GestureDetector(
          onTap: () {
            if (isFav) {
              controller.openApp(app);
            } else {
              controller.addToFavorites(app);
            }
          },
          child: Column(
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
        ),
        // 只有未添加的才显示加号；已添加的隐藏加减号
        if (!isFav)
          Positioned(
            right: 0,
            top: 0,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                debugPrint('[ADD_BTN] 加号被点击, appId=$appId, isFav=$isFav, app=$app');
                controller.addToFavorites(app);
              },
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                ),
                child: const Icon(
                  Icons.add_circle,
                  size: 20,
                  color: Colors.blue,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
