import 'package:flutter/material.dart';

class IForm extends StatefulWidget {
  // 使用 required 关键字标记必传参数
  const IForm({
    super.key, // 使用 super.key 的新语法
    required this.data, // 新方式：required 关键字
    required this.config,
  });

  final Map<String, dynamic> data;
  final List<Map<String, dynamic>> config;

  @override
  IFormState createState() => IFormState();
}

class IFormState extends State<IForm> {
  late Map<String, dynamic> _data;
  late List<Map<String, dynamic>> _config;

  @override
  void initState() {
    super.initState();
    _data = widget.data;
    _config = widget.config;
  }

  List<Widget> buildList(List<Map<String, dynamic>> tabLabels) {
    return tabLabels
        .asMap()
        .entries
        .map((entry) {
          // final index = entry.key;
          final itemRow = entry.value;
          print(itemRow);
          return Row(children: [
            Text(itemRow['label'])
          ]);
        }) // 为每个标签添加分隔符
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: buildList(_config));
  }
}
