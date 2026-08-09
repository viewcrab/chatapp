import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'ai_chat_controller.dart';

/// AI 助手聊天页面（复刻 PC 端 AIChatPanel 功能）
///
/// 功能：
/// - 流式对话（后端返回纯文本流，前端实时渲染）
/// - 消息气泡（用户靠右蓝底，AI 靠左白底）
/// - ECharts 图表段渲染（<<<chart>>>{JSON}<<<end>>>）
/// - 欢迎消息、清空对话、停止生成
class AiChatPage extends StatefulWidget {
  const AiChatPage({super.key});

  @override
  State<AiChatPage> createState() => _AiChatPageState();
}

class _AiChatPageState extends State<AiChatPage> {
  late final AiChatController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(AiChatController());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xfff7f7f7),
      appBar: AppBar(
        backgroundColor: Colors.blue,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Get.back(),
        ),
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.smart_toy_outlined, color: Colors.white, size: 22),
            SizedBox(width: 8),
            Text(
              'AI 助手',
              style: TextStyle(color: Colors.white, fontSize: 18),
            ),
          ],
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.white, size: 22),
            tooltip: '清空对话',
            onPressed: () => _confirmClear(),
          ),
        ],
      ),
      body: Column(
        children: [
          // 消息列表
          Expanded(
            child: Obx(() => ListView.builder(
              controller: controller.scrollCtrl,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              itemCount: controller.messages.length,
              itemBuilder: (_, idx) =>
                  _MessageBubble(msg: controller.messages[idx]),
            )),
          ),

          // 底部输入区
          _buildInputBar(),
        ],
      ),
    );
  }

  /// 底部输入栏
  Widget _buildInputBar() {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xfff0f0f0))),
      ),
      padding: EdgeInsets.fromLTRB(12, 8, 12, MediaQuery.of(context).padding.bottom + 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: controller.textCtrl,
              maxLines: 4,
              minLines: 1,
              maxLength: 5000,
              decoration: InputDecoration(
                hintText: '向 AI 提问...',
                hintStyle: const TextStyle(color: Colors.grey, fontSize: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: const BorderSide(color: Color(0xffe0e0e0)),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                isDense: true,
                counterText: '',
              ),
              style: const TextStyle(fontSize: 14),
              textInputAction: TextInputAction.newline,
            ),
          ),
          const SizedBox(width: 8),
          Obx(() => controller.isLoading.value
              ? GestureDetector(
                  onTap: controller.stopGeneration,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Icon(Icons.stop, color: Colors.red.shade400, size: 22),
                  ),
                )
              : GestureDetector(
                  onTap: controller.sendMessage,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.blue,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                  ),
                ),
          ),
        ],
      ),
    );
  }

  void _confirmClear() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清空对话'),
        content: const Text('确定要清空当前 AI 对话吗？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          TextButton(
            onPressed: () {
              controller.clear();
              Navigator.pop(ctx);
            },
            child: const Text('确定', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}

/// 消息气泡组件
class _MessageBubble extends StatelessWidget {
  final AiMessage msg;
  const _MessageBubble({required this.msg});

  @override
  Widget build(BuildContext context) {
    final isUser = msg.role == 'user';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser) _avatar(isUser),
          if (!isUser) const SizedBox(width: 8),
          Flexible(
            child: _buildBubble(isUser),
          ),
          if (isUser) const SizedBox(width: 8),
          if (isUser) _avatar(isUser),
        ],
      ),
    );
  }

  Widget _avatar(bool isUser) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: isUser ? const Color(0xffe6f4ff) : const Color(0xfff0f0f0),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Icon(
        isUser ? Icons.person : Icons.smart_toy_outlined,
        size: 18,
        color: isUser ? const Color(0xff1677ff) : const Color(0xff52c41a),
      ),
    );
  }

  Widget _buildBubble(bool isUser) {
    final hasCharts = msg.charts.isNotEmpty;
    final displayText = _stripChartMarkers(msg.content);

    return Container(
      constraints: const BoxConstraints(maxWidth: double.infinity),
      decoration: BoxDecoration(
        color: isUser ? const Color(0xff1677ff) : Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(8),
          topRight: const Radius.circular(8),
          bottomLeft: isUser ? const Radius.circular(8) : Radius.zero,
          bottomRight: isUser ? Radius.zero : const Radius.circular(8),
        ),
        border: isUser ? null : Border.all(color: const Color(0xfff0f0f0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 文本内容
          if (displayText.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(10),
              child: SelectableText(
                displayText,
                style: TextStyle(
                  color: isUser ? Colors.white : const Color(0xff1f1f1f),
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ),
          // ECharts 图表
          if (hasCharts)
            ...msg.charts.map((c) => _ChartView(chartJson: c.chartJson)),
          // 等待提示（AI 正在思考但还没输出内容）
          if (!isUser && displayText.isEmpty && msg.charts.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'AI 正在思考...',
                style: TextStyle(color: Colors.grey, fontSize: 13, fontStyle: FontStyle.italic),
              ),
            ),
        ],
      ),
    );
  }

  /// 去除原始内容中的 <<<chart>>> 标记（chart 已由 charts 列表单独渲染）
  String _stripChartMarkers(String content) {
    return content.replaceAll(RegExp(r'<<<chart>>>[\s\S]*?<<<end>>>'), '').trim();
  }
}

/// ECharts 图表渲染器（WebView 注入 echarts CDN）
class _ChartView extends StatefulWidget {
  final String chartJson;
  const _ChartView({required this.chartJson});

  @override
  State<_ChartView> createState() => _ChartViewState();
}

class _ChartViewState extends State<_ChartView> {
  WebViewController? _controller;
  static const _chartHeight = 320.0;

  @override
  void initState() {
    super.initState();
    _initWebView();
  }

  void _initWebView() {
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0x00ffffff))
      ..loadHtmlString(_buildChartHtml(widget.chartJson));
  }

  String _buildChartHtml(String optionJson) {
    // 安全嵌入 JSON：
    // 1. 先解析校验 JSON 合法性
    // 2. 用 jsonEncode 重新序列化（确保无非法字符）
    // 3. 转义供 JS 单引号字符串内嵌入
    String safeJson;
    try {
      final parsed = jsonDecode(optionJson);
      safeJson = jsonEncode(parsed);
    } catch (_) {
      // JSON 解析失败时直接使用原始字符串（兜底）
      safeJson = optionJson;
    }
    final escaped = safeJson
        .replaceAll('\\', '\\\\')
        .replaceAll("'", "\\'");

    return '''
<!DOCTYPE html>
<html>
<head>
<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no">
<style>*{margin:0;padding:0;box-sizing:border-box}body{background:transparent}#chart{width:100%;height:${_chartHeight}px}.err{display:flex;align-items:center;justify-content:center;height:${_chartHeight}px;color:#999;font-size:13px;font-family:sans-serif}</style>
</head>
<body>
<div id="chart"></div>
<script>
// 延迟初始化：等待 CDN 脚本加载完成，最多重试 30 次（3 秒）
(function(){
  var retries = 0;
  var maxRetries = 30;

  function tryInit() {
    if (typeof echarts === 'undefined') {
      if (++retries < maxRetries) {
        setTimeout(tryInit, 100);
      } else {
        document.getElementById('chart').innerHTML = '<div class="err">ECharts 加载超时，请检查网络</div>';
      }
      return;
    }

    try {
      var option = JSON.parse('$escaped');
      var dom = document.getElementById('chart');
      // 确保 DOM 已就绪且尺寸有效
      if (!dom || dom.clientWidth === 0) {
        setTimeout(tryInit, 50);
        return;
      }
      var chart = echarts.init(dom);
      chart.setOption(option);
      window.addEventListener('resize', function(){ chart.resize(); });
    } catch(e) {
      document.getElementById('chart').innerHTML = '<div class="err">图表渲染失败: ' + e.message + '</div>';
    }
  }

  // 优先通过 script onload 触发（CDN 已加载时立即执行），同时启动重试兜底
  tryInit();
})();
</script>
</body>
</html>
''';
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: _chartHeight,
      child: WebViewWidget(controller: _controller!),
    );
  }
}
