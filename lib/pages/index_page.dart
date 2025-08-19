import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../api/common.api.dart';
import 'package:tdesign_flutter/tdesign_flutter.dart';
// import 'package:getwidget/getwidget.dart';

class IndexPage extends StatelessWidget {
  const IndexPage({super.key});

  Widget _buildSimple(BuildContext context) {
    // 可统一修改样式
    var style = TDCellStyle(padding: const EdgeInsets.only(bottom: 0));
    return TDCellGroup(
      style: style,
      cells: [
        // 可单独修改样式
        TDCell(
            arrow: true,
            title: '数据库操作模块',
            style: TDCellStyle.cellStyle(context),
            onClick: (cell) {
              context.push('/sql');
            })
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: AppBar(
          title: const Text('自定义标题',
              style: TextStyle(color: Colors.white, fontSize: 16)),
          leading: IconButton(icon: Icon(Icons.menu), onPressed: () {}),
          actions: [
            // IconButton(
            //     icon: Icon(Icons.search), color: Colors.white, onPressed: () {}),
            IconButton(
                icon: const Icon(Icons.share),
                color: Colors.white,
                onPressed: () {}),
            PopupMenuButton<String>(
              position: PopupMenuPosition.under,
              child: const IconButton(
                icon: Icon(Icons.menu),
                color: Colors.white,
                onPressed: null, // 必须设为null，由PopupMenuButton接管点击
              ),
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'settings',
                  child: Text('设置'),
                ),
                const PopupMenuItem(
                  value: 'logout',
                  child: Text('退出登录'),
                ),
              ],
            )
          ],
          backgroundColor: Colors.blue,
          elevation: 10,
          centerTitle: true,
        ),
        body: SingleChildScrollView(
          child: _buildSimple(context),
        ));
  }
}
