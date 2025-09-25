import 'package:flutter/material.dart';
class CellBar extends StatelessWidget {
  final String title;
  final int? icon;
  final Widget? leftIcon;
  final double? fontSize;
  final Color? backgroundColor;
  final EdgeInsets padding;
  final bool disabledArrow;
  const CellBar({
    super.key,
    required this.title,
    this.icon,
    this.leftIcon,
    this.fontSize = 16,
    this.backgroundColor = Colors.transparent,
    this.padding = const EdgeInsets.fromLTRB(16, 10, 16, 10),
    this.disabledArrow = false,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: backgroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(0),
      ),
      margin: const EdgeInsets.fromLTRB(0, 0, 0, 0),
      elevation: 0,
      child: Padding(
        padding: padding,
        child: Row(
          children: [
            // 图标
            icon != null
                ? Icon(
              IconData(
                icon ?? 0, // 图标对应的 Unicode 代码点
                fontFamily: 'AppIcon',
              ),
              size: 28,
              color: Colors.grey,
            )
                : (leftIcon as Widget),
            const SizedBox(width: 16),
            // 文本内容
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontSize: fontSize, color: Color(0xFF333333))),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
