// mini_program_pull_down.dart
// 微信风格的下拉小程序抽屉：在可滚动内容顶部下拉超过阈值后，
// 弹出展示「我使用的小程序」的抽屉面板，带有微信风格的过渡动画
// （阻尼下拉、弹簧回弹、底层内容 1:1 跟随下移、变暗遮罩）。
//
// 使用方式：
//   MiniProgramPullDown(child: YourScrollableContent());
//
// 注意：被包裹的列表请使用 ClampingScrollPhysics（到顶后停止并持续产生
// OverscrollNotification），否则在 BouncingScrollPhysics 下顶部下拉产生的是
// ScrollUpdateNotification（pixels<0），松手后列表会弹回，与本组件动画冲突。
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:get/get.dart';
import 'my_app_controller.dart';
import 'package:itv/pages/webapp/webapp_entry.dart';
import 'package:itv/utils/long_press_menu.dart';

class MiniProgramPullDown extends StatefulWidget {
  final Widget child;

  /// 触发抽屉打开的下拉阈值（像素，原始下拉量，未含阻尼）
  final double triggerThreshold;

  const MiniProgramPullDown({
    super.key,
    required this.child,
    this.triggerThreshold = 120,
  });

  @override
  State<MiniProgramPullDown> createState() => _MiniProgramPullDownState();
}

class _MiniProgramPullDownState extends State<MiniProgramPullDown>
    with TickerProviderStateMixin {
  late final AnimationController _controller;
  // 用户手势下拉进度（0~1，1=完全展开），手势过程中使用
  double _gestureProgress = 0.0;
  bool _isPulling = false;
  // 累计下拉距离（阻尼前），用于阻尼计算
  double _accumulatedPull = 0.0;

  /// 抽屉高度：屏幕高度 - AppBar（状态栏 + kToolbarHeight）- 底部安全区
  /// 这样底层下移后 AppBar 刚好贴近屏幕底部可见（"只显示头部高度"）
  double get _drawerHeight {
    final m = MediaQuery.of(context);
    final reserved =
        m.padding.top + kToolbarHeight + m.padding.bottom;
    return m.size.height - reserved;
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
      value: 0.0,
    );
    // 在 initState 中懒注册 MyAppController，避免在 build 方法中
    // 反复 Get.put 触发 onInit 导致调试服务异常。
    // fenix: true 保证实例被销毁后再次 Get.find 时自动重建。
    if (!Get.isRegistered<MyAppController>()) {
      Get.lazyPut(() => MyAppController(), fenix: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// 处理滚动通知：检测顶部下拉与松手
  /// 增加方向判断：水平滑动（如切换 TabBarView 页面）时忽略顶部下拉，
  /// 只有明确向下滑才触发小程序抽屉。
  bool _onScroll(ScrollNotification notification) {
    // 动画进行中不响应
    if (_controller.isAnimating) return false;
    // 抽屉已完全打开且不在手势中，不响应列表过滚动
    if (_controller.value >= 1.0 && !_isPulling) return false;

    // 1) 顶部下拉检测（ClampingScrollPhysics 持续产生 OverscrollNotification）
    if (notification is OverscrollNotification &&
        notification.overscroll < 0) {
      // 方向判断：从 dragDetails.delta 判断用户主要滑动方向
      // dx 为主 → 水平滑（切换 Tab），忽略下拉
      // dy 为主 → 垂直滑（下拉抽屉），正常处理
      final dragDetails = notification.dragDetails;
      if (dragDetails != null) {
        final dx = dragDetails.delta.dx.abs();
        final dy = dragDetails.delta.dy.abs();
        if (dx > dy) {
          // 水平滑动占主导，不触发下拉抽屉
          return false;
        }
      }
      _isPulling = true;
      _accumulatedPull += -notification.overscroll;
      final double damped = _applyDamping(_accumulatedPull);
      setState(() {
        _gestureProgress = (damped / _drawerHeight).clamp(0.0, 1.0);
      });
    }
    // 2) 松手检测：滚动结束（ClampingScrollPhysics 到顶后停止即触发）
    else if (notification is ScrollEndNotification && _isPulling) {
      _onPullEnd();
    }
    return false;
  }

  /// 应用阻尼：拉得越多越费力（模拟微信弹性手感）
  double _applyDamping(double pull) {
    return pull * (1 - pull / (pull + 240));
  }

  /// 用户松手：根据是否超过阈值决定打开或关闭
  void _onPullEnd() {
    if (!_isPulling) return;
    final double current = _gestureProgress.clamp(0.0, 1.0);
    _isPulling = false;
    _accumulatedPull = 0.0;
    final double thresholdProgress =
        (widget.triggerThreshold / _drawerHeight).clamp(0.0, 1.0);
    final double target = current >= thresholdProgress ? 1.0 : 0.0;
    // 关键：把动画起点同步到松手时的位置，避免渲染跳变
    _controller.value = current;
    _animateTo(target);
  }

  /// 用弹簧物理动画到目标进度
  void _animateTo(double target) {
    final SpringDescription spring = SpringDescription.withDampingRatio(
      mass: 1.0,
      stiffness: 240.0,
      ratio: 0.72,
    );
    final SpringSimulation sim =
        SpringSimulation(spring, _controller.value, target, 0.0);
    _controller.animateWith(sim);
  }

  void _close() {
    if (_controller.value <= 0.0) return;
    _animateTo(0.0);
  }

  /// 向上/下拖动调整抽屉进度（背景遮罩与抽屉面板共用）
  /// delta.dy<0 向上滑 → 关闭；delta.dy>0 向下滑 → 打开更多
  void _onCloseVerticalDrag(DragUpdateDetails details) {
    // 1:1 跟随手指移动
    _controller.value =
        (_controller.value + details.delta.dy / _drawerHeight)
            .clamp(0.0, 1.0);
  }

  void _onCloseDragEnd() {
    final double target = _controller.value > 0.5 ? 1.0 : 0.0;
    _animateTo(target);
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          // 手势过程中用 _gestureProgress，动画过程中用 _controller.value
          final double p = (_isPulling ? _gestureProgress : _controller.value)
              .clamp(0.0, 1.0);
          final double releasedProgress = _gestureProgress.clamp(0.0, 1.0);
          final bool pastThreshold =
              releasedProgress * _drawerHeight >= widget.triggerThreshold;
          // 提示气泡：仅手势过程中显示
          final double hintOpacity = _isPulling ? 1.0 : 0.0;

          return Stack(
            children: [
              // 1) 底层内容：1:1 跟随手指下移（含 AppBar），并轻微缩放
              //    下移量 = p * drawerHeight，露出顶部空间给抽屉
              Transform.translate(
                offset: Offset(0, p * _drawerHeight),
                child: Transform.scale(
                  scale: 1.0 - p * 0.04,
                  child: widget.child,
                ),
              ),
              // 2) 暗色遮罩：点击关闭 + 向上滑关闭（背景上滑手势）
              if (p > 0.001)
                Positioned.fill(
                  child: IgnorePointer(
                    ignoring: p < 0.5,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _close,
                      onVerticalDragUpdate: _onCloseVerticalDrag,
                      onVerticalDragEnd: (_) => _onCloseDragEnd(),
                      child: Container(
                        color: Colors.black
                            .withValues(alpha: p.clamp(0.0, 1.0) * 0.45),
                      ),
                    ),
                  ),
                ),
              // 3) 抽屉面板（从屏幕顶部下滑出现，正好填充底层让出的空间）
              Positioned(
                left: 0,
                right: 0,
                top: -_drawerHeight + p * _drawerHeight,
                height: _drawerHeight,
                child: GestureDetector(
                  onVerticalDragUpdate: _onCloseVerticalDrag,
                  onVerticalDragEnd: (_) => _onCloseDragEnd(),
                  child: Material(
                    color: Colors.transparent,
                    child: _buildDrawer(),
                  ),
                ),
              ),
              // 4) 拖动过程中的顶部提示气泡
              if (_isPulling)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: SafeArea(
                    child: Center(
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 120),
                        opacity: hintOpacity,
                        child: Container(
                          margin: const EdgeInsets.only(top: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            pastThreshold
                                ? '释放查看使用过的小程序'
                                : '下拉查看使用过的小程序',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  /// 构建抽屉面板内容
  Widget _buildDrawer() {
    return ClipRRect(
      borderRadius: const BorderRadius.only(
        bottomLeft: Radius.circular(16),
        bottomRight: Radius.circular(16),
      ),
      child: Container(
        color: const Color(0xfff7f7f7),
        child: Column(
          children: [
            _buildHeader(),
            const Divider(height: 1, thickness: 0.5, color: Color(0xffe0e0e0)),
            Expanded(child: _buildMiniProgramGrid()),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(
          child: Container(
            margin: const EdgeInsets.only(top: 8, bottom: 6),
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade400,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                '我使用的小程序',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Color(0xff222222),
                ),
              ),
              GestureDetector(
                onTap: _close,
                child: const Padding(
                  padding: EdgeInsets.all(6),
                  child: Icon(Icons.close, size: 18, color: Color(0xff888888)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// 复用 MyAppController 的常用应用数据，平铺成单一列表展示
  Widget _buildMiniProgramGrid() {
    // initState 中已懒注册，这里直接 find（首次访问时才实例化、拉取数据）
    final MyAppController controller = Get.find<MyAppController>();

    return Obx(() {
      final favorites = controller.favorites;

      if (favorites.isEmpty) {
        return const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              '暂无常用小程序',
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
          ),
        );
      }

      return GridView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        physics: const BouncingScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 4,
          mainAxisSpacing: 14,
          crossAxisSpacing: 4,
          childAspectRatio: 0.82,
        ),
        itemCount: favorites.length,
        itemBuilder: (context, index) {
          final fav = favorites[index];
          final appId = fav['app_id']?.toString() ?? '';
          final appName = fav['app_name']?.toString() ?? '';
          final iconUrl = controller.iconUrl(fav['icon_file_id']?.toString());
          return GestureDetector(
            onTap: () {
              _close();
              openWebapp(appId, appName);
            },
            onLongPress: () {
              _close();
              showAppLongPressMenu(context, fav);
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
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xff333333),
                  ),
                ),
              ],
            ),
          );
        },
      );
    });
  }
}
