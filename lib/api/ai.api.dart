import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:itv/http/http.dart';

/// AI 助手对话 API（流式）
/// 后端返回 text/plain 纯文本流（配合 AI SDK v4）
/// 地址走 http 的 baseUrl（CONFIG['apiUrl']，即 nestjs:3000 代理）
class AiApi {
  /// 流式对话：发送消息数组，返回文本块流
  /// [messages] 格式：[{role, parts: [{type, text}]}]
  static Stream<String> streamChat({
    required List<Map<String, dynamic>> messages,
  }) async* {
    try {
      final response = await http.dio.post(
        '/api/ai/chat',
        data: {'messages': messages},
        options: Options(
          responseType: ResponseType.stream,
          headers: {
            'Accept': 'text/plain; charset=utf-8',
            'Content-Type': 'application/json; charset=utf-8',
          },
        ),
      );

      final stream = response.data.stream as Stream<List<int>>;
      await for (final chunk in stream) {
        yield utf8.decode(chunk, allowMalformed: true);
      }
    } on DioException catch (e) {
      // 尝试从流式错误响应中提取文本
      if (e.response?.data != null && e.response?.data is String) {
        yield e.response!.data as String;
      } else {
        yield '\n[AI 服务暂时不可用，请稍后重试]';
      }
    } catch (e) {
      yield '\n[网络异常: $e]';
    }
  }
}
