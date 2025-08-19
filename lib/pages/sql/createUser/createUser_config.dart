import 'package:tdesign_flutter/tdesign_flutter.dart';

final Map<String, TDFormValidation> formRules = {
  'userCode': TDFormValidation(
    validate: (value) => value == null || value.isEmpty ? 'empty' : null,
    errorMessage: '输入不能为空',
    type: TDFormItemType.input,
  ),
};
