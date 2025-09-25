import 'package:flutter/material.dart';
class ElButton extends StatefulWidget {
  final String text;
  final bool loading;
  final Function() onPressed;
  final Color? backgroundColor;
  const ElButton({
    super.key,
    required this.text,
    this.loading = false,
    required this.onPressed,
    this.backgroundColor = Colors.blue
  });

  @override
  ElButtonState createState() => ElButtonState();
}

class ElButtonState extends State<ElButton> {
  String _text = '';
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loading = widget.loading; // 使用widget访问StatefulWidget的属性
    _text = widget.text;
  }
  // 监听数众父组件数据变化
  @override
  void didUpdateWidget(ElButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.loading != oldWidget.loading) {
      // index 发生变化时的逻辑
      setState(() {
        _loading = widget.loading; // 同步内部状态
      });
    }

    if (widget.text != oldWidget.text) {
      // index 发生变化时的逻辑
      setState(() {
        _text = widget.text; // 同步内部状态
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: () {
        widget.onPressed();
      },
      style: ElevatedButton.styleFrom(
        backgroundColor: widget.backgroundColor ?? Colors.blue,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(4),
        ),
        elevation: 0,
      ),
      child: _loading
          ? SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          valueColor:
          AlwaysStoppedAnimation(
            Colors.white,
          ),
        ),
      )
          : Text(
        _text,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}