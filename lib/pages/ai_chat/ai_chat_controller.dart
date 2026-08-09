import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:itv/api/ai.api.dart';

/// AI 消息模型
class AiMessage {
  final String id;
  final String role; // 'user' | 'assistant'
  final String content;
  /// 解析后的 <<<chart>>> 段列表（仅 assistant 消息）
  final List<ChartSegment> charts;

  AiMessage({
    required this.id,
    required this.role,
    required this.content,
    this.charts = const [],
  });
}

/// ECharts 图表段
class ChartSegment {
  final String chartJson; // echarts option JSON
  ChartSegment(this.chartJson);
}

/// 欢迎消息（与 PC 端 AIChatPanel 保持一致）
const _WELCOME = '你好，我是 AI 助手，有什么可以帮你？';

/// 解析 AI 回复中的 <<<chart>>> 标记
/// 格式：<<<chart>>>{JSON}<<<end>>>
final _chartBlockRe = RegExp(r'<<<chart>>>([\s\S]*?)<<<end>>>');

class AiChatController extends GetxController {
  final messages = <AiMessage>[].obs;
  final isLoading = false.obs;
  final TextEditingController textCtrl = TextEditingController();
  final ScrollController scrollCtrl = ScrollController();

  StreamSubscription<String>? _streamSub;

  @override
  void onInit() {
    super.onInit();
    // 添加欢迎消息
    messages.add(AiMessage(
      id: 'welcome',
      role: 'assistant',
      content: _WELCOME,
    ));
  }

  @override
  void onClose() {
    _streamSub?.cancel();
    textCtrl.dispose();
    scrollCtrl.dispose();
    super.onClose();
  }

  /// 发送消息
  Future<void> sendMessage() async {
    final text = textCtrl.text.trim();
    if (text.isEmpty || isLoading.value) return;
    textCtrl.clear();

    // 添加用户消息
    final userMsg = AiMessage(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      role: 'user',
      content: text,
    );
    messages.add(userMsg);
    _scrollToBottom();

    // 构建请求体（AI SDK v4 格式）
    final reqMessages = messages.map((m) {
      if (m.role == 'assistant' && m.id == 'welcome') {
        // 欢迎消息：确保格式正确
        return {
          'id': m.id,
          'role': m.role,
          'parts': [{'type': 'text', 'text': m.content}],
        };
      }
      return {
        'id': m.id,
        'role': m.role,
        'parts': [{'type': 'text', 'text': m.content}],
      };
    }).toList();

    // 开始加载
    isLoading.value = true;
    final aiMsgId = 'ai_${DateTime.now().millisecondsSinceEpoch}';
    final aiMsg = AiMessage(id: aiMsgId, role: 'assistant', content: '');
    messages.add(aiMsg);
    _scrollToBottom();

    final buffer = StringBuffer();

    try {
      final stream = AiApi.streamChat(messages: reqMessages);
      _streamSub = stream.listen(
        (chunk) {
          buffer.write(chunk);
          // 更新 AI 消息内容（实时刷新）
          final idx = messages.indexWhere((m) => m.id == aiMsgId);
          if (idx >= 0) {
            final parsed = _parseContent(buffer.toString());
            messages[idx] = AiMessage(
              id: aiMsgId,
              role: 'assistant',
              content: parsed.text,
              charts: parsed.charts,
            );
          }
          _scrollToBottom();
        },
        onDone: () {
          isLoading.value = false;
          _scrollToBottom();
        },
        onError: (e) {
          buffer.write('\n[网络异常: $e]');
          final idx = messages.indexWhere((m) => m.id == aiMsgId);
          if (idx >= 0) {
            messages[idx] = AiMessage(
              id: aiMsgId,
              role: 'assistant',
              content: buffer.toString(),
            );
          }
          isLoading.value = false;
          _scrollToBottom();
        },
        cancelOnError: false,
      );
    } catch (e) {
      buffer.write('\n[AI 服务暂时不可用，请稍后重试]');
      final idx = messages.indexWhere((m) => m.id == aiMsgId);
      if (idx >= 0) {
        messages[idx] = AiMessage(
          id: aiMsgId,
          role: 'assistant',
          content: buffer.toString(),
        );
      }
      isLoading.value = false;
      _scrollToBottom();
    }
  }

  /// 停止生成
  void stopGeneration() {
    _streamSub?.cancel();
    isLoading.value = false;
  }

  /// 清空对话
  void clear() {
    _streamSub?.cancel();
    isLoading.value = false;
    messages.clear();
    messages.add(AiMessage(
      id: 'welcome',
      role: 'assistant',
      content: _WELCOME,
    ));
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scrollCtrl.hasClients) {
        scrollCtrl.animateTo(
          scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
        );
      }
    });
  }
}

/// 解析内容：分离纯文本和 chart 段
_ParseResult _parseContent(String content) {
  final charts = <ChartSegment>[];
  final textBuf = StringBuffer();
  int cursor = 0;

  for (final match in _chartBlockRe.allMatches(content)) {
    // 匹配前的文本
    if (match.start > cursor) {
      textBuf.write(content.substring(cursor, match.start));
    }
    charts.add(ChartSegment(match.group(1)!));
    cursor = match.end;
  }

  // 剩余文本
  if (cursor < content.length) {
    textBuf.write(content.substring(cursor));
  }

  return _ParseResult(textBuf.toString(), charts);
}

class _ParseResult {
  final String text;
  final List<ChartSegment> charts;
  _ParseResult(this.text, this.charts);
}
