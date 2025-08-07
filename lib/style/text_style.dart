import 'package:flutter/material.dart';

class FontStyle {
  static const tabActive = TextStyle(
    fontSize: 16,
    color: Colors.white,
    shadows: [
      Shadow(
        color: Color(0x55000000),
        offset: Offset(1, 1), // 阴影偏移量 (x, y)
        blurRadius: 2, // 模糊半径
      ),
    ],
  );
  static const tabGrey = TextStyle(fontSize: 14, color: Color(0xAFFFFFFF));
}
