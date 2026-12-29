// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:html' as html;
import 'dart:math' as math;

Future<String?> pickImageAsDataUrl({int maxBytes = 15 * 1024 * 1024}) async {
  final input = html.FileUploadInputElement()..accept = 'image/*';
  input.click();
  await input.onChange.first;
  final files = input.files;
  if (files == null || files.isEmpty) return null;
  final file = files.first;
  // ignore: avoid_print
  print(
      '[ImagePicker] 1. Selected file=${file.name} size=${file.size} type=${file.type}');
  if (file.size > maxBytes) {
    throw Exception('Ảnh vượt quá 15MB.');
  }
  final nameLower = file.name.toLowerCase();
  final isImageMime = file.type.startsWith('image/');
  final isImageExt = nameLower.endsWith('.jpg') ||
      nameLower.endsWith('.jpeg') ||
      nameLower.endsWith('.png') ||
      nameLower.endsWith('.webp') ||
      nameLower.endsWith('.avif') ||
      nameLower.endsWith('.bmp') ||
      nameLower.endsWith('.gif') ||
      nameLower.endsWith('.svg') ||
      nameLower.endsWith('.heic') ||
      nameLower.endsWith('.heif') ||
      nameLower.endsWith('.tif') ||
      nameLower.endsWith('.tiff');
  if (!isImageMime && !isImageExt) {
    throw Exception('Tệp được chọn không phải là ảnh.');
  }

  final reader = html.FileReader();
  final readCompleter = Completer<String?>();
  reader.onLoadEnd.listen((_) {
    if (!readCompleter.isCompleted) {
      readCompleter.complete(reader.result as String?);
    }
  });
  reader.onError.listen((_) {
    if (!readCompleter.isCompleted) {
      readCompleter.completeError(Exception('Không đọc được tệp ảnh.'));
    }
  });
  reader.readAsDataUrl(file);
  final rawDataUrl = await readCompleter.future;
  if (rawDataUrl == null || rawDataUrl.isEmpty) {
    throw Exception('Không đọc được dữ liệu ảnh.');
  }

  // Giải mã qua ImageElement + Canvas để kiểm tra ảnh hợp lệ, tự chuyển đổi
  // định dạng và thu nhỏ cạnh dài tối đa 1920px.
  final img = html.ImageElement();
  final loadCompleter = Completer<void>();
  img.onLoad.listen((_) {
    if (!loadCompleter.isCompleted) loadCompleter.complete();
  });
  img.onError.listen((_) {
    if (!loadCompleter.isCompleted) {
      loadCompleter.completeError(Exception(
          'Trình duyệt không hỗ trợ giải mã định dạng ảnh này (ví dụ HEIC/TIFF). Vui lòng chọn JPG, PNG, WebP, AVIF, GIF, BMP hoặc SVG.'));
    }
  });
  img.src = rawDataUrl;
  await loadCompleter.future;

  final w = img.naturalWidth;
  final h = img.naturalHeight;
  if (w <= 0 || h <= 0) {
    throw Exception('Ảnh không hợp lệ.');
  }
  const maxDim = 1920;
  final scale = math.min(1.0, maxDim / math.max(w, h));
  final targetW = math.max(1, (w * scale).round());
  final targetH = math.max(1, (h * scale).round());

  final canvas = html.CanvasElement(width: targetW, height: targetH);
  final ctx = canvas.context2D;
  ctx.drawImageScaled(img, 0, 0, targetW, targetH);
  final out = canvas.toDataUrl('image/jpeg', 0.88);
  // ignore: avoid_print
  print(
      '[ImagePicker] 2. Resized ${w}x$h -> ${targetW}x$targetH, dataUrl.length=${out.length}');
  return out;
}
