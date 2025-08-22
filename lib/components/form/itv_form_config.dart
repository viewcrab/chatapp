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
  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [],
    );
  }
}
