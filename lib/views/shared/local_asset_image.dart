import 'dart:convert';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_colors.dart';

class LocalAssetImage extends StatelessWidget {
  const LocalAssetImage({
    super.key,
    required this.imagePath,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.fallbackIcon = Icons.content_cut_rounded,
    this.borderRadius = BorderRadius.zero,
  });

  final String? imagePath;
  final double? width;
  final double? height;
  final BoxFit fit;
  final IconData fallbackIcon;
  final BorderRadius borderRadius;

  Widget _placeholder() => Container(
        width: width,
        height: height,
        color: AppColors.surface,
        alignment: Alignment.center,
        child: Icon(fallbackIcon, color: AppColors.brand),
      );

  @override
  Widget build(BuildContext context) {
    final path = imagePath?.trim() ?? '';
    Widget image;
    if (path.isEmpty) {
      image = _placeholder();
    } else if (path.startsWith('data:image/')) {
      final comma = path.indexOf(',');
      if (comma > 0) {
        try {
          // Bỏ khoảng trắng/xuống dòng nếu dữ liệu base64 bị định dạng lại.
          final payload =
              path.substring(comma + 1).replaceAll(RegExp(r'\s+'), '');
          final bytes = base64Decode(payload);
          image = Image.memory(
            bytes,
            width: width,
            height: height,
            fit: fit,
            gaplessPlayback: true,
            errorBuilder: (context, error, stackTrace) => _placeholder(),
          );
        } catch (_) {
          image = _placeholder();
        }
      } else {
        image = _placeholder();
      }
    } else if (path.startsWith('http://') || path.startsWith('https://')) {
      image = Image.network(
        path,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (context, error, stackTrace) => _placeholder(),
      );
    } else {
      image = Image.asset(
        path,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (context, error, stackTrace) => _placeholder(),
      );
    }
    return ClipRRect(
      borderRadius: borderRadius,
      child: Container(
        width: width,
        height: height,
        color: AppColors.surface,
        child: image,
      ),
    );
  }
}
