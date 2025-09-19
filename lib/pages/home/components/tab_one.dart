import 'package:flutter/material.dart';

class TabOne extends StatefulWidget {
  @override
  _TabOneState createState() => _TabOneState();
}

class _TabOneState extends State<TabOne> with RouteAware {
  List<String> _items = List.generate(20, (i) => "Item ${i + 1}");
  bool _isLoading = false;
  bool _hasMore = true;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_scrollListener);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_scrollListener);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void deactivate() {
    super.deactivate();
    print('----web------------');
  }

  void _scrollListener() {
    if (_scrollController.position.pixels ==
            _scrollController.position.maxScrollExtent &&
        !_isLoading &&
        _hasMore) {
      _loadMoreData();
    }
  }



  // 下拉刷新
  Future<void> _refreshData() async {
    await Future.delayed(Duration(seconds: 2)); // 模拟网络请求
    setState(() {
      _items = List.generate(20, (i) => "Refreshed Item ${i + 1}");
      _hasMore = true; // 重置加载更多状态
    });
  }

  // 上拉加载更多
  Future<void> _loadMoreData() async {
    if (_isLoading || !_hasMore) return;

    setState(() => _isLoading = true);

    await Future.delayed(Duration(seconds: 2)); // 模拟网络请求

    if (mounted) {
      setState(() {
        _items.addAll(
            List.generate(10, (i) => "New Item ${_items.length + i + 1}"));
        _isLoading = false;

        // 模拟数据加载完毕的情况（实际项目中根据API返回判断）
        if (_items.length >= 50) {
          _hasMore = false;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refreshData,
      child: ListView.builder(
        controller: _scrollController,
        itemCount: _items.length + 1, // 多一个用于显示加载指示器
        itemBuilder: (context, index) {
          if (index == _items.length) {
            return _buildLoader();
          }
          return ListTile(title: Text(_items[index]));

          //Column(children: [Text(_items[index])]);

          // ListTile(title: Text(_items[index]));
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
