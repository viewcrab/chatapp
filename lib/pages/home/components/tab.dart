import 'package:flutter/material.dart';
import '../../../style/text_style.dart';

class HomeTab extends StatefulWidget {
  // 可配置的属性
  final int index;
  final Function(int) onTab;
  final List<String> tabs;
  const HomeTab(
      {super.key, this.index = 0, required this.tabs, required this.onTab});

  @override
  State<HomeTab> createState() => _HomeTab();
}

class _HomeTab extends State<HomeTab> {
  // 内部状态
  late int _index;
  late List<String> _tabs;
  @override
  void initState() {
    super.initState();
    _index = widget.index; // 使用widget访问StatefulWidget的属性
    _tabs = widget.tabs;
  }

  // 监听数众父组件数据变化
  @override
  void didUpdateWidget(HomeTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index != oldWidget.index) {
      // index 发生变化时的逻辑
      setState(() {
        _index = widget.index; // 同步内部状态
      });
    }
  }

  List<Widget> buildTab(List<String> tabLabels) {
    return tabLabels
        .asMap()
        .entries
        .map((entry) {
          final index = entry.key;
          final tab = entry.value;
          return [
            InkWell(
                onTap: () {
                  widget.onTab(index);
                  // 添加你的点击处理逻辑
                },
                child: AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 100),
                    style: _index == index
                        ? FontStyle.tabActive
                        : FontStyle.tabGrey,
                    child: Text(tab))),
            const Text(
              '   |   ',
              style: TextStyle(color: Colors.white, fontSize: 16),
            )
          ];
        }) // 为每个标签添加分隔符
        .expand((widgets) => widgets) // 展开为单个列表
        .toList()
      ..removeLast(); // 移除最后一个多余的分隔符
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.center,
          children: buildTab(_tabs)),
    );
  }
}
