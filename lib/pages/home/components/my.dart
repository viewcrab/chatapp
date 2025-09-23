import 'package:flutter/material.dart';
import 'package:itv/style/text_style.dart';
import 'package:itv/sql/app_sql.dart';
import 'package:go_router/go_router.dart';
import 'package:itv/utils/zipUtils.dart';
import 'package:itv/api/app.api.dart';
import 'package:itv/global/global.dart';
import 'package:itv/components/click_card.dart';
class My extends StatefulWidget {
  final bool version;
  const My({super.key, this.version = false});

  @override
  _MyState createState() => _MyState();
}

class _MyState extends State<My> with AutomaticKeepAliveClientMixin {
  @override
  void initState() {
    super.initState();
  }

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      body: Column(
        children: [
          // 顶部状态栏区域的颜色
          Container(
            color: Colors.blue, // 顶部状态栏背景色
            height: MediaQuery.of(context).padding.top,
          ),
          ClickableCard(
            title: '新闻资讯',
            subtitle: '查看最新时事新闻',
            icon: Icons.newspaper,
            onTap: () {
            },
          ),
        ],
      ),
    );
  }
}
