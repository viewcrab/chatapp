import 'package:flutter/material.dart';
import 'package:itv/sql/app_sql.dart';
import 'package:go_router/go_router.dart';
import 'package:itv/utils/zipUtils.dart';
import 'package:itv/api/app.api.dart';
import 'package:itv/global/global.dart';

class TabOne extends StatefulWidget {
  @override
  _TabOneState createState() => _TabOneState();
}

class _TabOneState extends State<TabOne> with RouteAware, AutomaticKeepAliveClientMixin {
  List<Map<String, dynamic>> items = [];
  bool _isLoading = false;
  bool _hasMore = true;
  AppSql db = AppSql();
  final ScrollController _scrollController = ScrollController();


  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    print('restart---------------------------------------------------');
    _refreshData();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void deactivate() {
    super.deactivate();
  }

  List<Map<String, dynamic>> categorizeByParentModule(
    List<Map<String, dynamic>> data,
    Map<String, dynamic> dict,
  ) {
    // 创建一个Map来存储分类结果，键为PARENT_MODULE_NAME，值为对应的数据列表
    Map<String, List<Map<String, dynamic>>> categorizedMap = {};

    if (data.isEmpty) {
      return data;
    }
    // 遍历原始数据
    data.forEach((item) {
      String parentModuleName = item['PARENT_MODULE_NAME'] ?? '未分类';

      // 如果该PARENT_MODULE_NAME还没有在Map中，则创建一个空列表
      if (!categorizedMap.containsKey(parentModuleName)) {
        categorizedMap[parentModuleName] = [];
      }

      Map<String, dynamic> mutableMap = Map.from(item);
      mutableMap['FILE_IMAGE'] = dict[item['ID'].toString()]['FILE_IMAGE'];
      // 将当前项添加到对应的列表中
      categorizedMap[parentModuleName]!.add(mutableMap);
    });

    // 将Map转换为所需的列表格式
    List<Map<String, dynamic>> result = [];
    categorizedMap.forEach((key, value) {
      result.add({'PARENT_MODULE_NAME': key, 'CHILDREN': value});
    });

    return result;
  }

  // 下截
  Future<void> _downApp(int index) async {
    setState(() {
      items[index]['_isLoading'] = true;
    });
    final res = await AppApi.getApp(ID: items[index]['ID']);

    if (res['success']) {
      final zip = await ZipUtils.extractBase64Zip(
        res['data']['FILE_BODY'],
        items[index]['ID'].toString(),
      );

      // db.deleteAllModules();
      final sqlres = await db.insertModule(items[index]);
      // print(sqlres);
    }
    setState(() {
      items[index]['_isLoading'] = false;
      items[index]['_type'] = 'open';
    });
  }

  // 下拉刷新
  Future<void> _refreshData() async {
    setState(() {
      _isLoading = true;
    });
    final Map<String, dynamic> DICT = {}; // 所有应用索引
    final Map<String, dynamic> TYPEDICT = {}; //类型索引
    final res = await AppApi.getAppList(
      account: Global().userCode,
      orgId: Global().orgId,
    );

    if (res['success']) {
      res['data'].cast<Map<String, dynamic>>().forEach((
        Map<String, dynamic> item,
      ) {
        DICT[item['ID'].toString()] = item;
      });
    }

    final List<Map<String, dynamic>> sqlres = await db.getAllModules();
    if (sqlres.isEmpty) return;
    final List<Map<String, dynamic>> result = categorizeByParentModule(
      sqlres,
      DICT,
    );
    setState(() {
      items = result;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refreshData,
      child: ListView.builder(
        itemCount: items.length, // 多一个用于显示加载指示器
        itemBuilder: (context, index) {
          final childrenItem = items[index]['CHILDREN'];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: EdgeInsets.fromLTRB(16.0, 8.0, 16.0, 0),
                child: Text(items[index]['PARENT_MODULE_NAME']),
              ),
              Container(
                padding: EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 16.0),
                child: Wrap(
                  spacing: 0,
                  runSpacing: 0,
                  children: List.generate(childrenItem.length, (subIndex) {
                    return FractionallySizedBox(
                      widthFactor: 0.3333333, // 33.33% - 间距
                      child: InkWell(
                        onLongPress: () {
                          print('长按事件触发');
                          // 处理长按逻辑
                        },
                        onTap: () {
                          context.push('/webapp/${childrenItem[subIndex]["ID"].toString()}');
                          print('带水波纹效果的点击');
                        },
                        splashColor: Colors.blue, // 水波纹颜色
                        highlightColor: Colors.blue, // 高亮颜色
                        child: Column(
                          children: [
                            Center(
                              child: Image.network(
                                childrenItem[subIndex]['FILE_IMAGE'],
                                width: 50,
                                height: 50,
                                errorBuilder: (context, error, stackTrace) {
                                  return Image.asset(
                                    // 加载失败时显示本地图片
                                    'assets/logo_round.png',
                                    width: 50,
                                    height: 50,
                                    fit: BoxFit.cover,
                                  );
                                },
                              ),
                            ),
                            Center(
                              child: Text(childrenItem[subIndex]['FILE_NAME']),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ],
          );
        },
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
