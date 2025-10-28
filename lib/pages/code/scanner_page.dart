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
  String? _scanResult;
  bool _hasTorch = false; // 是否有手电筒
  bool _isFlashOn = false; // 手电筒是否开启
  BarcodeCapture? _lastCapture;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // 初始化控制器（7.1.2版本正确配置）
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

    // 检查设备是否有手电筒并初始化状态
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

  // 初始化手电筒状态（7.1.2版本正确方式）
  Future<void> _initTorchState() async {
    try {
      // 尝试获取当前手电筒状态，能获取说明有手电筒
      await _controller.toggleTorch();
      await _controller.toggleTorch();
      setState(() {
        _hasTorch = true;
        _isFlashOn = false;
      });
    } catch (e) {
      // 无法获取状态说明设备没有手电筒
      setState(() {
        _hasTorch = false;
        _isFlashOn = false;
      });
    }
  }

  // 切换手电筒状态（7.1.2版本正确方式）
  Future<void> _toggleFlash() async {
    if (!_hasTorch) return;

    try {
      await _controller.toggleTorch();
      setState(() => _isFlashOn = !_isFlashOn);
    } catch (e) {
      // 处理切换失败的情况
      debugPrint('切换手电筒失败: $e');
    }
  }

  void _restartScan() {
    setState(() {
      _scanResult = null;
      _isScanning = true;
      _lastCapture = null;
    });
    _controller.start();
  }

  void _handleBarcode(BarcodeCapture capture) {
    if (!_isScanning) return;

    _lastCapture = capture;
    final barcodes = capture.barcodes;
    if (barcodes.isNotEmpty) {
      final barcode = barcodes.first;
      if (barcode.rawValue != null) {
        // setState(() {
        //   _scanResult = barcode.rawValue;
        //   _isScanning = false;
        // });
        _controller.stop();
        Get.back(result: barcode.rawValue);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('扫码'),
        centerTitle: true,
        actions: [
          if (_hasTorch)
            IconButton(
              icon: Icon(
                _isFlashOn ? Icons.flash_on : Icons.flash_off,
                color: Colors.white,
              ),
              onPressed: _toggleFlash,
            ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _handleBarcode,
            scanWindow: Rect.fromCenter(
              center: MediaQuery.of(context).size.center(Offset.zero),
              width: MediaQuery.of(context).size.width * 0.7,
              height: MediaQuery.of(context).size.width * 0.7,
            ),
            errorBuilder: (context, error) {
              return Center(
                child: Text(
                  '扫描出错: ${error}',
                  style: const TextStyle(color: Colors.red),
                ),
              );
            },
          ),

          if (_isScanning)
            const Positioned.fill(
              child: ScannerOverlay(),
            ),

          if (!_isScanning && _scanResult != null)
            Positioned.fill(
              child: Container(
                color: Colors.black54,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          '扫描结果',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: SelectableText(
                            _scanResult!,
                            style: const TextStyle(
                              color: Colors.black87,
                              fontSize: 16,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton(
                          onPressed: _restartScan,
                          child: const Text('重新扫描'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          if (_isScanning)
            const Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: EdgeInsets.only(bottom: 40),
                child: Text(
                  '请对准二维码/条形码进行扫描',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    backgroundColor: Colors.black54,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// 扫描框覆盖层
class ScannerOverlay extends StatelessWidget {
  const ScannerOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final scanArea = size.width * 0.7;

    return Stack(
      children: [
      //   Container(
      //     decoration: ShapeDecoration(
      //       shape: CustomShapeBorder(scanArea: scanArea),
      //       color: Colors.black54,
      //     ),
      //   ),

        // Positioned(
        //   top: (size.height - scanArea) / 2,
        //   left: (size.width - scanArea) / 2,
        //   width: scanArea,
        //   height: scanArea,
        //   child: Container(
        //     decoration: BoxDecoration(
        //       border: Border.all(color: Colors.blue, width: 2),
        //       borderRadius: BorderRadius.circular(8),
        //     ),
        //   ),
        // ),

        // _buildCornerMarker(
        //   top: (size.height - scanArea) / 2,
        //   left: (size.width - scanArea) / 2,
        //   isTopLeft: true,
        // ),
        // _buildCornerMarker(
        //   top: (size.height - scanArea) / 2,
        //   right: (size.width - scanArea) / 2,
        //   isTopRight: true,
        // ),
        // _buildCornerMarker(
        //   bottom: (size.height - scanArea) / 2,
        //   left: (size.width - scanArea) / 2,
        //   isBottomLeft: true,
        // ),
        // _buildCornerMarker(
        //   bottom: (size.height - scanArea) / 2,
        //   right: (size.width - scanArea) / 2,
        //   isBottomRight: true,
        // ),
      ],
    );
  }

  Widget _buildCornerMarker({
    double? top,
    double? bottom,
    double? left,
    double? right,
    bool isTopLeft = false,
    bool isTopRight = false,
    bool isBottomLeft = false,
    bool isBottomRight = false,
  }) {
    return Positioned(
      top: top,
      bottom: bottom,
      left: left,
      right: right,
      child: Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          color: Colors.blue,
          borderRadius: BorderRadius.only(
            topLeft: isTopLeft ? const Radius.circular(4) : Radius.zero,
            topRight: isTopRight ? const Radius.circular(4) : Radius.zero,
            bottomLeft: isBottomLeft ? const Radius.circular(4) : Radius.zero,
            bottomRight: isBottomRight ? const Radius.circular(4) : Radius.zero,
          ),
        ),
      ),
    );
  }
}

// 自定义扫描框形状
class CustomShapeBorder extends ShapeBorder {
  final double scanArea;

  const CustomShapeBorder({required this.scanArea});

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => Path();

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    return Path.combine(
      PathOperation.difference,
      Path()..addRect(rect),
      Path()
        ..addRRect(RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: rect.center,
            width: scanArea,
            height: scanArea,
          ),
          Radius.zero,
        ))
        ..close(),
    );
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}

  @override
  ShapeBorder scale(double t) => this;
}