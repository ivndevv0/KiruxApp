import 'package:flutter/material.dart';

import '../../services/system/managed_media_service.dart';

class ManagedAnimationImage extends StatelessWidget {
  final String mediaKey;
  final String fallbackAsset;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Alignment alignment;
  final FilterQuality filterQuality;
  final String? semanticLabel;

  const ManagedAnimationImage({
    super.key,
    required this.mediaKey,
    required this.fallbackAsset,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.center,
    this.filterQuality = FilterQuality.medium,
    this.semanticLabel,
  });

  Widget _fallback() => Image.asset(
        fallbackAsset,
        width: width,
        height: height,
        fit: fit,
        alignment: alignment,
        filterQuality: filterQuality,
        gaplessPlayback: true,
        semanticLabel: semanticLabel,
      );

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: ManagedMediaService.revision,
        builder: (context, _, __) {
          final url = ManagedMediaService.urlFor(mediaKey);
          if (url == null) return _fallback();
          return Image.network(
            url,
            key: ValueKey('$mediaKey:$url'),
            width: width,
            height: height,
            fit: fit,
            alignment: alignment,
            filterQuality: filterQuality,
            gaplessPlayback: true,
            semanticLabel: semanticLabel,
            loadingBuilder: (context, child, progress) =>
                progress == null ? child : _fallback(),
            errorBuilder: (context, error, stackTrace) => _fallback(),
          );
        },
      );
}
