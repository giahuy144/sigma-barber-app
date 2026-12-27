// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:html' as html;

Future<String?> pickImageAsDataUrl({int maxBytes = 2 * 1024 * 1024}) async {
  final input = html.FileUploadInputElement()
    ..accept = 'image/jpeg,image/png,image/webp';
  input.click();
  await input.onChange.first;
  final files = input.files;
  if (files == null || files.isEmpty) return null;
  final file = files.first;
  if (file.size > maxBytes) {
    throw Exception('Ảnh vượt quá 2MB.');
  }
  final reader = html.FileReader();
  final completer = Completer<String?>();
  reader.onLoadEnd.listen((_) {
    if (!completer.isCompleted) {
      completer.complete(reader.result as String?);
    }
  });
  reader.onError.listen((_) {
    if (!completer.isCompleted) {
      completer.completeError(Exception('Không đọc được tệp ảnh.'));
    }
  });
  reader.readAsDataUrl(file);
  return completer.future;
}
