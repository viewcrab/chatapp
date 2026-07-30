// views/my_app_view.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'my_app_controller.dart';

class MyAppView extends GetView<MyAppController> {
  const MyAppView({super.key});

  @override
  Widget build(BuildContext context) {
    // 获取控制器实例
    final MyAppController controller = Get.put(MyAppController());

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'myapp'.tr,
          style: const TextStyle(color: Colors.white, fontSize: 20),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.menu),
            color: Colors.white,
            onPressed: () {
              Get.toNamed('/appshop');
            },
          ),
        ],
        backgroundColor: Colors.blue,
        elevation: 10,
        centerTitle: true,
      ),
      body: RefreshIndicator(
        onRefresh: controller.refreshData,
        child: Obx(() {
          if (controller.isLoading.value && controller.items.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          if (controller.items.isEmpty) {
            return const Center(child: Text('暂无数据'));
          }

          return ListView.builder(
            controller: controller.scrollController,
            itemCount: controller.items.length,
            itemBuilder: (context, index) {
              final childrenItem = controller.items[index]['CHILDREN'];

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: Color(0xFFDDDDDD),
                    indent: 16.0,
                    endIndent: 16.0,
                  ),
                  Container(
                    padding: const EdgeInsets.fromLTRB(16.0, 8.0, 16.0, 0),
                    child: Text(controller.items[index]['PARENT_MODULE_NAME']),
                  ),
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: Color(0xFFDDDDDD),
                    indent: 16.0,
                    endIndent: 16.0,
                  ),
                  Container(
                    padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 16.0),
                    child: Wrap(
                      spacing: 0,
                      runSpacing: 26,
                      children: List.generate(childrenItem.length, (subIndex) {
                        return FractionallySizedBox(
                          widthFactor: 0.3333333,
                          child: GestureDetector(
                            onLongPressStart: (LongPressStartDetails details) {
                              _showContextMenu(
                                context,
                                details.globalPosition,
                                index,
                                subIndex,
                              );
                            },
                            onTap: () {
                              Get.toNamed(
                                '/webapp/${childrenItem[subIndex]["ID"].toString()}',
                              );
                            },
                            child: Column(
                              children: [
                                Center(
                                  child: Image.network(
                                    childrenItem[subIndex]['FILE_IMAGE'],
                                    width: 60,
                                    height: 60,
                                    errorBuilder: (context, error, stackTrace) {
                                      return Image.asset(
                                        'assets/logo_round.png',
                                        width: 50,
                                        height: 50,
                                        fit: BoxFit.cover,
                                      );
                                    },
                                  ),
                                ),
                                Center(
                                  child: Text(
                                    childrenItem[subIndex]['FILE_NAME'],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              );
            },
          );
        }),
      ),
    );
  }

  void _showContextMenu(
    BuildContext context,
    Offset position,
    int parentIndex,
    int subIndex,
  ) async {
    final result = await showMenu(
      context: context,
      position: RelativeRect.fromLTRB(
        position.dx,
        position.dy,
        MediaQuery.of(context).size.width - position.dx,
        MediaQuery.of(context).size.height - position.dy,
      ),
      items: const [
        PopupMenuItem(
          value: 'open',
          child: ListTile(leading: Icon(Icons.pages), title: Text('打开')),
        ),
        PopupMenuItem(
          value: 'delete',
          child: ListTile(leading: Icon(Icons.delete), title: Text('删除')),
        ),
      ],
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    );

    if (!context.mounted) return;

    // 获取控制器实例处理菜单操作
    final MyAppController controller = Get.find<MyAppController>();
    if (result != null) {
      controller.handleMenuAction(result, parentIndex, subIndex);
    }
  }
}
