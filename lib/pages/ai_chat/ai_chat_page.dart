import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:fl_chart/fl_chart.dart';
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
          // 图表
          if (hasCharts)
            ...msg.charts.map((c) => _NativeChart(chartJson: c.chartJson)),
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

// ============== 原生图表渲染（fl_chart，替代 ECharts WebView） ==============

/// 多系列预设调色板（ECharts 默认色系）
const _seriesPalette = [
  Color(0xFF5470C6),
  Color(0xFF91CC75),
  Color(0xFFFAC858),
  Color(0xFFEE6666),
  Color(0xFF73C0DE),
  Color(0xFF3BA272),
  Color(0xFFFC8452),
  Color(0xFF9A60B4),
];

/// 解析后的数据点
class _DataPoint {
  final String label;
  final double value;
  final Color color;
  const _DataPoint(
      {required this.label, required this.value, required this.color});
}

/// 一个系列（对应 ECharts series[i]）
class _SeriesData {
  final String name;
  final Color color;
  final List<_DataPoint> points;
  const _SeriesData(
      {required this.name, required this.color, required this.points});
}

/// Flutter 原生图表渲染器
///
/// 解析 ECharts option JSON，转换为 fl_chart 图表。
/// 支持柱状图(bar)、折线图(line)、饼图(pie)，均支持多系列。
class _NativeChart extends StatelessWidget {
  final String chartJson;
  const _NativeChart({required this.chartJson});

  @override
  Widget build(BuildContext context) {
    final Map<String, dynamic> option;
    try {
      option = jsonDecode(chartJson) as Map<String, dynamic>;
    } catch (_) {
      return const _ChartError(msg: '图表数据格式无效');
    }

    final titleText =
        (option['title'] as Map<String, dynamic>?)?['text'] as String? ?? '';
    final seriesList =
        (option['series'] as List<dynamic>?)?.cast<Map<String, dynamic>>();
    if (seriesList == null || seriesList.isEmpty) {
      return const _ChartError(msg: '图表数据为空');
    }

    final chartType = seriesList[0]['type'] as String? ?? 'bar';
    final xLabels =
        (option['xAxis'] as Map<String, dynamic>?)?['data'] as List<dynamic>?;
    final allSeries = _parseAllSeries(seriesList, xLabels);

    if (allSeries.isEmpty || allSeries.every((s) => s.points.isEmpty)) {
      return const _ChartError(msg: '无数据可显示');
    }

    final showLegend = allSeries.length > 1;

    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.fromLTRB(8, 12, 12, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xfff0f0f0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (titleText.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 4),
              child: Text(
                titleText,
                style: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
          if (showLegend && chartType != 'pie') _buildLegend(allSeries),
          if (showLegend && chartType != 'pie')
            const SizedBox(height: 8),
          chartType == 'pie'
              ? SizedBox(height: 260, child: _buildPieChart(allSeries))
              : chartType == 'line'
                  ? SizedBox(
                      height: 260,
                      child: _buildLineChart(allSeries, xLabels),
                    )
                  : ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 400),
                      child: _buildBarChart(allSeries, xLabels),
                    ),
        ],
      ),
    );
  }

  // ---- 图例 ----

  Widget _buildLegend(List<_SeriesData> allSeries) {
    return Wrap(
      spacing: 12,
      runSpacing: 4,
      children: allSeries.map((s) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: s.color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 4),
            Text(s.name, style: const TextStyle(fontSize: 11)),
          ],
        );
      }).toList(),
    );
  }

  // ---- 数据解析 ----

  List<_SeriesData> _parseAllSeries(
    List<Map<String, dynamic>> seriesList,
    List<dynamic>? xLabels,
  ) {
    return seriesList.asMap().entries.map((entry) {
      final i = entry.key;
      final series = entry.value;
      final name =
          series['name'] as String? ?? '系列${i + 1}';
      final seriesColor = _parseHexColor(
            (series['itemStyle'] as Map<String, dynamic>?)?['color']
                as String?,
          ) ??
          _seriesPalette[i % _seriesPalette.length];
      final points = _parseOneSeries(series, xLabels, seriesColor);
      return _SeriesData(name: name, color: seriesColor, points: points);
    }).toList();
  }

  List<_DataPoint> _parseOneSeries(
    Map<String, dynamic> series,
    List<dynamic>? xLabels,
    Color seriesColor,
  ) {
    final rawData = series['data'] as List<dynamic>?;
    if (rawData == null) return [];

    return rawData.asMap().entries.map((entry) {
      final i = entry.key;
      final item = entry.value;

      double value;
      Color? color;
      String? label;

      if (item is num) {
        value = item.toDouble();
      } else if (item is Map<String, dynamic>) {
        value = (item['value'] as num).toDouble();
        color = _parseHexColor(
          (item['itemStyle'] as Map<String, dynamic>?)?['color'] as String?,
        );
        label = item['name'] as String?;
      } else {
        value = 0;
      }

      color ??= seriesColor;

      // label: 优先数据项自带 name，其次 xAxis labels
      label ??= (xLabels != null && i < xLabels.length)
          ? xLabels[i].toString()
          : '';

      return _DataPoint(label: label, value: value, color: color);
    }).toList();
  }

  // ---- 柱状图（横向分组条形图，多系列） ----

  Widget _buildBarChart(
      List<_SeriesData> allSeries, List<dynamic>? xLabels) {
    // 条数 = 分类数 × 系列数
    final categoryCount = allSeries.isNotEmpty
        ? allSeries.first.points.length
        : 0;
    if (categoryCount == 0) return const _ChartError(msg: '无数据可显示');

    // 全局最大值
    double globalMax = 0;
    for (final s in allSeries) {
      for (final p in s.points) {
        if (p.value > globalMax) globalMax = p.value;
      }
    }

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(categoryCount, (catIdx) {
          final label =
              allSeries.first.points[catIdx].label;
          return Padding(
            padding: EdgeInsets.only(bottom: catIdx < categoryCount - 1 ? 8 : 0),
            child: Row(
              children: [
                // 左侧标签
                SizedBox(
                  width: 64,
                  child: Text(
                    label,
                    style: const TextStyle(fontSize: 11),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                // 分组条形区
                Expanded(
                  child: Row(
                    children: allSeries.asMap().entries.expand((se) {
                      final si = se.key;
                      final s = se.value;
                      final dp = s.points[catIdx];
                      final ratio =
                          globalMax > 0 ? dp.value / globalMax : 0.0;
                      return [
                        if (si > 0) const SizedBox(width: 4),
                        Expanded(
                          child: Container(
                            height: 20,
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: ratio.clamp(0.0, 1.0),
                              child: Container(
                                height: 20,
                                decoration: BoxDecoration(
                                  color: dp.color,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 64,
                          child: Text(
                            '¥${dp.value.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                              color: Color(0xff555555),
                            ),
                          ),
                        ),
                      ];
                    }).toList(),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  // ---- 折线图（多系列） ----

  Widget _buildLineChart(
      List<_SeriesData> allSeries, List<dynamic>? xLabels) {
    final allLabels = allSeries.isNotEmpty
        ? allSeries.first.points.map((p) => p.label).toList()
        : <String>[];

    double globalMax = 0;
    for (final s in allSeries) {
      for (final p in s.points) {
        if (p.value > globalMax) globalMax = p.value;
      }
    }

    return LineChart(
      LineChartData(
        lineBarsData: allSeries.map((s) {
          final spots = s.points
              .asMap()
              .entries
              .map((e) => FlSpot(e.key.toDouble(), e.value.value))
              .toList();
          return LineChartBarData(
            spots: spots,
            isCurved: false,
            color: s.color,
            barWidth: 2,
            dotData: FlDotData(
              show: true,
              getDotPainter: (spot, _, __, index) {
                final color = index < s.points.length
                    ? s.points[index].color
                    : s.color;
                return FlDotCirclePainter(
                    radius: 4, color: color, strokeWidth: 0);
              },
            ),
            belowBarData: BarAreaData(show: false),
          );
        }).toList(),
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 36,
              getTitlesWidget: (value, meta) {
                final idx = value.toInt();
                if (idx < 0 || idx >= allLabels.length) {
                  return const SizedBox.shrink();
                }
                return SideTitleWidget(
                  meta: meta,
                  child: Text(allLabels[idx],
                      style: const TextStyle(fontSize: 11),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 48,
              getTitlesWidget: (value, meta) => SideTitleWidget(
                meta: meta,
                child: Text(_formatAxisValue(value),
                    style: const TextStyle(fontSize: 10, color: Colors.grey)),
              ),
            ),
          ),
          topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false)),
        ),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: globalMax > 0 ? _niceInterval(globalMax) : 1,
        ),
        borderData: FlBorderData(show: false),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (touchedSpots) {
              return touchedSpots.map((spot) {
                final si = spot.barIndex;
                final sName = si < allSeries.length
                    ? allSeries[si].name
                    : '';
                final idx = spot.x.toInt();
                final label =
                    idx < allLabels.length ? allLabels[idx] : '';
                return LineTooltipItem(
                  '$sName  $label\n¥${spot.y.toStringAsFixed(2)}',
                  const TextStyle(color: Colors.white, fontSize: 12),
                );
              }).toList();
            },
          ),
        ),
      ),
    );
  }

  // ---- 饼图（单系列，取第一个系列） ----

  Widget _buildPieChart(List<_SeriesData> allSeries) {
    final data = allSeries.first.points;
    final total = data.fold(0.0, (sum, d) => sum + d.value);

    return Row(
      children: [
        Expanded(
          flex: 3,
          child: PieChart(
            PieChartData(
              sections: data.map((d) {
                return PieChartSectionData(
                  value: d.value,
                  color: d.color,
                  showTitle: false,
                  radius: 55,
                );
              }).toList(),
              centerSpaceRadius: 0,
              sectionsSpace: 2,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 2,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: data.map((d) {
              final pct = total > 0 ? (d.value / total * 100) : 0.0;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: d.color,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        '${d.label}  ${pct.toStringAsFixed(0)}%',
                        style: const TextStyle(fontSize: 11),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

}

// ---- 公共工具函数 ----

/// 解析 hex 颜色字符串 → Color
Color? _parseHexColor(String? hex) {
  if (hex == null || hex.isEmpty) return null;
  String h = hex;
  if (h.startsWith('#')) h = h.substring(1);
  if (h.length == 6) h = 'FF$h';
  if (h.length != 8) return null;
  final n = int.tryParse(h, radix: 16);
  return n != null ? Color(n) : null;
}

/// Y 轴数值格式化
String _formatAxisValue(double v) {
  if (v >= 10000) return '${(v / 10000).toStringAsFixed(1)}万';
  if (v >= 1000) return '${(v / 1000).toStringAsFixed(1)}k';
  if (v == v.roundToDouble()) return v.toInt().toString();
  return v.toStringAsFixed(1);
}

/// 计算合适的 Y 轴刻度间隔
double _niceInterval(double maxY) {
  if (maxY <= 0) return 10;
  // 目标 4~6 条网格线
  final rough = maxY / 5;
  final magnitude = _pow10(_magnitude(rough));
  final normalized = rough / magnitude;
  final nice = normalized <= 2
      ? 2.0
      : normalized <= 5
          ? 5.0
          : 10.0;
  return nice * magnitude;
}

int _magnitude(double v) {
  if (v == 0) return 0;
  return (v.abs()).toInt().toString().length - 1;
}

double _pow10(int n) {
  double r = 1;
  for (int i = 0; i < n; i++) {
    r *= 10;
  }
  return r;
}

/// 图表错误占位
class _ChartError extends StatelessWidget {
  final String msg;
  const _ChartError({required this.msg});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 4),
      height: 60,
      decoration: BoxDecoration(
        color: const Color(0xfffff7e6),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xffffd591)),
      ),
      child: Center(
        child: Text(
          msg,
          style: const TextStyle(color: Color(0xffd48806), fontSize: 13),
        ),
      ),
    );
  }
}
