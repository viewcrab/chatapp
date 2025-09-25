import 'package:flutter/material.dart';

class ClickLink extends StatelessWidget {
  final String title;
  final int? icon;
  final VoidCallback onTap;
  final Widget? leftIcon;
  final double? fontSize;
  final Color? backgroundColor;
  final EdgeInsets padding;
  final bool disabledArrow;
  const ClickLink({
    super.key,
    required this.title,
    this.icon,
    required this.onTap,
    this.leftIcon,
    this.fontSize = 16,
    this.backgroundColor = Colors.transparent,
    this.padding = const EdgeInsets.fromLTRB(16, 10, 16, 10),
    this.disabledArrow = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      // Material不设置颜色，使用透明的
      child: Ink(
        color: backgroundColor, // 在这里设置背景色
        child: InkWell(
          onTap: () {
            if (onTap != null) {
              onTap();
            }
          },
          child: Card(
            color: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(0),
            ),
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
                  // 箭头图标
                  disabledArrow ? Text('') : const Icon(Icons.arrow_forward_ios, color: Color(0xFFAAAAAA)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
