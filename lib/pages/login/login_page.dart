// pages/login/login_view.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'login_controller.dart';

class LoginPage extends GetView<LoginController> {
  const LoginPage({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // 注入 Controller
    final LoginController c = Get.put(LoginController());

    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Form(
              key: c.formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Logo
                  Image.asset(
                    'assets/logo_round.png',
                    width: 100,
                    height: 100,
                    fit: BoxFit.cover,
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    '1.0.0',
                    style: TextStyle(color: Colors.blue, fontSize: 20),
                  ),
                  const SizedBox(height: 80),

                  // ===== 用户名输入框 =====
                  TextFormField(
                    controller: c.usernameController,
                    decoration: InputDecoration(
                      labelText: '用户名',
                      prefixIcon: Icon(
                        Icons.person,
                        color: Colors.blue.shade600,
                      ),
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

                  // ===== 密码输入框（响应式） =====
                  Obx(
                    () => TextFormField(
                      controller: c.passwordController,
                      obscureText: !c.isPasswordVisible.value,
                      decoration: InputDecoration(
                        labelText: '密码',
                        prefixIcon: Icon(
                          Icons.lock,
                          color: Colors.blue.shade600,
                        ),
                        suffixIcon: IconButton(
                          icon: Icon(
                            c.isPasswordVisible.value
                                ? Icons.visibility
                                : Icons.visibility_off,
                            color: Colors.grey.shade600,
                          ),
                          onPressed: c.togglePasswordVisibility,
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
                  ),
                  const SizedBox(height: 16),

                  // ===== 记住密码 & 忘记密码（响应式） =====
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // 记住密码
                      Obx(
                        () => Row(
                          children: [
                            Checkbox(
                              value: c.rememberMe.value,
                              onChanged: c.toggleRememberMe,
                              activeColor: Colors.blue.shade600,
                            ),
                            Text(
                              '记住密码',
                              style: TextStyle(color: Colors.grey.shade700),
                            ),
                          ],
                        ),
                      ),
                      // 忘记密码
                      TextButton(
                        onPressed: c.forgotPassword,
                        child: Text(
                          '忘记密码？',
                          style: TextStyle(color: Colors.blue.shade600),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // ===== 登录按钮（响应式） =====
                  Obx(
                    () => SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: c.isLoading.value ? null : c.handleLogin,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue.shade600,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 4,
                        ),
                        child: c.isLoading.value
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation(
                                    Colors.white,
                                  ),
                                ),
                              )
                            : const Text(
                                '登录',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ===== 清除账号按钮（响应式） =====
                  c.usernameController.text.isNotEmpty
                      ? TextButton(
                          onPressed: c.clearSavedAccount,
                          child: Text(
                            '清除保存的账号',
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 12,
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                  const SizedBox(height: 8),

                  // ===== 注册新账号 =====
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '没有账号？',
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                      TextButton(
                        onPressed: c.register,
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
    );
  }
}
