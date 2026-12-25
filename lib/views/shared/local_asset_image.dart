import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';

class LocalAssetImage extends StatelessWidget {
  const LocalAssetImage({
    super.key,
    required this.imagePath,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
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
        color: AppColors.soft,
        alignment: Alignment.center,
        child: Icon(fallbackIcon, color: AppColors.brand),
      );

  @override
  Widget build(BuildContext context) {
    final path = imagePath?.trim() ?? '';
    final image = path.isEmpty
        ? _placeholder()
        : Image.asset(
            path,
            width: width,
            height: height,
            fit: fit,
            errorBuilder: (context, error, stackTrace) => _placeholder(),
          );
    return ClipRRect(borderRadius: borderRadius, child: image);
  }
}
