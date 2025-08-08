import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:pull_to_refresh/pull_to_refresh.dart';

class Waterfall extends StatefulWidget {
  const Waterfall({super.key});
  @override
  _WaterfallState createState() => _WaterfallState();
}

class _WaterfallState extends State<Waterfall> {
  final RefreshController _refreshController = RefreshController();
  List<Map<String, dynamic>> _items = [];
  int _page = 1;
  bool _hasMore = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData({bool isRefresh = false}) async {
    if (isRefresh) _page = 1;

    // 模拟网络请求
    await Future.delayed(Duration(seconds: 2));
    final newItems = List.generate(10, (i) {
      final height = 150 + (i % 5) * 30; // 模拟不同高度
      return {
        'id': '${_page}_$i',
        'color': Colors.primaries[(_page + i) % Colors.primaries.length],
        'height': height.toDouble(),
      };
    });

    setState(() {
      if (isRefresh) {
        _items = newItems;
      } else {
        _items.addAll(newItems);
      }
      _hasMore = _page < 3; // 模拟只有3页数据
      _page++;
    });
    _refreshController.loadComplete();
    _refreshController.refreshCompleted();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('瀑布流+刷新加载')),
      body: SmartRefresher(
        controller: _refreshController,
        enablePullDown: true,
        enablePullUp: true,
        onRefresh: () => _loadData(isRefresh: true),
        onLoading: () => _loadData(),
        header: const ClassicHeader(),
        footer: ClassicFooter(
          loadStyle: LoadStyle.ShowWhenLoading,
          canLoadingText: '上拉加载更多',
          noDataText: _hasMore ? null : '没有更多数据了',
        ),
        child: MasonryGridView.count(
          crossAxisCount: 3, //列数
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          padding: const EdgeInsets.all(8),
          itemCount: _items.length,
          itemBuilder: (context, index) {
            final item = _items[index];
            return Container(
              height: item['height'],
              decoration: BoxDecoration(
                color: item['color'],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Text('Item ${item['id']}',
                    style: TextStyle(color: Colors.white, fontSize: 16)),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  void dispose() {
    _refreshController.dispose();
    super.dispose();
  }
}
