# Flutter 笔记

## 一、定义组件

### 有状态组件

你的组件需要状态变请义定义有状组件，如果你的组件不需要状态变化的，无状态组件是取好，像布局组件，占位等的组件

```dart
import 'package:flutter/material.dart'; 

class CellBar extends StatelessWidget { // StatelessWidget 会自动响应父组件传参的变化，无需额外代码。
  final String title;
  final int? icon;
  final Widget? leftIcon;
  final double? fontSize;
  final Color? backgroundColor;
  final EdgeInsets padding;
  final bool disabledArrow;
  final VoidCallback? onTap; 

  const CellBar({
    super.key, // 传递给父类 StatelessWidget 的 key 参数, 一个组件渲染的标识，默认要传
    required this.title, // 必须
    this.icon,
    this.leftIcon,
    this.fontSize = 16,
    this.backgroundColor = Colors.transparent,
    this.padding = const EdgeInsets.fromLTRB(16, 10, 16, 10),
    this.disabledArrow = false,
    this.onTap, // 可选参数，默认，如果你将参数传到父组件一定要方法
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap, // 点击触发回调
      child: Card(
        color: backgroundColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(0),
        ),
        margin: EdgeInsets.zero,
        elevation: 0,
        child: Padding(
          padding: padding,
          child: Row(
            children: [
              // 左侧图标逻辑优化
              if (icon != null)
                Icon(
                  IconData(
                    icon!, // 使用 ! 确保非空
                    fontFamily: 'AppIcon',
                  ),
                  size: 28,
                  color: Colors.grey,
                ),
              if (leftIcon != null) leftIcon!,
              if (icon == null && leftIcon == null) const SizedBox.shrink(),
              
              if (icon != null || leftIcon != null) const SizedBox(width: 16),
              
              // 文本内容
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: fontSize,
                        color: const Color(0xFF333333),
                      ),
                    ),
                  ],
                ),
              ),
              
              // 右侧箭头（如果未禁用）
              if (!disabledArrow)
                Icon(
                  Icons.chevron_right,
                  color: Colors.grey[400],
                  size: 22,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
```





## 方式一：GetX 响应式状态管理（最推荐）

### 1. 创建全局控制器

```dart
// lib/controllers/global_controller.dart
import 'package:get/get.dart';

class GlobalController extends GetxController {
  // ⭐ 使用 .obs 创建可观察变量
  var counter = 0.obs;
  var userName = '游客'.obs;
  var isDarkMode = false.obs;
  var userList = <String>[].obs; // 可观察列表
  
  // 计算属性（自动响应）
  String get greeting => '你好，$userName';
  
  // 方法
  void incrementCounter() {
    counter.value++; // 自动触发 UI 更新
  }
  
  void updateUserName(String name) {
    userName.value = name;
  }
  
  void toggleTheme() {
    isDarkMode.toggle(); // .toggle() 是 .obs 的内置方法
  }
  
  void addUser(String name) {
    userList.add(name); // 列表变化自动触发更新
  }
  
  void removeUser(int index) {
    userList.removeAt(index);
  }
}
```

### 2. 在应用启动时注入

```dart
// lib/main.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'controllers/global_controller.dart';
import 'pages/home_page.dart';

void main() {
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // ⭐ 全局注入（应用生命周期内都存在）
    Get.put(GlobalController(), permanent: true);
    
    return GetMaterialApp(
      title: 'Flutter GetX',
      theme: Get.find<GlobalController>().isDarkMode.value 
          ? ThemeData.dark() 
          : ThemeData.light(),
      home: HomePage(),
    );
  }
}
```

### 3. 在任意页面使用

```dart
// lib/pages/home_page.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/global_controller.dart';

class HomePage extends StatelessWidget {
  // ⭐ 获取全局控制器
  final GlobalController globalController = Get.find<GlobalController>();
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('全局状态示例'),
        actions: [
          // ⭐ 响应式切换主题
          Obx(() => IconButton(
            icon: Icon(globalController.isDarkMode.value 
                ? Icons.light_mode 
                : Icons.dark_mode),
            onPressed: globalController.toggleTheme,
          )),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // ⭐ 响应式显示用户信息
            Obx(() => Text(
              globalController.greeting,
              style: TextStyle(fontSize: 24),
            )),
            
            SizedBox(height: 20),
            
            // ⭐ 响应式计数器
            Obx(() => Text(
              '点击次数: ${globalController.counter.value}',
              style: TextStyle(fontSize: 20),
            )),
            
            SizedBox(height: 20),
            
            // ⭐ 响应式列表
            Obx(() => Container(
              height: 200,
              child: ListView.builder(
                itemCount: globalController.userList.length,
                itemBuilder: (context, index) {
                  return ListTile(
                    title: Text(globalController.userList[index]),
                    trailing: IconButton(
                      icon: Icon(Icons.delete),
                      onPressed: () => globalController.removeUser(index),
                    ),
                  );
                },
              ),
            )),
            
            SizedBox(height: 20),
            
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton(
                  onPressed: globalController.incrementCounter,
                  child: Text('增加计数'),
                ),
                SizedBox(width: 10),
                ElevatedButton(
                  onPressed: () {
                    globalController.addUser('用户${globalController.userList.length + 1}');
                  },
                  child: Text('添加用户'),
                ),
                SizedBox(width: 10),
                ElevatedButton(
                  onPressed: () {
                    Get.toNamed('/profile'); // 跳转到其他页面
                  },
                  child: Text('跳转页面'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
```

### 4. 在另一个页面中使用同一个状态

```dart
// lib/pages/profile_page.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/global_controller.dart';

class ProfilePage extends StatelessWidget {
  final GlobalController globalController = Get.find<GlobalController>();
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('个人中心')),
      body: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          children: [
            // ⭐ 同样能获取到最新的全局状态
            Obx(() => CircleAvatar(
              radius: 50,
              child: Text(globalController.userName.value[0]),
            )),
            
            SizedBox(height: 20),
            
            Obx(() => TextField(
              onChanged: (value) => globalController.updateUserName(value),
              decoration: InputDecoration(
                labelText: '修改用户名',
                hintText: '当前: ${globalController.userName.value}',
                border: OutlineInputBorder(),
              ),
            )),
            
            SizedBox(height: 20),
            
            // ⭐ 显示所有用户
            Obx(() => Text(
              '用户列表 (${globalController.userList.length}人)',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            )),
            
            Expanded(
              child: Obx(() => ListView.builder(
                itemCount: globalController.userList.length,
                itemBuilder: (context, index) {
                  return ListTile(
                    leading: CircleAvatar(child: Text('${index + 1}')),
                    title: Text(globalController.userList[index]),
                  );
                },
              )),
            ),
          ],
        ),
      ),
    );
  }
}
```





#  本地储存GetStorage

```yaml
dependencies:
  get_storage: ^2.1.1
```

#### 2. 初始化

在 `main()` 函数中，**在 `runApp` 之前**初始化：

```dart
void main() async {
  await GetStorage.init(); // 初始化默认容器
  runApp(MyApp());
}
```



如果你有多个容器，可以这样初始化：

```dart
await GetStorage.init('mySettings');
await GetStorage.init('userData');
```

####  基本读写操作

```dart
// 获得默认容器的实例
final box = GetStorage();

// 写入数据（同步操作，无需 await）
box.write('username', '张三');
box.write('age', 25);
box.write('isLoggedIn', true);

// 读取数据（同步操作）
String name = box.read('username') ?? '';
int age = box.read('age') ?? 0;
bool isLoggedIn = box.read('isLoggedIn') ?? false;

// 删除数据
box.remove('username');

// 清除所有数据
box.erase();
```

#### 4. 使用多容器

这可以用来分类管理数据，例如把用户信息和应用设置分开：

```dart
// 创建两个独立的存储箱
final userBox = GetStorage('userData');
final settingsBox = GetStorage('appSettings');

// 分别操作它们
userBox.write('userId', '12345');
settingsBox.write('theme', 'dark');
```

#### 5. 实用技巧：监听数据变化

GetStorage 提供了监听能力，当存储的数据发生变化时可以触发回调：

```dart
// 监听整个 box 的变化
box.listen(() {
  print('Storage box changed!');
});

// 监听特定 key 的变化
box.listenKey('username', (value) {
  print('Username changed to: $value');
});
```



# 组件

# CupertinoActionSheet 

**`CupertinoActionSheet` 是 Flutter 中一个专门为 iOS 风格应用设计的 Widget，用来实现从屏幕底部滑出的操作菜单，让用户从多个选项中进行选择**。

```dart
CupertinoActionSheet(
  title: Text('选择操作'),
  message: Text('请确认您要执行的操作'),
  actions: <Widget>[
    CupertinoActionSheetAction(
      isDefaultAction: true,
      onPressed: () {
        // 执行“确定”操作
        Navigator.pop(context, '确定');
      },
      child: Text('确定'),
    ),
    CupertinoActionSheetAction( // 里面子项
      isDestructiveAction: true,
      onPressed: () {
        // 执行“删除”操作
        Navigator.pop(context, '删除');
      },
      child: Text('删除'),
    ),
  ],
  cancelButton: CupertinoActionSheetAction( 
    child: Text('取消'),
    onPressed: () {
      // 关闭菜单
      Navigator.pop(context);
    },
  ),
)
```

#  CupertinoActivityIndicator  菊花loading

**`CupertinoActivityIndicator` 是 Flutter 中一个专门为 iOS 风格设计的加载指示器（菊花转圈动画）**，用于在界面中表示某个任务正在进行中（如加载数据、上传文件等）。

```dart
// 最简单的用法 - 显示一个转圈的菊花
CupertinoActivityIndicator()

// 自定义大小
CupertinoActivityIndicator(radius: 15.0)

// 控制动画启停（例如加载完成后停止）
CupertinoActivityIndicator(
  animating: _isLoading, // 一个 bool 状态变量
  radius: 12.0,
)
```

#  CupertinoAdaptiveTextSelectionToolbar

`CupertinoAdaptiveTextSelectionToolbar` 是 Flutter 中用来构建**跨平台 iOS 风格文本选择菜单**的组件。你可以在用户于文本输入框或可选文字上长按或双击时，看到一个带有“复制”、“粘贴”等选项的弹窗











# CupertinoAlertDialog

`CupertinoAlertDialog` 是 Flutter 中**专门为 iOS 风格设计的弹窗组件**，用于向用户展示重要信息、警告或需要用户做出选择的操作。它是 iOS 人机交互指南中的标准对话框组件。

------

## 🎯 核心用途

| 场景         | 说明                                       |
| :----------- | :----------------------------------------- |
| **重要提示** | 显示需要用户关注的信息                     |
| **确认操作** | 让用户确认是否执行某个操作（如删除、退出） |
| **选择操作** | 提供多个选项让用户选择                     |
| **输入信息** | 配合 `CupertinoTextField` 让用户输入内容   |

------

## 📝 基本用法

### 1. 最简单的提示弹窗

```dart
void _showAlertDialog(BuildContext context) {
  showCupertinoDialog(
    context: context,
    builder: (BuildContext context) => CupertinoAlertDialog(
      title: Text('提示'),
      content: Text('操作已成功完成！'),
      actions: [
        CupertinoDialogAction(
          child: Text('确定'),
          onPressed: () => Navigator.pop(context),
        ),
      ],
    ),
  );
}
```



------

### 2. 带确认和取消的警告弹窗

```dart
void _showConfirmDialog(BuildContext context) {
  showCupertinoDialog(
    context: context,
    builder: (BuildContext context) => CupertinoAlertDialog(
      title: Text('删除确认'),
      content: Text('确定要删除这条记录吗？此操作不可撤销。'),
      actions: [
        CupertinoDialogAction(
          child: Text('取消'),
          onPressed: () => Navigator.pop(context),
        ),
        CupertinoDialogAction(
          child: Text('删除'),
          onPressed: () {
            Navigator.pop(context);
            // 执行删除操作
            _deleteRecord();
          },
          isDestructiveAction: true, // 红色文字，表示危险操作
        ),
      ],
    ),
  );
}
```



------

### 3. 多个选项的弹窗

```dart
void _showChoiceDialog(BuildContext context) {
  showCupertinoDialog(
    context: context,
    builder: (BuildContext context) => CupertinoAlertDialog(
      title: Text('选择操作'),
      content: Text('请选择您要执行的操作：'),
      actions: [
        CupertinoDialogAction(
          child: Text('编辑'),
          onPressed: () => Navigator.pop(context, 'edit'),
        ),
        CupertinoDialogAction(
          child: Text('分享'),
          onPressed: () => Navigator.pop(context, 'share'),
        ),
        CupertinoDialogAction(
          child: Text('删除'),
          onPressed: () => Navigator.pop(context, 'delete'),
          isDestructiveAction: true,
        ),
        CupertinoDialogAction(
          child: Text('取消'),
          onPressed: () => Navigator.pop(context),
        ),
      ],
    ),
  );
}
```



------

### 4. 带输入框的弹窗

```dart
void _showInputDialog(BuildContext context) {
  final TextEditingController _controller = TextEditingController();
  
  showCupertinoDialog(
    context: context,
    builder: (BuildContext context) => CupertinoAlertDialog(
      title: Text('请输入名称'),
      content: Padding(
        padding: const EdgeInsets.only(top: 10.0),
        child: CupertinoTextField(
          controller: _controller,
          placeholder: '输入新名称',
          autofocus: true,
        ),
      ),
      actions: [
        CupertinoDialogAction(
          child: Text('取消'),
          onPressed: () => Navigator.pop(context),
        ),
        CupertinoDialogAction(
          child: Text('确定'),
          onPressed: () {
            String name = _controller.text;
            Navigator.pop(context);
            // 处理输入的内容
            print('输入的名称: $name');
          },
          isDefaultAction: true, // 加粗显示，表示推荐操作
        ),
      ],
    ),
  );
}
```

## 🧩 核心属性

| 属性                     | 类型           | 说明                                               |
| :----------------------- | :------------- | :------------------------------------------------- |
| `title`                  | `Widget`       | 对话框的标题（通常是 `Text`）                      |
| `content`                | `Widget`       | 对话框的详细内容（通常是 `Text` 或其他组件）       |
| `actions`                | `List<Widget>` | 底部操作按钮列表（通常是 `CupertinoDialogAction`） |
| `insetAnimationDuration` | `Duration`     | 弹窗动画持续时间                                   |
| `insetAnimationCurve`    | `Curve`        | 弹窗动画曲线                                       |

------

## 🔘 CupertinoDialogAction 属性

`actions` 列表中使用的 `CupertinoDialogAction` 有这些关键属性：

| 属性                  | 说明                                 |
| :-------------------- | :----------------------------------- |
| `child`               | 按钮显示的文本（通常是 `Text`）      |
| `onPressed`           | 点击回调，为 `null` 时按钮禁用       |
| `isDefaultAction`     | `true` 时文字加粗，表示默认/推荐操作 |
| `isDestructiveAction` | `true` 时文字红色，表示危险操作      |
| `textStyle`           | 自定义文本样式                       |

dart

```
CupertinoDialogAction(
  child: Text('删除'),
  onPressed: () {},
  isDestructiveAction: true,   // 红色
  isDefaultAction: false,
)

CupertinoDialogAction(
  child: Text('确定'),
  onPressed: () {},
  isDefaultAction: true,       // 加粗
  isDestructiveAction: false,
)
```

# CupertinoApp

`CupertinoApp` 是 Flutter 中**专门为构建 iOS 风格应用而设计的顶层组件**。它是整个应用的根 Widget，用于配置和管理应用的主题、路由、导航等核心功能，类似于 iOS 应用中的 `UIApplication` 和 `AppDelegate` 的结合体。

`CupertinoApp` 是 Flutter 中**专门为构建 iOS 风格应用而设计的顶层组件**。它是整个应用的根 Widget，用于配置和管理应用的主题、路由、导航等核心功能，类似于 iOS 应用中的 `UIApplication` 和 `AppDelegate` 的结合体。

------

## 🎯 核心作用

| 功能             | 说明                                                       |
| :--------------- | :--------------------------------------------------------- |
| **iOS 风格主题** | 自动应用 iOS 风格的颜色、字体、样式等默认主题              |
| **路由管理**     | 管理页面导航和跳转（类似 iOS 的 `UINavigationController`） |
| **页面切换动画** | 默认提供 iOS 风格的左右滑动切换动画                        |
| **系统字体适配** | 自动使用 iOS 系统字体（San Francisco）                     |
| **状态栏管理**   | 自动适配 iOS 风格的状态栏（亮色/暗色）                     |
| **文本样式**     | 提供 iOS 风格的默认文本样式（`CupertinoTextThemeData`）    |

------

## 📝 基本用法

### 1. 最简单的 iOS 风格应用

```dart
import 'package:flutter/cupertino.dart';

void main() {
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      home: CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(
          middle: Text('iOS 风格 App'),
        ),
        child: Center(
          child: Text('Hello, iOS Style!'),
        ),
      ),
    );
  }
}
```



------

### 2. 配置主题和路由

```dart
class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      // 应用标题（显示在系统任务栏）
      title: '我的 iOS App',
      
      // 主题配置
      theme: CupertinoThemeData(
        primaryColor: CupertinoColors.systemBlue,
        primaryContrastingColor: CupertinoColors.white,
        barBackgroundColor: CupertinoColors.systemGrey6,
        textTheme: CupertinoTextThemeData(
          textStyle: TextStyle(
            fontFamily: 'San Francisco',
            fontSize: 16,
          ),
        ),
      ),
      
      // 首页
      home: HomePage(),
      
      // 命名路由
      routes: {
        '/': (context) => HomePage(),
        '/settings': (context) => SettingsPage(),
        '/profile': (context) => ProfilePage(),
      },
      
      // 未定义路由的处理
      onUnknownRoute: (settings) {
        return CupertinoPageRoute(
          builder: (context) => NotFoundPage(),
        );
      },
      
      // 本地化（支持多语言）
      localizationsDelegates: [
        DefaultCupertinoLocalizations.delegate,
      ],
      
      // 调试标签
      debugShowCheckedModeBanner: false,
    );
  }
}
```



------

### 3. 完整的页面导航示例

```dart
import 'package:flutter/cupertino.dart';

void main() => runApp(MyApp());

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      title: '导航示例',
      theme: CupertinoThemeData(
        primaryColor: CupertinoColors.activeBlue,
      ),
      home: CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(
          middle: Text('首页'),
        ),
        child: Center(
          child: CupertinoButton(
            child: Text('跳转到详情'),
            onPressed: () {
              // 使用 Navigator 进行页面跳转
              Navigator.push(
                context,
                CupertinoPageRoute(
                  builder: (context) => DetailPage(),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class DetailPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: Text('详情页'),
        // 自动返回按钮，不需要手动实现
        previousPageTitle: '返回',
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('这是详情页面', style: TextStyle(fontSize: 20)),
            SizedBox(height: 20),
            CupertinoButton(
              child: Text('返回首页'),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}
```



------

## 🧩 核心属性详解

| 属性                         | 类型                         | 说明                                         |
| :--------------------------- | :--------------------------- | :------------------------------------------- |
| `home`                       | `Widget`                     | 应用首页，通常是一个 `CupertinoPageScaffold` |
| `theme`                      | `CupertinoThemeData`         | 全局主题配置（颜色、字体等）                 |
| `routes`                     | `Map<String, WidgetBuilder>` | 命名路由映射表                               |
| `initialRoute`               | `String`                     | 初始路由名称                                 |
| `onGenerateRoute`            | `RouteFactory`               | 动态生成路由                                 |
| `onUnknownRoute`             | `RouteFactory`               | 处理未定义路由                               |
| `title`                      | `String`                     | 应用标题（显示在任务管理器）                 |
| `color`                      | `Color`                      | 应用背景色                                   |
| `locale`                     | `Locale`                     | 应用语言设置                                 |
| `localizationsDelegates`     | `List`                       | 本地化委托                                   |
| `debugShowCheckedModeBanner` | `bool`                       | 是否显示 DEBUG 标签                          |
| `showSemanticsDebugger`      | `bool`                       | 是否显示无障碍调试                           |

------

## 💡 实际应用场景

### 场景1：创建 iOS 风格的多页面应用

```dart
class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      title: 'Tab 示例',
      home: CupertinoTabScaffold(
        tabBar: CupertinoTabBar(
          items: [
            BottomNavigationBarItem(
              icon: Icon(CupertinoIcons.home),
              label: '首页',
            ),
            BottomNavigationBarItem(
              icon: Icon(CupertinoIcons.search),
              label: '搜索',
            ),
            BottomNavigationBarItem(
              icon: Icon(CupertinoIcons.person),
              label: '我的',
            ),
          ],
        ),
        tabBuilder: (context, index) {
          switch (index) {
            case 0:
              return HomePage();
            case 1:
              return SearchPage();
            case 2:
              return ProfilePage();
            default:
              return HomePage();
          }
        },
      ),
    );
  }
}
```



------

### 场景2：配置暗色模式支持

```dart
class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      theme: CupertinoThemeData(
        brightness: Brightness.light,  // 亮色模式
        // 或 Brightness.dark 暗色模式
      ),
      home: HomePage(),
    );
  }
}
```



------

### 场景3：混合 Material 和 Cupertino 组件



```dart
class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      home: Scaffold(  // 注意：Scaffold 是 Material 组件
        appBar: AppBar(title: Text('混合使用')),
        body: Center(
          child: Column(
            children: [
              // 混合使用 Material 和 Cupertino 组件
              TextButton(
                child: Text('Material 按钮'),
                onPressed: () {},
              ),
              SizedBox(height: 20),
              CupertinoButton(
                child: Text('iOS 按钮'),
                onPressed: () {},
              ),
            ],
          ),
        ),
      ),
    );
  }
}
```



> ⚠️ **注意**：虽然可以混合使用，但建议保持风格一致，要么全部用 Cupertino，要么全部用 Material。

------

## 🆚 CupertinoApp vs MaterialApp

| 特性         | CupertinoApp                | MaterialApp               |
| :----------- | :-------------------------- | :------------------------ |
| **设计风格** | iOS 风格                    | Material Design 风格      |
| **默认字体** | San Francisco               | Roboto                    |
| **导航动画** | 左右滑动                    | 上下滑动/淡入淡出         |
| **默认组件** | Cupertino 系列              | Material 系列             |
| **状态栏**   | iOS 风格                    | Material 风格             |
| **主题配置** | `CupertinoThemeData`        | `ThemeData`               |
| **路由系统** | 相同（都是 Flutter 的路由） | 相同                      |
| **本地化**   | 支持                        | 支持                      |
| **适用平台** | iOS 风格应用                | Android/Material 风格应用 |

------

## ⚠️ 重要注意事项

| 要点                           | 说明                                                         |
| :----------------------------- | :----------------------------------------------------------- |
| **必须作为根 Widget**          | `CupertinoApp` 必须在整个 Widget 树的最顶层                  |
| **每个应用只用一个**           | 一个应用只能有一个 `CupertinoApp`                            |
| **与 MaterialApp 互斥**        | 不要在 `CupertinoApp` 中使用 `MaterialApp`，反之亦然         |
| **CupertinoPageScaffold 必需** | 页面需要 `CupertinoPageScaffold` 来获得 iOS 风格的导航栏和布局 |
| **路由管理**                   | 使用 `CupertinoPageRoute` 获得 iOS 风格的转场动画            |
| **本地化**                     | 记得添加 `DefaultCupertinoLocalizations.delegate` 支持中文等语言 |

------

## 📌 总结

**`CupertinoApp` 是 Flutter 中 iOS 风格应用的"总指挥官"**，它：

- 🎨 **提供** iOS 风格的主题、字体、颜色
- 🧭 **管理** 页面路由和导航
- 📱 **模拟** iOS 应用的行为和交互体验
- 🔧 **配置** 应用的语言、标题等全局设置

如果你想开发一个看起来完全像 iOS 原生应用、同时跨平台运行的 Flutter 应用，`CupertinoApp` 就是你的入口点。

如果你还想了解如何自定义 `CupertinoThemeData`、如何实现复杂的导航，或者 `CupertinoTabScaffold` 的用法，可以继续问我。😊
