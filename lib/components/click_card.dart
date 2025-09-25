import 'package:flutter/material.dart';
class ClickableCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Function() onTap;
  final Color? backgroundColor;

  const ClickableCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    this.backgroundColor = Colors.transparent
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      // 点击跳转逻辑
      borderRadius: BorderRadius.circular(0),
      onTap: () {
        // 使用Navigator.push实现页面跳转
        onTap();
      },
      // 水波纹效果
      child: Card(
        color: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(0),
        ),
        elevation: 0,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              // 图标
              Icon(icon, size: 32, color: Colors.blue),
              const SizedBox(width: 16),
              // 文本内容
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
              // 箭头图标
              const Icon(Icons.arrow_forward_ios, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }
}