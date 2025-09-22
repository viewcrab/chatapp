import 'package:flutter/material.dart';
import 'package:itv/style/text_style.dart';

class TabMessage extends StatefulWidget {
  final List<Map<String, dynamic>> items;
  final Function() refresh;
  const TabMessage({
    super.key,
    required this.items,
    required this.refresh
  });

  @override
  _TabMessageState createState() => _TabMessageState();
}

class _TabMessageState extends State<TabMessage> with AutomaticKeepAliveClientMixin {
  // List<String> _items = List.generate(20, (i) => "Item ${i + 1}");
  List<Map<String, dynamic>> _items = [];
  bool _isLoading = false;
  bool _hasMore = true;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _items = widget.items;
    print('restart--------------------------------1-------------------');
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
  }


  // 下拉刷新
  Future<void> _refreshData() async {
    widget.refresh();
  }



  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refreshData,
      child: _items.length >  0 ? ListView.builder(
        itemCount: _items.length, // 多一个用于显示加载指示器
        itemBuilder: (context, index) {
          // if (index == _items.length) {
          //   return _buildLoader();
          // }
          return Badge(
          label: Text(_items[index]['sum'].toString()),
          backgroundColor: Colors.red,
          textColor: Colors.white,
          padding: EdgeInsets.all(2),
          isLabelVisible: true,
          // 可以调整红点位置
          offset: const Offset(-20, 20),
          child: Row(
            children: [
              SizedBox(height: 60, width: 16, ),
              Image.asset(_items[index]['icon'], width: 50, height: 50),
              SizedBox(height: 60, width: 10, ),
              Text(_items[index]['label'], style: FontStyle.largetTitle),
            ],
          ));

          return ListTile(title: Text(_items[index]['label']));
        },
      ): Text('loading')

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
