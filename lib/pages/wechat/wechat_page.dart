import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

class WeChat extends StatefulWidget {
  const WeChat({super.key});
  @override
  WeChatState createState() => WeChatState();
}

class WeChatState extends State<WeChat> {
  final List<MiniProgram> _recentPrograms = [
    MiniProgram('京东', 'assets/jd.png', '购物'),
    MiniProgram('美团', 'assets/mt.png', '生活服务'),
    MiniProgram('滴滴出行', 'assets/didi.png', '出行'),
    MiniProgram('拼多多', 'assets/pdd.png', '购物'),
    MiniProgram('腾讯视频', 'assets/txsp.png', '视频'),
    MiniProgram('携程旅行', 'assets/xc.png', '旅游'),
    MiniProgram('饿了么', 'assets/elm.png', '外卖'),
    MiniProgram('知乎', 'assets/zh.png', '问答'),
  ];

  final List<MiniProgram> _morePrograms = [
    MiniProgram('猫眼电影', 'assets/my.png', '电影票'),
    MiniProgram('58同城', 'assets/58.png', '生活服务'),
    MiniProgram('大众点评', 'assets/dzdp.png', '美食'),
    MiniProgram('百度地图', 'assets/bd.png', '地图'),
    MiniProgram('微博', 'assets/wb.png', '社交'),
    MiniProgram('今日头条', 'assets/jrtt.png', '新闻'),
    MiniProgram('快手', 'assets/ks.png', '短视频'),
    MiniProgram('B站', 'assets/bili.png', '视频'),
  ];

  bool _showMore = false;
  final ScrollController _scrollController = ScrollController();
  bool _isSlidingUp = false;
  double _offset = 0;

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

  void _scrollListener() {
    if (_scrollController.position.userScrollDirection ==
        ScrollDirection.reverse) {
      if (!_isSlidingUp) {
        setState(() {
          _isSlidingUp = true;
        });
      }
    } else if (_scrollController.position.userScrollDirection ==
        ScrollDirection.forward) {
      if (_isSlidingUp) {
        setState(() {
          _isSlidingUp = false;
        });
      }
    }

    // 下拉超过一定距离时显示更多
    if (_scrollController.offset < -100 && !_showMore) {
      setState(() {
        _showMore = true;
      });
    } else if (_scrollController.offset > -50 && _showMore) {
      setState(() {
        _showMore = false;
      });
    }

    setState(() {
      _offset = _scrollController.offset;
    });
  }

  Future<void> _onRefresh() async {
    await Future.delayed(Duration(seconds: 1));
    setState(() {
      _recentPrograms.shuffle();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('小程序'),
        centerTitle: true,
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(Icons.search),
            onPressed: () {},
          ),
        ],
      ),
      body: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          // 这里可以处理其他滚动通知
          return false;
        },
        child: RefreshIndicator(
          onRefresh: _onRefresh,
          displacement: 40,
          child: CustomScrollView(
            controller: _scrollController,
            physics: AlwaysScrollableScrollPhysics(),
            slivers: [
              // 顶部下拉提示
              SliverToBoxAdapter(
                child: AnimatedContainer(
                  duration: Duration(milliseconds: 200),
                  height: _showMore ? 60 : 0,
                  alignment: Alignment.center,
                  child: _showMore
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.arrow_drop_up, color: Colors.grey),
                            Text('释放查看更多小程序',
                                style: TextStyle(color: Colors.grey)),
                          ],
                        )
                      : SizedBox(),
                ),
              ),

              // 最近使用标题
              SliverPadding(
                padding: EdgeInsets.only(left: 16, top: 8, bottom: 8),
                sliver: SliverToBoxAdapter(
                  child: Text(
                    '最近使用',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),

              // 最近使用的小程序网格
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    childAspectRatio: 0.9,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      return _buildMiniProgramItem(_recentPrograms[index]);
                    },
                    childCount: _recentPrograms.length,
                  ),
                ),
              ),

              // 更多小程序标题
              SliverPadding(
                padding: EdgeInsets.only(left: 16, top: 16, bottom: 8),
                sliver: SliverToBoxAdapter(
                  child: Text(
                    '更多小程序',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),

              // 更多小程序网格
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    childAspectRatio: 0.9,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      return _buildMiniProgramItem(_morePrograms[index]);
                    },
                    childCount: _morePrograms.length,
                  ),
                ),
              ),

              // 底部填充
              SliverToBoxAdapter(
                child: SizedBox(height: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMiniProgramItem(MiniProgram program) {
    return GestureDetector(
      onTap: () {
        print('打开小程序: ${program.name}');
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: Colors.grey[200],
            backgroundImage: AssetImage(program.icon),
          ),
          SizedBox(height: 8),
          Text(
            program.name,
            style: TextStyle(fontSize: 12),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          SizedBox(height: 2),
          Text(
            program.category,
            style: TextStyle(fontSize: 10, color: Colors.grey),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class MiniProgram {
  final String name;
  final String icon;
  final String category;

  MiniProgram(this.name, this.icon, this.category);
}
