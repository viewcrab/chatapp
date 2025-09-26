import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> with WidgetsBindingObserver {
  MobileScannerController cameraController = MobileScannerController(
    // 支持所有条码格式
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
    detectionSpeed: DetectionSpeed.normal,
    autoStart: false,
  );

  bool isPermissionGranted = false;
  bool isScanning = false;
  Barcode? barcode;
  bool isFlashOn = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkCameraPermission();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    cameraController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    switch (state) {
      case AppLifecycleState.resumed:
        if (isPermissionGranted) {
          cameraController.start();
        }
        break;
      case AppLifecycleState.paused:
        cameraController.stop();
        break;
      default:
        break;
    }
  }

  Future<void> _checkCameraPermission() async {
    final status = await Permission.camera.request();
    if (mounted) {
      setState(() {
        isPermissionGranted = status == PermissionStatus.granted;
      });

      if (isPermissionGranted) {
        await cameraController.start();
        setState(() {
          isScanning = true;
        });
      }
    }
  }

  void _onDetect(BarcodeCapture capture) {
    if (!isScanning) return;

    final List<Barcode> barcodes = capture.barcodes;
    if (barcodes.isNotEmpty) {
      setState(() {
        barcode = barcodes.first;
        isScanning = false;
      });

      // 停止扫描
      cameraController.stop();

      // 显示扫描结果
      _showResultDialog(barcode!);
    }
  }

  void _showResultDialog(Barcode barcode) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('扫描结果'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('内容: ${barcode.rawValue ?? "无法识别"}'),
            const SizedBox(height: 8),
            Text('格式: ${_getBarcodeFormat(barcode.format)}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              setState(() {
                isScanning = true;
                barcode = null;
              });
              cameraController.start();
            },
            child: const Text('继续扫描'),
          ),
        ],
      ),
    );
  }

  String _getBarcodeFormat(BarcodeFormat format) {
    switch (format) {
      case BarcodeFormat.qrCode:
        return '二维码 (QR Code)';
      case BarcodeFormat.code128:
        return 'Code 128';
      case BarcodeFormat.code39:
        return 'Code 39';
      case BarcodeFormat.code93:
        return 'Code 93';
      case BarcodeFormat.upcA:
        return 'UPC-A';
      case BarcodeFormat.upcE:
        return 'UPC-E';
      case BarcodeFormat.ean8:
        return 'EAN-8';
      case BarcodeFormat.ean13:
        return 'EAN-13';
      default:
        return '未知格式';
    }
  }

  Future<void> _toggleFlash() async {
    if (await cameraController.hasTorch()) {
      setState(() {
        isFlashOn = !isFlashOn;
      });
      cameraController.toggleTorch();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('条码扫描器'),
        actions: [
          IconButton(
            icon: Icon(isFlashOn ? Icons.flash_on : Icons.flash_off),
            onPressed: _toggleFlash,
          ),
        ],
      ),
      body: _buildScannerBody(),
    );
  }

  Widget _buildScannerBody() {
    if (!isPermissionGranted) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('需要相机权限才能使用扫描功能'),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _checkCameraPermission,
              child: const Text('授予权限'),
            ),
          ],
        ),
      );
    }

    return Stack(
      children: [
        MobileScanner(
          controller: cameraController,
          onDetect: _onDetect,
          errorBuilder: (context, error, child) {
            return Center(
              child: Text(
                '相机错误: $error',
                style: const TextStyle(color: Colors.red),
              ),
            );
          },
        ),
        // 扫描框
        _buildScannerOverlay(),
        // 扫描提示
        Positioned(
          bottom: 50,
          left: 0,
          right: 0,
          child: const Center(
            child: Text(
              '将条码对准扫描框',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                backgroundColor: Colors.black54,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildScannerOverlay() {
    return IgnorePointer(
      child: Container(
        decoration: ShapeDecoration(
          shape: _ScannerOverlayShape(
            borderColor: Colors.blue,
            borderWidth: 2,
            borderRadius: 12,
            cutOutSize: MediaQuery.of(context).size.width * 0.7,
          ),
        ),
      ),
    );
  }
}

class _ScannerOverlayShape extends ShapeBorder {
  final Color borderColor;
  final double borderWidth;
  final double borderRadius;
  final double cutOutSize;

  const _ScannerOverlayShape({
    required this.borderColor,
    required this.borderWidth,
    required this.borderRadius,
    required this.cutOutSize,
  });

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) {
    return Path()
      ..fillType = PathFillType.evenOdd
      ..addPath(getOuterPath(rect), Offset.zero)
      ..addRect(Rect.fromCenter(
        center: rect.center,
        width: cutOutSize,
        height: cutOutSize,
      ));
  }

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    return Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(borderRadius)));
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    final backgroundPaint = Paint()
      ..color = Colors.black54
      ..style = PaintingStyle.fill;

    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = borderWidth;

    // 绘制半透明背景
    canvas.drawPath(getOuterPath(rect), backgroundPaint);

    // 绘制扫描框
    final cutOutRect = Rect.fromCenter(
      center: rect.center,
      width: cutOutSize,
      height: cutOutSize,
    );

    // 绘制边框
    canvas.drawRRect(
      RRect.fromRectAndRadius(cutOutRect, Radius.circular(borderRadius)),
      borderPaint,
    );

    // 绘制四个角
    const cornerLength = 20;
    final cornerPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;

    // 左上角
    canvas.drawLine(
      cutOutRect.topLeft,
      cutOutRect.topLeft + Offset(0, cornerLength),
      cornerPaint,
    );
    canvas.drawLine(
      cutOutRect.topLeft,
      cutOutRect.topLeft + Offset(cornerLength, 0),
      cornerPaint,
    );

    // 右上角
    canvas.drawLine(
      cutOutRect.topRight,
      cutOutRect.topRight + Offset(0, cornerLength),
      cornerPaint,
    );
    canvas.drawLine(
      cutOutRect.topRight,
      cutOutRect.topRight - Offset(cornerLength, 0),
      cornerPaint,
    );

    // 左下角
    canvas.drawLine(
      cutOutRect.bottomLeft,
      cutOutRect.bottomLeft - Offset(0, cornerLength),
      cornerPaint,
    );
    canvas.drawLine(
      cutOutRect.bottomLeft,
      cutOutRect.bottomLeft + Offset(cornerLength, 0),
      cornerPaint,
    );

    // 右下角
    canvas.drawLine(
      cutOutRect.bottomRight,
      cutOutRect.bottomRight - Offset(0, cornerLength),
      cornerPaint,
    );
    canvas.drawLine(
      cutOutRect.bottomRight,
      cutOutRect.bottomRight - Offset(cornerLength, 0),
      cornerPaint,
    );
  }

  @override
  ShapeBorder scale(double t) {
    return _ScannerOverlayShape(
      borderColor: borderColor,
      borderWidth: borderWidth * t,
      borderRadius: borderRadius * t,
      cutOutSize: cutOutSize * t,
    );
  }
}
