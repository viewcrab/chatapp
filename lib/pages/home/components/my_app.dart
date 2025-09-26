import 'package:flutter/material.dart';
import 'package:itv/sql/app_sql.dart';
import 'package:go_router/go_router.dart';
import 'package:itv/utils/zipUtils.dart';
import 'package:itv/api/app.api.dart';
import 'package:itv/global/global.dart';
import 'package:get/get.dart'; // 引入 GetX
class MyApp extends StatefulWidget {
  final bool version;
  const MyApp({super.key, this.version = false});

  @override
  _MyAppState createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with AutomaticKeepAliveClientMixin {
  List<Map<String, dynamic>> items = [];
  bool _isLoading = false;
  bool _hasMore = true;
  AppSql db = AppSql();
  final ScrollController _scrollController = ScrollController();
  late bool _version;

  @override
  bool get wantKeepAlive => true; // tab切换时保留状态，不刷新，不用这个会重新初始化  AutomaticKeepAliveClientMixin

  @override
  void initState() {
    super.initState();
    _version = widget.version;
    _refreshData();
  }

  @override
  void didUpdateWidget(MyApp oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.version != oldWidget.version) {
      print('-------刷新----------');
      _refreshData();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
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
    final List<Map<String, dynamic>> sqlres = await db.getAllModules();
    if (sqlres.isEmpty) {
      setState(() {
        _isLoading = false;
      });
      return;
    }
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

  void _showContextMenu(
    BuildContext context,
    Offset position,
    int index,
    int subIndex,
  ) async {
    final result = await showMenu(
      context: context,
      // 菜单位置：根据长按坐标调整
      position: RelativeRect.fromLTRB(
        position.dx,
        position.dy,
        MediaQuery.of(context).size.width - position.dx,
        MediaQuery.of(context).size.height - position.dy,
      ),
      // 菜单项目
      items: [
        const PopupMenuItem(
          value: 'open',
          child: ListTile(leading: Icon(Icons.pages), title: Text('打开')),
        ),
        const PopupMenuItem(
          value: 'delete',
          child: ListTile(leading: Icon(Icons.delete), title: Text('删除')),
        ),
      ],
      // 菜单形状
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    );

    // 处理菜单选择结果
    if (!mounted) return;
    if (result == 'open') {
      context.push(
        '/webapp/${items[index]['CHILDREN'][subIndex]["ID"].toString()}',
      );
    }

    if (result == 'delete') {
      await db.deleteModule(items[index]['CHILDREN'][subIndex]["ID"]);
      setState(() {
        if (items[index]['CHILDREN'].length == 1) {
          items.removeAt(index);
          return;
        }
        items[index]['CHILDREN'].removeAt(subIndex);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          '我的应用',
          style: TextStyle(color: Colors.white, fontSize: 16),
        ),

        actions: [
          IconButton(
            icon: Icon(Icons.menu),
            color: Colors.white,
            onPressed: () {
             Get.toNamed('/appshop');
            }, // 必须设为null，由PopupMenuButton接管点击
          ),
        ],
        backgroundColor: Colors.blue,
        elevation: 10,
        centerTitle: true,
      ),
      body: RefreshIndicator(
        onRefresh: _refreshData,
        child: items.length > 0
            ? ListView.builder(
                itemCount: items.length, // 多一个用于显示加载指示器
                itemBuilder: (context, index) {
                  final childrenItem = items[index]['CHILDREN'];
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Divider(
                        // 这里使用 Divider
                        height: 1, // 分隔线区域的高度
                        thickness: 1, // 分隔线的粗细
                        color: Color(0xFFDDDDDD), // 分隔线的颜色
                        indent: 16.0, // 可选：分隔线起始缩进
                        endIndent: 16.0, // 可选：分隔线结束缩进
                      ),
                      Container(
                        padding: EdgeInsets.fromLTRB(16.0, 8.0, 16.0, 0),
                        child: Text(items[index]['PARENT_MODULE_NAME']),
                      ),
                      const Divider(
                        // 这里使用 Divider
                        height: 1, // 分隔线区域的高度
                        thickness: 1, // 分隔线的粗细
                        color: Color(0xFFDDDDDD), // 分隔线的颜色
                        indent: 16.0, // 可选：分隔线起始缩进
                        endIndent: 16.0, // 可选：分隔线结束缩进
                      ),
                      Container(
                        padding: EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 16.0),
                        child: Wrap(
                          spacing: 0,
                          runSpacing: 26,
                          children: List.generate(childrenItem.length, (
                            subIndex,
                          ) {
                            return FractionallySizedBox(
                              widthFactor: 0.3333333, // 33.33% - 间距
                              child: GestureDetector(
                                onLongPressStart:
                                    (LongPressStartDetails details) {
                                      final position = details.globalPosition;
                                      // 处理长按逻辑
                                      _showContextMenu(
                                        context,
                                        position,
                                        index,
                                        subIndex,
                                      );
                                    },
                                onTap: () {
                                  context.push(
                                    '/webapp/${childrenItem[subIndex]["ID"].toString()}',
                                  );
                                  print('带水波纹效果的点击');
                                },
                                child: Column(
                                  children: [
                                    Center(
                                      child: Image.network(
                                        childrenItem[subIndex]['FILE_IMAGE'],
                                        width: 60,
                                        height: 60,
                                        errorBuilder:
                                            (context, error, stackTrace) {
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
                                      child: Text(
                                        childrenItem[subIndex]['FILE_NAME'],
                                      ),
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
              )
            : Center(child: Text('暂无数据')),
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
