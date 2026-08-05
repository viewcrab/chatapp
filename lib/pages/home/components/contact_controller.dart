// contact_controller.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:itv/api/user.api.dart';
import 'package:itv/controllers/auth_controller.dart';
import 'message_user_controller.dart' show UserItem;

/// 通讯录控制器
/// - 分页滚动加载更多（pageSize=20）
/// - 顶部搜索框：单一关键字走后端 keyword 参数（OR 匹配 userCode/name/mobile）
/// - 搜索输入防抖 300ms
/// - 排除当前登录用户自己
class ContactController extends GetxController with GetTickerProviderStateMixin {
  /// 用户列表
  final RxList<UserItem> users = <UserItem>[].obs;

  /// 首次加载中（控制全屏 loading）
  final RxBool isLoading = false.obs;

  /// 加载更多中（控制底部 loading）
  final RxBool isLoadingMore = false.obs;

  /// 是否还有更多
  final RxBool hasMore = true.obs;

  /// 搜索关键字（响应式，用于 Clear 按钮显隐）
  final RxString keyword = ''.obs;

  /// 滚动控制器，由 view 注入并 dispose
  late final ScrollController scrollController;

  static const int _pageSize = 20;
  int _page = 1;
  Timer? _debounce;
  String _appliedKeyword = ''; // 当前生效的关键字（避免输入中途防抖被覆盖）

  @override
  void onInit() {
    super.onInit();
    scrollController = ScrollController();
    scrollController.addListener(_onScroll);
    fetchUsers(reset: true);
  }

  @override
  void onClose() {
    _debounce?.cancel();
    scrollController.removeListener(_onScroll);
    scrollController.dispose();
    super.onClose();
  }

  void _onScroll() {
    if (!scrollController.hasClients) return;
    final pos = scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 200 &&
        !isLoadingMore.value &&
        hasMore.value &&
        !isLoading.value) {
      loadMore();
    }
  }

  /// 拉取用户列表
  /// [reset] true 表示重置到第 1 页并清空列表（搜索/下拉刷新场景）
  Future<void> fetchUsers({bool reset = false}) async {
    if (reset) {
      _page = 1;
      hasMore.value = true;
    }

    final isInitial = reset && users.isEmpty;
    if (isInitial) {
      isLoading.value = true;
    } else if (reset) {
      // 搜索/刷新时不清空旧数据，避免闪烁；拿到新数据再替换
    } else {
      isLoadingMore.value = true;
    }

    try {
      final res = await UserApi.getUsers(
        page: _page,
        pageSize: _pageSize,
        keyword: _appliedKeyword.isEmpty ? null : _appliedKeyword,
      );
      final data = res['data'];
      final list = data is Map ? data['list'] : null;
      final total = data is Map ? (data['total'] ?? 0) : 0;

      if (res['code'] == 200 && list != null) {
        final currentUser = Get.find<AuthController>().userInfo;
        final currentId = currentUser?.id ?? '';
        final currentUserCode = currentUser?.userCode ?? '';

        final newItems = (list as List)
            .map((e) => UserItem.fromJson(e as Map<String, dynamic>))
            .where((u) =>
                (currentId.isEmpty || u.id != currentId) &&
                (currentUserCode.isEmpty || u.userCode != currentUserCode))
            .toList();

        if (reset) {
          users.value = newItems;
        } else {
          users.addAll(newItems);
        }
        // 当前已加载条数 >= total，或本页不足 pageSize，说明没更多了
        if (users.length >= (total is int ? total : int.tryParse(total.toString()) ?? 0) ||
            newItems.length < _pageSize) {
          hasMore.value = false;
        }
      } else {
        debugPrint('通讯录获取用户列表异常: $res');
        if (reset) users.clear();
        hasMore.value = false;
      }
    } catch (e) {
      debugPrint('通讯录获取用户列表失败: $e');
      Get.snackbar('提示', '获取用户列表失败: $e');
      if (reset) users.clear();
      hasMore.value = false;
    } finally {
      isLoading.value = false;
      isLoadingMore.value = false;
    }
  }

  /// 加载下一页
  Future<void> loadMore() async {
    if (!hasMore.value || isLoadingMore.value || isLoading.value) return;
    _page++;
    await fetchUsers(reset: false);
  }

  /// 搜索框输入回调（防抖 300ms）
  void onSearchChanged(String kw) {
    keyword.value = kw;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      _appliedKeyword = kw.trim();
      fetchUsers(reset: true);
    });
  }

  /// 清空搜索
  void clearSearch() {
    keyword.value = '';
    _appliedKeyword = '';
    _debounce?.cancel();
    fetchUsers(reset: true);
  }

  /// 下拉刷新
  Future<void> onRefresh() async {
    await fetchUsers(reset: true);
  }

  /// 点击用户进入聊天
  void openChat(UserItem user) {
    Get.toNamed('/chat', arguments: {
      'userId': user.id,
      'userName': user.name,
      'userCode': user.userCode,
    });
  }
}
