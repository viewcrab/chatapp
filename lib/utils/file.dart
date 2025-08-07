import 'package:file_picker/file_picker.dart';

// 选择音频文件（返回文件路径列表）
Future<List<String>> pickMusicFiles() async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.audio, // 限制为音频文件
    allowMultiple: true, // 允许多选
  );

  if (result == null) return [];
  return result.files
      .map((file) => file.path!)
      .where((path) => path != null)
      .toList();
}
