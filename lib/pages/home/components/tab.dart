import 'package:flutter/material.dart';
import 'package:itv/style/text_style.dart';
import 'package:get/get.dart'; // 引入 GetX

class HomeTab extends StatefulWidget {
  // 可配置的属性
  final int index;
  final Function(int) onTab;
  final List<Map<String, dynamic>> tabs;
  const HomeTab({
    super.key,
    this.index = 0,
    required this.tabs,
    required this.onTab,
  });

  @override
  State<HomeTab> createState() => _HomeTab();
}

class _HomeTab extends State<HomeTab> {
  // 内部状态
  late int _index;
  late List<Map<String, dynamic>> _tabs;
  late int _version;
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
    if (widget.tabs != oldWidget.tabs) {
      // index 发生变化时的逻辑
      setState(() {
        _tabs = widget.tabs;
      });
    }
  }

  Widget tabText (String type ) {
    if(type == 'message') {
      return Text('message'.tr);
    }
    if(type == 'contacts') {
      return Text('contacts'.tr);
    }
    if(type == 'myapp') {
      return Text('myapp'.tr);
    }
    if(type == 'my') {
      return Text('my'.tr);
    }
    return Text('message'.tr);
  }

  List<Widget> buildTab(List<Map<String, dynamic>> tabLabels) {
    return tabLabels
        .asMap()
        .entries
        .map((entry) {
          final index = entry.key;
          final tab = entry.value;
          // contacts 用 Material Icons 通讯录图标，其余用 AppIcon 字体
          final IconData customIcon = tab['label'] == 'contacts'
              ? Icons.contacts_rounded
              : IconData(
                  tab['icon'], // 图标对应的 Unicode 代码点
                  fontFamily: 'AppIcon',
                );

          return [
            Expanded(
              flex: 1,
              child: Center(
                child: InkWell(
                  onTap: () {
                    widget.onTab(index);
                    // 添加你的点击处理逻辑
                  },
                  child: AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 100),
                    style: _index == index
                        ? FontStyle.tabActive
                        : FontStyle.tabGrey,
                    child: Column(
                      children: [
                        Badge(
                          label: Text(tab['sum'].toString()),
                          backgroundColor: Colors.red,
                          textColor: Colors.white,
                          padding: EdgeInsets.all(2),
                          isLabelVisible: tab['sum']>0,
                          // 可以调整红点位置
                          // offset: const Offset(20, -5),
                          child: Column(
                            children: [
                              Icon(customIcon, color:  _index == index ? Colors.blue : Color(0xFF333333)),
                              tabText(tab['label'])
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ];
        }) // 为每个标签添加分隔符
        .expand((widgets) => widgets) // 展开为单个列表
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1), // 阴影颜色
            spreadRadius: 2, // 阴影扩散半径
            blurRadius: 5, // 阴影模糊半径
            offset: Offset(0, -2), // 阴影偏移量 (x, y)
          ),
        ],
      ),
      child: SafeArea(
        minimum: const EdgeInsets.all(10), // 即使屏幕安全，也至少保留 16 像素的边距
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.center,
          children: buildTab(_tabs),
        ),
      ),
    );
  }
}
