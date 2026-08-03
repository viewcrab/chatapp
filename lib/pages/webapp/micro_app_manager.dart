// lib/pages/webapp/micro_app_manager.dart
import 'package:universal_io/io.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'micro_app_instance.dart';

/// MicroAppManager：微应用多实例管理器（单例，与 host 路由同生命周期，非 permanent）
///
/// 职责：
/// 1. 维护 instances 列表 + activeAppId
/// 2. open(appId) 创建/切换 instance；switchTo 切前台；close 关闭单个；closeAll 全部释放
/// 3. LRU 淘汰：超过 maxInstances 时关 lastActiveAt 最早的非 active instance
/// 4. WidgetsBindingObserver：app 后台→前台时探测恢复 active instance
///
/// manager 非永久，host pop 时 GetX 调 onClose → closeAll。
/// 保活范围 = 一次 host 会话内（webview 必须在 widget tree 内才存活 JS 状态）。
class MicroAppManager extends GetxController with WidgetsBindingObserver {
  static MicroAppManager get to => Get.find();

  /// 所有运行中的微应用实例（顺序无意义，靠 activeAppId 定位前台）
  final RxList<MicroAppInstance> instances = <MicroAppInstance>[].obs;

  /// 当前前台 instance 的 appId
  final RxString activeAppId = ''.obs;

  /// instance 访问栈（末尾=最近活跃）。用于「返回上一个小程序」：
  /// 按返回键时若栈深度>1，切到上一个 instance；否则退出 host。
  final List<String> _history = [];

  /// host 是否已挂载（供 openWebapp 判断是否需要 push 新 host）
  bool hostMounted = false;

  /// 同时存活的实例上限（用户选激进值；若真机 OOM/白屏需调低到 4/3）
  int get maxInstances => Platform.isIOS ? 4 : 6;

  /// 当前前台 instance
  MicroAppInstance? get activeInstance {
    if (activeAppId.value.isEmpty) return null;
    for (final ins in instances) {
      if (ins.appId == activeAppId.value) return ins;
    }
    return null;
  }

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    closeAll();
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // 探测恢复 active instance（保守做法：仅前台 instance）
      activeInstance?.tryRecover();
    }
  }

  /// 打开/切换微应用
  /// - 已存在 → switchTo 切前台
  /// - 不存在 → 创建新 instance，加载，置前台
  Future<void> open(String appId, String appName) async {
    // 1. 已存在则切换
    for (final ins in instances) {
      if (ins.appId == appId) {
        switchTo(appId);
        return;
      }
    }

    // 2. LRU 淘汰到 maxInstances - 1，给新 instance 腾位
    while (instances.length >= maxInstances) {
      final victim = _lruVictim();
      if (victim == null) break;
      _disposeInstance(victim);
    }

    // 3. 创建并启动
    final ins = MicroAppInstance(appId: appId, appName: appName, manager: this);
    instances.add(ins);
    _history.remove(appId);
    _history.add(appId);
    activeAppId.value = appId;
    ins.start();
  }

  /// 切换前台 instance
  void switchTo(String appId) {
    if (appId == activeAppId.value) return;
    MicroAppInstance? target;
    for (final ins in instances) {
      if (ins.appId == appId) {
        target = ins;
        break;
      }
    }
    if (target == null) return;

    // 旧的 active 标记活跃（也算用过）
    activeInstance?.markActive();
    activeAppId.value = appId;
    target.markActive();
    // 访问栈：移到末尾（最近活跃）
    _history.remove(appId);
    _history.add(appId);
  }

  /// 返回上一个小程序
  /// - 栈深度>1：切到上一个 instance，返回 true
  /// - 栈深度<=1（没有上一个）：返回 false，由 host 决定退出
  bool back() {
    if (_history.length <= 1) return false;
    _history.removeLast(); // 移除当前
    final prev = _history.last;
    activeAppId.value = prev;
    activeInstance?.markActive();
    return true;
  }

  /// 关闭指定 instance（finish 消息 / 多任务面板关闭按钮调用）
  void close(String appId) {
    MicroAppInstance? ins;
    for (final e in instances) {
      if (e.appId == appId) {
        ins = e;
        break;
      }
    }
    if (ins == null) return;

    final wasActive = ins.appId == activeAppId.value;
    _disposeInstance(ins);

    if (wasActive) {
      // 选 lastActiveAt 最新的剩余 instance 切前台
      MicroAppInstance? next;
      for (final e in instances) {
        if (next == null || e.lastActiveAt.isAfter(next.lastActiveAt)) {
          next = e;
        }
      }
      if (next != null) {
        activeAppId.value = next.appId;
        next.markActive();
      } else {
        // 一个不剩，弹出 host
        activeAppId.value = '';
        Get.back();
      }
    }
  }

  /// 关闭全部 instance（host pop 时调用）
  void closeAll() {
    for (final ins in [...instances]) {
      _disposeInstance(ins);
    }
    instances.clear();
    _history.clear();
    activeAppId.value = '';
  }

  void _disposeInstance(MicroAppInstance ins) {
    ins.dispose();
    instances.remove(ins); // 触发 Obx 重建，Stack 移除其 Offstage 子树
    _history.remove(ins.appId); // 同步移除访问栈记录
  }

  /// LRU 受害者：lastActiveAt 最早，排除 active instance
  MicroAppInstance? _lruVictim() {
    MicroAppInstance? victim;
    for (final e in instances) {
      if (e.appId == activeAppId.value) continue;
      if (victim == null || e.lastActiveAt.isBefore(victim.lastActiveAt)) {
        victim = e;
      }
    }
    return victim;
  }
}
