class UserModel {
  String? refreshToken;
  String? token;
  String? userCode;
  String? mobile;
  String? nickName;
  String? name;
  String? avatar;
  String? id;

  UserModel({
    this.refreshToken,
    this.token,
    this.userCode,
    this.mobile,
    this.nickName,
    this.name,
    this.avatar,
    this.id,
  });

  // 从 JSON 创建
  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      refreshToken: json['refershToken'] ?? json['refreshToken'],
      token: json['token'],
      userCode: json['userCode'],
      mobile: json['mobile'],
      nickName: json['nickName'],
      name: json['name'],
      avatar: json['avatar'],
      id: json['id'],
    );
  }


  // 转为 JSON
  Map<String, dynamic> toJson() {
    return {
      'refershToken': refreshToken,
      'token': token,
      'userCode': userCode,
      'mobile': mobile,
      'nickName': nickName,
      'name': name,
      'avatar': avatar,
      'id': id,
    };
  }

  // 复制并更新
  UserModel copyWith({
    String? refreshToken,
    String? token,
    String? userCode,
    String? mobile,
    String? nickName,
    String? name,
    String? avatar,
    String? id,
  }) {
    return UserModel(
      refreshToken: refreshToken ?? this.refreshToken,
      token: token ?? this.token,
      userCode: userCode ?? this.userCode,
      mobile: mobile ?? this.mobile,
      nickName: nickName ?? this.nickName,
      name: name ?? this.name,
      avatar: avatar ?? this.avatar,
      id: id ?? this.id,
    );
  }
}