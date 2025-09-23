import 'package:flutter/material.dart';
import 'package:itv/api/app.api.dart';
import 'package:itv/global/global.dart';
import 'package:itv/style/text_style.dart';
import 'package:itv/utils/zipUtils.dart';
import 'package:itv/components/elButton/el_button.dart';
import 'package:itv/sql/app_sql.dart';
import 'package:go_router/go_router.dart';
class AppshopPage extends StatefulWidget {
  @override
  AppshopPageState createState() => AppshopPageState();
}

class AppshopPageState extends State<AppshopPage> {
  List<Map<String, dynamic>> items = [];
  bool _isLoading = false;
  bool _hasMore = true;
  final TextEditingController _searchController = TextEditingController();
  String _searchText = '';
  AppSql db = AppSql();
  Map<String, dynamic> dict = {
    "open": '打开',
    'download': '下载',
    'update': '升级'
  };

  @override
  void initState() {
    super.initState();
    _refreshData();
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  void didUpdateWidget(AppshopPage oldWidget) {
    super.didUpdateWidget(oldWidget);
  }

  // 下拉刷新
  Future<void> _refreshData() async {
    setState(() {
      _isLoading = true;
    });

    final List<Map<String, dynamic>> sqlres = await db.getAllModules();
    final Map<String, dynamic> DICT = {};
    sqlres.forEach((Map<String, dynamic> item) {
      DICT[item['ID'].toString()] = item;
    });

    final res = await AppApi.getAppList(
      account: Global().userCode,
      orgId: Global().orgId,
    );

    if (res['success']) {
      List<Map<String, dynamic>> newItems = res['data']
          .cast<Map<String, dynamic>>();
      List<Map<String, dynamic>> searchList = [];
      newItems.forEach((Map<String, dynamic> item) {
        item['_isLoading'] = false;
        item['_type'] = 'download';

        // 查询是升级 还是打开
        final Map<String, dynamic>? dictItem = DICT[item['ID'].toString()];
        if (dictItem != null) {
          item['_type'] = 'open';
          if (int.parse(item['FILE_VERSION']) > int.parse(dictItem['FILE_VERSION'])) {
            item['_type'] = 'update';
          }
        }

        // 应用名称查询
        if (_searchText.length <= 0) {
          searchList.add(item);
          return;
        }
        int index = item['FILE_NAME'].indexOf(_searchText);
        if (index >= 0) {
          searchList.add(item);
        }
      });

      setState(() {
        items = searchList;
        _isLoading = false;
      });
    }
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

  Widget _buildLoader() {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: const CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(Colors.blue), // 设置颜色
          strokeWidth: 3, //
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('应用中心', style: FontStyle.pageName),
        backgroundColor: Colors.blue,
        elevation: 10,
        centerTitle: true,
      ),
      body: Container(
        color: Color(0xffeeeeee),
        child: Column(
          children: [
            Container(
              color: Color(0xffeeeeee),
              height: 60,
              padding: EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        filled: true,
                        hintText: '输入应用名称',
                        prefixIcon: Icon(
                          Icons.search,
                          color: Color(0xFFAAAAAA),
                        ),
                        border: OutlineInputBorder(
                          // 定义边框
                          borderRadius: BorderRadius.circular(8.0), // 设置圆角半径
                          borderSide: BorderSide.none, // 设置边框边线为无（可选，用于去除默认边框）
                        ),
                        contentPadding: EdgeInsets.symmetric(vertical: 8),
                      ),
                      onChanged: (value) {
                        _searchText = value.trim();
                      },
                      onSubmitted: (value) {
                        _refreshData();
                      },
                    ),
                  ),
                  SizedBox(width: 10),
                  ElButton(
                    text: "搜索",
                    onPressed: () {
                      context.pop();
                      // _refreshData();
                    },
                  ),
                ],
              ),
            ),

            Expanded(
              flex: 1, // 占 2 份空间
              child: RefreshIndicator(
                onRefresh: _refreshData,
                child: items.length > 0
                    ? ListView.builder(
                        itemCount: items.length, // 多一个用于显示加载指示器
                        itemBuilder: (context, index) {
                          return Column(
                            children: [
                              SizedBox(height: 5),
                              Row(
                                children: [
                                  SizedBox(height: 60, width: 16),
                                  Image.network(
                                    items[index]['FILE_IMAGE'],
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
                                  SizedBox(height: 60, width: 10),
                                  Expanded(
                                    child: Text(
                                      items[index]['FILE_NAME'],
                                      style: FontStyle.appTitle,
                                    ),
                                  ),
                                  ElButton(
                                    text: dict[items[index]['_type']],
                                    loading: items[index]['_isLoading'],
                                    onPressed: () {
                                      final _type = items[index]['_type'];
                                      if (_type != 'open') {
                                        _downApp(index);
                                        return;
                                      }
                                      context.push('/webapp/${items[index]["ID"].toString()}');

                                    },
                                  ),
                                  SizedBox(width: 16),
                                ],
                              ),
                              SizedBox(height: 5),
                              const Divider(
                                // 这里使用 Divider
                                height: 1, // 分隔线区域的高度
                                thickness: 1, // 分隔线的粗细
                                color: Color(0xFFDDDDDD), // 分隔线的颜色
                                indent: 16.0, // 可选：分隔线起始缩进
                                endIndent: 16.0, // 可选：分隔线结束缩进
                              ),
                            ],
                          );
                        },
                      )
                    : _buildLoader(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
