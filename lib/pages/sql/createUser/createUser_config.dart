import 'package:tdesign_flutter/tdesign_flutter.dart';

final Map<String, dynamic> formRules = {
  'userCode': {
    'type': 'text',
    'validate': () {

    }
  },
};

final List<Map<String, dynamic>> formItemConfig = [
  {
    'prop': 'userCode',
    'label': '帐号6',
    'type': 'text',
    'rules': [
      {
        'require': true,
        'validate': (value, context) {
          return true;
        }
      }
    ]
  }
];