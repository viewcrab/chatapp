class UserInfo {
  final String id;
  final String name;
  final String email;
  final String? avatar;
  final String token;
  
  UserInfo({
    required this.id,
    required this.name,
    required this.email,
    this.avatar,
    required this.token,
  });

  // 可选：添加 fromJson 和 toJson 方法用于序列化
  factory UserInfo.fromJson(Map<String, dynamic> json) {
    return UserInfo(
      id: json['id'],
      name: json['name'],
      email: json['email'],
      avatar: json['avatar'],
      token: json['token'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'avatar': avatar,
      'token': token,
    };
  }
}