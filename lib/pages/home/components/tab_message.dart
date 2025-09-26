import 'package:flutter/material.dart';
import 'package:itv/style/text_style.dart';
import 'package:itv/sql/app_sql.dart';
import 'package:go_router/go_router.dart';
import 'package:itv/utils/zipUtils.dart';
import 'package:itv/api/app.api.dart';
import 'package:itv/global/global.dart';
import 'package:get/get.dart';

class TabMessage extends StatefulWidget {
  final List<Map<String, dynamic>> items;
  final Function() refresh;
  final int version;
  const TabMessage({
    super.key,
    required this.items,
    required this.refresh,
    this.version = 0,
  });

  @override
  _TabMessageState createState() => _TabMessageState();
}

class _TabMessageState extends State<TabMessage>
    with AutomaticKeepAliveClientMixin {
  List<Map<String, dynamic>> _items = [];
  Map<String, dynamic> dict = {};
  bool _isLoading = false;
  bool _hasMore = true;
  AppSql db = AppSql();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _items = widget.items;
    _init();
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  void didUpdateWidget(TabMessage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.items != oldWidget.items) {
      // index 发生变化时的逻辑
      setState(() {
        _items = widget.items;
      });
    }

    if (widget.version != oldWidget.version) {
      widget.refresh();
    }
  }

  // 下拉刷新
  Future<void> _refreshData() async {
    widget.refresh();
  }

  Future<void> _init() async {
    final List<String> condition = [
      "/receiveMaterialVmiNew.html",
      "/vmiReturnReceive.html",
      '/prepareExec.html',
      "/inventoryCheck.html",
      "/receiveMaterialVmiNonStand.html",
      "/vmiReturnReceiveNonStand.html",
      "/prepareExecNonStand.html",
      "/stockTaking.html",
    ];
    try {
      dict = {};
      final sqlRes = await db.getModulesView(condition);
      print(sqlRes.isEmpty);
      if (!sqlRes.isEmpty) {
        sqlRes.forEach((item) {
          Map<String, dynamic> mutableMap = Map.from(item);
          String name = mutableMap["PACKAGE_NAME"].split('html')[0] + 'html';
          mutableMap['_type'] = 'open';
          dict[name] = item;
        });
      }
      final res = await AppApi.getAppList(
        account: Global().userCode,
        orgId: Global().orgId,
      );
      if (res['success']) {
        res['data'].cast<Map<String, dynamic>>().forEach((
          Map<String, dynamic> item,
        ) {
          String name = item["PACKAGE_NAME"].split('html')[0] + 'html';
          if (dict.containsKey(name)) {
            final version = int.parse(dict[name]['FILE_VERSION']);
            final lineVersion = int.parse(item['FILE_VERSION']);
            if (lineVersion > version) {
              item['_type'] = 'download';
              dict[name] = item;
              return;
            }

            // 不存在时
            item['_type'] = 'open';
            dict[name] = item;
            return;
          }
          item['_type'] = 'download';
          dict[name] = item;
        });
      }
    } catch (e) {
      print(e);
    }
  }

  Future<void> _openApp(BuildContext context, Map<String, dynamic> item) async {
    String name = '';

    if (Global().parkCode == 'YQSDAD') {
      switch (item['type']) {
        case 1:
          name = "/receiveMaterialVmiNew.html";
          break;
        case 2:
          name = "/vmiReturnReceive.html";
          break;
        case 3:
          name = "/prepareExec.html";
          break;
        case 4:
          name = "/inventoryCheck.html";
          break;
      }
    } else {
      switch (item['type']) {
        case 1:
          name = "/receiveMaterialVmiNonStand.html";
          break;
        case 2:
          name = "/vmiReturnReceiveNonStand.html";
          break;
        case 3:
          name = "/prepareExecNonStand.html";
          break;
        case 4:
          name = "/stockTaking.html";
          break;
      }
    }

    if (dict[name]['_type'] == 'download') {
      final res = await AppApi.getApp(ID: dict[name]['ID']);
      if (res['success']) {
        await ZipUtils.extractBase64Zip(
          res['data']['FILE_BODY'],
          dict[name]['ID'].toString(),
        );
        await db.insertModule(dict[name]);
        dict[name]['_type'] = 'open';
      }
    }
    if (!mounted) return;

    final id = dict[name]['ID'].toString();
    context.push('/webapp/$id');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'message'.tr,
          style: TextStyle(color: Colors.white, fontSize: 20),
        ),
        backgroundColor: Colors.blue,
        elevation: 10,
        centerTitle: true,
      ),
      body: RefreshIndicator(
        onRefresh: _refreshData,
        child: _items.length > 0
            ? ListView.builder(
                itemCount: _items.length, // 多一个用于显示加载指示器
                itemBuilder: (context, index) {
                  // if (index == _items.length) {
                  //   return _buildLoader();
                  // }
                  return InkWell(
                    onTap: () {
                      _openApp(context, _items[index]);
                    },
                    child: Badge(
                      label: Text(_items[index]['sum'].toString()),
                      backgroundColor: Colors.red,
                      textColor: Colors.white,
                      padding: EdgeInsets.all(2),
                      isLabelVisible: true,
                      // 可以调整红点位置
                      offset: const Offset(-20, 20),
                      child: Row(
                        children: [
                          SizedBox(height: 60, width: 16),
                          Image.asset(
                            _items[index]['icon'],
                            width: 50,
                            height: 50,
                          ),
                          SizedBox(height: 60, width: 10),
                          Text(
                            _items[index]['label'],
                            style: FontStyle.largetTitle,
                          ),
                        ],
                      ),
                    ),
                  );
                  return ListTile(title: Text(_items[index]['label']));
                },
              )
            : Text('loading'),
      ),
    );
  }

  Widget _buildLoader() {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: _hasMore
            ? const CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white), // 设置颜色
                strokeWidth: 3, //
              )
            : Text("没有更多数据了", style: TextStyle(color: Colors.white)),
      ),
    );
  }
}
