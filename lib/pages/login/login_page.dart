import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:itv/api/common.api.dart';
import 'package:itv/global/global.dart';
import 'package:get/get.dart'; // 引入 GetX
class LoginPage extends StatefulWidget {
  const LoginPage({Key? key}) : super(key: key);

  @override
  _LoginPageState createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _rememberMe = false;
  bool _isPasswordVisible = false;
  bool _isLoading = false;
  late BuildContext self;

  // 保存登录信息
  Future<void> _saveLoginInfo() async {
    if (_rememberMe) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('username', _usernameController.text);
      await prefs.setString('password', _passwordController.text);
      await prefs.setBool('rememberMe', true);
    } else {
      // 如果不记住密码，清除保存的信息
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('password');
      await prefs.setBool('rememberMe', false);
    }
  }

  // 加载保存的登录信息
  Future<void> _loadSavedLoginInfo() async {
    final prefs = await SharedPreferences.getInstance();
    final String? username = prefs.getString('username');
    final String? password = prefs.getString('password');
    final bool? rememberMe = prefs.getBool('rememberMe');

    setState(() {
      if (username != null) {
        _usernameController.text = username;
      }
      if (password != null && rememberMe == true) {
        _passwordController.text = password;
      }
      _rememberMe = rememberMe ?? false;
    });
  }

  // 处理登录
  Future<void> _handleLogin(BuildContext context) async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
      });
      // 模拟登录过程

      try {
        print('登录点击');
        final res = await CommonApi.loginUser(account: _usernameController.text, secrectKey: _passwordController.text);
        if(res['code'] == '0') {
          _saveLoginInfo();
          print('token:${res['data']['accessToken']}');
          Global().updateToken(res['data']['accessToken']);
          Global().updateUserCode(res['data']['userCode']);
          Global().updateUserName(res['data']['userName']);
          Global().updateUserId(res['data']['id'].toString());
          if (!mounted) return;
          _getUserMessage();
        } else {
          setState(() {
            _isLoading = false;
          });
        }
      } catch (e) {
        setState(() {
          _isLoading = false;
        });
      }

    }
  }

  Future<void> _getUserMessage() async {
    try {
      final res = await CommonApi.getUserMessage(userCode: Global().userCode);
      if (res['code'] == '0') {
        Global().updateParkCode(res['data']['user']['industryParks']);
        Global().updateParkList(res['data']['userOrgs']['data'].cast<Map<String, dynamic>>());
        Global().updateOrgId(res['data']['user']['invOrgId']);
        Global().updateOrgName(res['data']['user']['industryParks']);
        if (!mounted) return;
        Get.offAllNamed("/home");
        setState(() {
          _isLoading = false;
        });
      }
    } catch(e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('已清除保存的账号信息'),
          backgroundColor: Colors.blue,
        ),
      );
      setState(() {
        _isLoading = false;
      });
    }
  }

  // 清除保存的账号
  Future<void> _clearSavedAccount() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('username');
    await prefs.remove('password');
    await prefs.remove('rememberMe');

    setState(() {
      _usernameController.clear();
      _passwordController.clear();
      _rememberMe = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('已清除保存的账号信息'),
        backgroundColor: Colors.blue,
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _loadSavedLoginInfo();
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    self = context;
    return Scaffold(
      body: Container(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20.0),
            child:Padding(
              padding: const EdgeInsets.all(24.0),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(
                      'assets/logo_round.png',
                      width: 100,    // 指定宽度
                      height: 100,   // 指定高度
                      fit: BoxFit.cover,
                    ),
                    const SizedBox(height: 20),
                    Text('1.0.0',
                      style: TextStyle(
                        color: Colors.blue,
                        fontSize: 20,
                      ),
                    ),
                    const SizedBox(height: 80),

                    // 用户名输入框
                    TextFormField(
                      controller: _usernameController,
                      decoration: InputDecoration(
                        labelText: '用户名',
                        prefixIcon: Icon(Icons.person, color: Colors.blue.shade600),
                        filled: true,
                        fillColor: Colors.transparent,
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return '请输入用户名';
                        }
                        if (value.length < 3) {
                          return '用户名至少3个字符';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 20),
                    // 密码输入框
                    TextFormField(
                      controller: _passwordController,
                      obscureText: !_isPasswordVisible,
                      decoration: InputDecoration(
                        labelText: '密码',
                        prefixIcon: Icon(Icons.lock, color: Colors.blue.shade600),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _isPasswordVisible ? Icons.visibility : Icons.visibility_off,
                            color: Colors.grey.shade600,
                          ),
                          onPressed: () {
                            setState(() {
                              _isPasswordVisible = !_isPasswordVisible;
                            });
                          },
                        ),

                        filled: true,
                        fillColor: Colors.transparent,
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return '请输入密码';
                        }
                        if (value.length < 6) {
                          return '密码至少6个字符';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // 记住密码和忘记密码
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // 记住密码
                        Row(
                          children: [
                            Checkbox(
                              value: _rememberMe,
                              onChanged: (value) {
                                setState(() {
                                  _rememberMe = value!;
                                });
                              },
                              activeColor: Colors.blue.shade600,
                            ),
                            Text(
                              '记住密码',
                              style: TextStyle(
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ],
                        ),

                        // 忘记密码
                        TextButton(
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('忘记密码功能暂未实现'),
                                backgroundColor: Colors.orange,
                              ),
                            );
                          },
                          child: Text(
                            '忘记密码？',
                            style: TextStyle(
                              color: Colors.blue.shade600,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),

                    // 登录按钮
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed:() {
                          _isLoading ? null : _handleLogin(context);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue.shade600,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 4,
                        ),
                        child: _isLoading
                            ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation(Colors.white),
                          ),
                        )
                            : Text(
                          '登录',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // 清除账号按钮
                    if (_usernameController.text.isNotEmpty)
                      TextButton(
                        onPressed: _clearSavedAccount,
                        child: Text(
                          '清除保存的账号',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 12,
                          ),
                        ),
                      ),

                    const SizedBox(height: 8),

                    // 注册新账号
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '没有账号？',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('注册功能暂未实现'),
                                backgroundColor: Colors.orange,
                              ),
                            );
                          },
                          child: Text(
                            '立即注册',
                            style: TextStyle(
                              color: Colors.blue.shade600,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}