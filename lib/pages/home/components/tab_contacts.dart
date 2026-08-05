import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:itv/pages/home/components/contact_controller.dart';
import 'package:itv/pages/home/components/message_user_controller.dart'
    show UserItem;
import 'package:itv/style/text_style.dart';

/// 通讯录 Tab
/// - 顶部固定搜索框（防抖 300ms，单一关键字 OR 匹配 userCode/name/mobile）
/// - 列表分页滚动加载（pageSize=20），到底自动 loadMore
/// - 列表项样式与 TabMessage 一致，方便用户认知
class TabContacts extends GetView<ContactController> {
  const TabContacts({super.key});

  @override
  Widget build(BuildContext context) {
    Get.put(ContactController());

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'contacts'.tr,
          style: const TextStyle(color: Colors.white, fontSize: 20),
        ),
        backgroundColor: Colors.blue,
        elevation: 10,
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: _buildSearchBar(),
        ),
      ),
      body: Obx(() {
        if (controller.isLoading.value && controller.users.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (controller.users.isEmpty) {
          return ListView(
            physics: const ClampingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            children: const [
              SizedBox(
                height: 300,
                child: Center(
                  child: Text(
                    '暂无用户数据',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              ),
            ],
          );
        }

        // +1 项用于底部 loading / "没有更多了" 提示
        final itemCount = controller.users.length + 1;

        return ListView.builder(
          controller: controller.scrollController,
          physics: const ClampingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          itemCount: itemCount,
          itemBuilder: (context, index) {
            if (index < controller.users.length) {
              return _buildUserItem(controller.users[index]);
            }
            return _buildFooter();
          },
        );
      }),
    );
  }

  /// 顶部搜索框
  Widget _buildSearchBar() {
    return Container(
      color: Colors.blue,
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            const Icon(Icons.search, color: Colors.grey, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                decoration: const InputDecoration(
                  hintText: '搜索名称 / 账号 / 手机号',
                  hintStyle: TextStyle(color: Colors.grey, fontSize: 14),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(vertical: 10),
                ),
                style: const TextStyle(fontSize: 14),
                onChanged: controller.onSearchChanged,
              ),
            ),
            Obx(() => controller.keyword.value.isNotEmpty
                ? GestureDetector(
                    onTap: controller.clearSearch,
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(Icons.close,
                          color: Colors.grey, size: 18),
                    ),
                  )
                : const SizedBox.shrink()),
          ],
        ),
      ),
    );
  }

  /// 列表底部状态
  Widget _buildFooter() {
    if (controller.isLoadingMore.value) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (!controller.hasMore.value && controller.users.isNotEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(
          child: Text(
            '没有更多了',
            style: TextStyle(color: Colors.grey, fontSize: 12),
          ),
        ),
      );
    }
    return const SizedBox.shrink();
  }

  /// 构建单个用户项（样式与 TabMessage 保持一致）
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
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(user.name, style: FontStyle.largetTitle),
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
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    user.mobile ?? user.userCode,
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.grey, size: 20),
          ],
        ),
      ),
    );
  }
}
