import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'dart:math';

class WeChatHomePage extends StatefulWidget {
  @override
  WeChatHomePageState createState() => WeChatHomePageState();
}

class WeChatHomePageState extends State<WeChatHomePage>
    with SingleTickerProviderStateMixin {
  late Offset _start; // 记录起始 xy 坐标
  late Offset _step;
  late Offset _end; // 记录结束 Y 坐标
  double _top = 0;
  DateTime? _startTime; // 记录起始时间
  DateTime? _endTime; // 记录结束时间
  final VelocityTracker _velocityTracker =
      VelocityTracker.withKind(PointerDeviceKind.touch);
  final ScrollController _scrollController = ScrollController();
  bool disabled = false; // 禁止滑动
  double scale = 0.5;

  late AnimationController _aniCtrl;
  late Animation<double> _scaleAnimation;
  @override
  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_checkIfAtTop);

    _aniCtrl = AnimationController(
      duration: Duration(milliseconds: 300),
      vsync: this,
    );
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
              onPointerDown: (PointerDownEvent event) {
                _start = event.position;
                _step = event.position;
                disabled = false;
              },
              onPointerMove: (PointerMoveEvent event) {
                if (_start == null) return;

                final Offset delta = event.position - _step;
                if (delta.dx.abs() > delta.dy.abs()) {
                  // 水平滑动
                  if (delta.dx > 0) {
                    print('向右滑动');
                  } else {
                    print('向左滑动');
                  }
                } else {
                  print(_top);
                  // 垂直滑动
                  if (delta.dy > 0) {
                    if (_scrollController.offset <= 0) {
                      setState(() {
                        _top = max(_top + delta.dy, 0);
                        scale = max(0.5, 0.5 + 0.5 / 400 * _top);
                        _scrollController.jumpTo(0);
                      });
                      if (_top > 0) {
                        disabled = true;
                      }
                    } else {
                      if (disabled) {
                        _scrollController
                            .jumpTo(_scrollController.offset - delta.dy.abs());
                      }
                    }
                    print('向下滑动');
                  } else {
                    if (_top > 0) {
                      setState(() {
                        _top = max(_top + delta.dy, 0);
                        _scrollController.jumpTo(0);
                        scale = max(0.5, 0.5 + 0.5 / 400 * _top);
                      });
                    } else {
                      setState(() {
                        _top = 0;
                        if (disabled) {
                          _scrollController.jumpTo(
                              _scrollController.offset + delta.dy.abs());
                        }
                      });
                    }

                    print('向上滑动');
                  }
                }
                _step = event.position;
              },
              onPointerUp: (PointerUpEvent event) {
                if (disabled) {
                  //   _scrollController.animateTo(700,
                  //       duration: Duration(milliseconds: 300),
                  //       curve: Curves.easeOut);
                }
                print(event.position.dx);
              },
              child: Stack(
                children: [
                  AnimatedBuilder(
                    animation: _aniCtrl,
                    builder: (context, child) {
                      return Transform.scale(
                          scale: scale,
                          alignment: Alignment.topCenter,
                          child: Opacity(
                            opacity: min(scale, 1),
                            child: Container(
                              width: bodyWidth,
                              height: bodyHeight,
                              color: Colors.red,
                            ),
                          ));
                    },
                  ),
                  Positioned(
                    top: _top,
                    left: 0,
                    child: Container(
                      width: bodyWidth,
                      height: bodyHeight,
                      color: Colors.blue.withOpacity(1),
                      child: ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        controller: _scrollController,
                        itemCount: 100,
                        itemBuilder: (context, index) =>
                            ListTile(title: Text("Item $index $scale")),
                      ),
                    ),
                  ),
                ],
              ));
        }));
  }
}
