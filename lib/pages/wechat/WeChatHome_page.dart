import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';

class WeChatHomePage extends StatefulWidget {
  @override
  WeChatHomePageState createState() => WeChatHomePageState();
}

class WeChatHomePageState extends State<WeChatHomePage> {
  double _startY = 0; // 记录起始 Y 坐标
  double _endY = 0; // 记录结束 Y 坐标
  DateTime? _startTime; // 记录起始时间
  DateTime? _endTime; // 记录结束时间
  final VelocityTracker _velocityTracker =
      VelocityTracker.withKind(PointerDeviceKind.touch);
  final ScrollController _scrollController = ScrollController();
  bool disabled = false; // 禁止滑动

  @override
  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_checkIfAtTop);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_checkIfAtTop);
    _scrollController.dispose();
    super.dispose();
  }

  void _checkIfAtTop() {
    if (_scrollController.offset == 0) {
      print("已滚动到顶部");
      // 执行你的逻辑（如显示“回到顶部”按钮）
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: AppBar(title: Text('Swipe to Delete')),
        body: LayoutBuilder(builder: (context, constraints) {
          final bodyHeight = constraints.maxHeight; // body 的可用高度
          final bodyWidth = constraints.maxWidth; // body 的可用宽度
          return Listener(
              onPointerDown: (_) => print('按下（不会阻止滚动）'),
              onPointerMove: (PointerMoveEvent event) {
                print('-----------------');
                print(event.position.dx);
              },
              child: Stack(
                children: [
                  Container(
                    width: bodyWidth,
                    height: bodyHeight,
                    color: Colors.red,
                  ),
                  Positioned(
                    top: 50,
                    left: 0,
                    child: Container(
                      width: bodyWidth,
                      height: bodyHeight,
                      color: Colors.blue.withOpacity(0.5),
                      child: ListView.builder(
                        physics: disabled
                            ? const NeverScrollableScrollPhysics()
                            : null,
                        controller: _scrollController,
                        itemCount: 100,
                        itemBuilder: (context, index) =>
                            ListTile(title: Text("Item $index")),
                      ),
                    ),
                  ),
                ],
              ));
        }));
  }
}
