import 'package:flutter/material.dart';

/// 可点击的链接组件
/// 用于显示带图标和箭头的可交互列表项，常用于设置页面、菜单等场景
class ClickLink extends StatelessWidget {
  // ============ 属性定义 ============
  
  /// 链接显示的文本内容
  final String title;
  
  /// 左侧图标的Unicode代码点（使用自定义字体'AppIcon'）
  /// 如果为null，则显示 [leftIcon] 参数传入的Widget
  final int? icon;
  
  /// 点击回调函数，当用户点击链接时触发
  final VoidCallback onTap;
  
  /// 自定义左侧图标Widget，当 [icon] 为null时生效
  /// 可用于显示图片、SVG等非字体图标
  final Widget? leftIcon;
  
  /// 标题文字大小，默认16
  final double? fontSize;
  
  /// 背景颜色，默认透明
  final Color? backgroundColor;
  
  /// 内边距，默认上下10，左右16
  final EdgeInsets padding;
  
  /// 是否禁用右侧箭头，默认false（显示箭头）
  final bool disabledArrow;
  
  /// 标题文字颜色，默认 #333333
  final Color? textColor;
  
  /// 左侧图标颜色，默认灰色
  final Color? iconColor;

  // ============ 构造函数 ============
  
  const ClickLink({
    super.key,
    required this.title,        // 必填：标题
    this.icon,                  // 可选：图标代码
    required this.onTap,        // 必填：点击事件
    this.leftIcon,              // 可选：自定义图标
    this.fontSize = 16,         // 默认字体大小
    this.backgroundColor = Colors.transparent,  // 默认透明背景
    this.padding = const EdgeInsets.fromLTRB(16, 10, 16, 10),  // 默认内边距
    this.disabledArrow = false, // 默认显示箭头
    this.textColor,             // 可选：文字颜色
    this.iconColor,             // 可选：图标颜色
  });

  // ============ 构建方法 ============
  
  @override
  Widget build(BuildContext context) {
    return Material(
      // Material组件设为透明，不干扰InkWell的波纹效果
      color: Colors.transparent,
      child: InkWell(
        // 点击事件回调
        onTap: onTap,
        // 设置圆角为0，保持直角矩形
        borderRadius: BorderRadius.circular(0),
        child: Container(
          // 应用内边距
          padding: padding,
          // 设置背景色（通过Container的decoration实现）
          decoration: BoxDecoration(
            color: backgroundColor,
          ),
          child: Row(
            children: [
              // -------- 左侧图标区域 --------
              _buildLeftIcon(),
              
              // 图标与文字之间的间距
              const SizedBox(width: 16),
              
              // -------- 标题文字区域 --------
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: fontSize,
                    color: textColor ?? const Color(0xFF333333),
                  ),
                ),
              ),
              
              // -------- 右侧箭头区域 --------
              // 如果未禁用箭头，则显示向右箭头
              if (!disabledArrow)
                const Icon(
                  Icons.arrow_forward_ios,
                  color: Color(0xFFAAAAAA),
                  size: 16,
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ============ 私有辅助方法 ============
  
  /// 构建左侧图标
  /// 优先级：icon > leftIcon > 空Widget
  Widget _buildLeftIcon() {
    // 情况1：使用字体图标（通过icon参数传入Unicode代码点）
    if (icon != null) {
      return Icon(
        IconData(
          icon!,                     // 图标的Unicode代码点
          fontFamily: 'AppIcon',     // 自定义图标字体名称
          matchTextDirection: true,  // 适配文字方向（如RTL语言）
        ),
        size: 28,                    // 图标大小
        color: iconColor ?? Colors.grey,  // 图标颜色，默认灰色
      );
    } 
    // 情况2：使用自定义Widget图标（如Image、SVG等）
    else if (leftIcon != null) {
      return leftIcon!;
    } 
    // 情况3：没有任何图标，返回空占位
    else {
      return const SizedBox.shrink();
    }
  }
}