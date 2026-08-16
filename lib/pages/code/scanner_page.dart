import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:get/get.dart';

class ScannerPage extends StatefulWidget {
  const ScannerPage({super.key});

  @override
  State<ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends State<ScannerPage> with WidgetsBindingObserver {
  late final MobileScannerController _controller;
  bool _isScanning = true;
  bool _hasTorch = false; // 是否有手电筒
  bool _isFlashOn = false; // 手电筒是否开启

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _controller = MobileScannerController(
      facing: CameraFacing.back,
      torchEnabled: false,
      formats: [
        BarcodeFormat.qrCode,
        BarcodeFormat.code128,
        BarcodeFormat.code39,
        BarcodeFormat.code93,
        BarcodeFormat.upcA,
        BarcodeFormat.upcE,
        BarcodeFormat.ean8,
        BarcodeFormat.ean13,
      ],
    );

    _initTorchState();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
        _controller.stop();
        break;
      case AppLifecycleState.resumed:
        if (_isScanning) {
          _controller.start();
        }
        break;
      default:
        break;
    }
  }

  Future<void> _initTorchState() async {
    try {
      // 尝试获取当前手电筒状态，能获取说明有手电筒
      await _controller.toggleTorch();
      await _controller.toggleTorch();
      if (mounted) {
        setState(() {
          _hasTorch = true;
          _isFlashOn = false;
        });
      }
    } catch (_) {
      // 无法获取状态说明设备没有手电筒
      if (mounted) {
        setState(() {
          _hasTorch = false;
          _isFlashOn = false;
        });
      }
    }
  }

  Future<void> _toggleFlash() async {
    if (!_hasTorch) return;

    try {
      await _controller.toggleTorch();
      setState(() => _isFlashOn = !_isFlashOn);
    } catch (e) {
      debugPrint('切换手电筒失败: $e');
    }
  }

  void _handleBarcode(BarcodeCapture capture) {
    if (!_isScanning) return;

    final barcodes = capture.barcodes;
    if (barcodes.isNotEmpty) {
      final barcode = barcodes.first;
      if (barcode.rawValue != null) {
        // 立即置 false，避免 onDetect 在页面 pop 前重复回调触发多次 Get.back
        _isScanning = false;
        _controller.stop();
        Get.back(result: barcode.rawValue);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 全屏相机
          MobileScanner(
            controller: _controller,
            onDetect: _handleBarcode,
            errorBuilder: (context, error) {
              return Center(
                child: Text(
                  '扫描出错: $error',
                  style: const TextStyle(color: Colors.red),
                ),
              );
            },
          ),

          // 往下扫动的扫描线
          if (_isScanning) const ScannerOverlay(),

          // 右上角关闭按钮（白色）
          Positioned(
            top: topPadding + 8,
            right: 16,
            child: _RoundButton(
              icon: Icons.close,
              onTap: () => Get.back(),
            ),
          ),

          // 手电筒按钮（底部居中）
          if (_hasTorch && _isScanning)
            Positioned(
              bottom: 40,
              left: 0,
              right: 0,
              child: Center(
                child: _RoundButton(
                  icon: _isFlashOn ? Icons.flash_on : Icons.flash_off,
                  onTap: _toggleFlash,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// 圆形按钮（半透明黑底 + 白色图标）
class _RoundButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _RoundButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.35),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(icon, color: Colors.white, size: 26),
        ),
      ),
    );
  }
}

// 扫描线覆盖层：仅一条从上往下循环扫动的线
class ScannerOverlay extends StatefulWidget {
  const ScannerOverlay({super.key});

  @override
  State<ScannerOverlay> createState() => _ScannerOverlayState();
}

class _ScannerOverlayState extends State<ScannerOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    )..repeat();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    const lineHeight = 3.0;

    return Stack(
      children: [
        // 扫描线：全屏从上往下循环扫动
        AnimatedBuilder(
          animation: _animationController,
          builder: (context, _) {
            final lineTop =
                (size.height - lineHeight) * _animationController.value;
            return Positioned(
              top: lineTop,
              left: 0,
              right: 0,
              height: lineHeight,
              child: const _ScanLine(),
            );
          },
        ),

        // 底部提示
        Positioned(
          bottom: 100,
          left: 0,
          right: 0,
          child: const Center(
            child: Text(
              '请对准二维码进行扫描',
              style: TextStyle(color: Colors.white, fontSize: 15),
            ),
          ),
        ),
      ],
    );
  }
}

// 扫描线（绿色渐变 + 光晕）
class _ScanLine extends StatelessWidget {
  const _ScanLine();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.greenAccent.withValues(alpha: 0),
            Colors.greenAccent,
            Colors.greenAccent.withValues(alpha: 0),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.greenAccent.withValues(alpha: 0.6),
            blurRadius: 8,
            spreadRadius: 1,
          ),
        ],
      ),
    );
  }
}
