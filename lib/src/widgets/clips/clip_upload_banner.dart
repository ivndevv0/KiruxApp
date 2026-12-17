import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../services/media/clip_upload_service.dart';
import '../../theme/app_theme.dart';
import '../common/adaptive_icon.dart';

class ClipUploadBanner extends StatelessWidget {
  final VoidCallback? onOpenClips;
  const ClipUploadBanner({super.key, this.onOpenClips});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ClipUploadService.instance,
      builder: (context, _) {
        final svc = ClipUploadService.instance;
        if (!svc.isVisible) return const SizedBox.shrink();

        final colors = AppColors.of(context);
        final hasCover = !kIsWeb &&
            svc.coverPath != null &&
            svc.coverPath!.isNotEmpty &&
            File(svc.coverPath!).existsSync();
        final isError = svc.error != null;
        final isDone = svc.isCompleted;

        return SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: isDone ? onOpenClips : null,
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colors.cardElevated.withValues(alpha: 0.96),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isError
                          ? colors.error.withValues(alpha: 0.55)
                          : (isDone
                              ? colors.primary.withValues(alpha: 0.55)
                              : colors.border),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.28),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          width: 40,
                          height: 52,
                          color: const Color(0xFF141A17),
                          child: hasCover
                              ? Image.file(
                                  File(svc.coverPath!),
                                  width: 40,
                                  height: 52,
                                  fit: BoxFit.cover,
                                )
                              : Center(
                                  child: AdaptiveIcon(
                                    Icons.play_circle_outline_rounded,
                                    color: colors.primary,
                                    size: 22,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    isError
                                        ? 'Error al subir clip'
                                        : (isDone
                                            ? 'Clip publicado'
                                            : 'Subiendo clip…'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: isError
                                          ? colors.error
                                          : colors.text,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                if (!isError && !isDone)
                                  Text(
                                    '${svc.percent}%',
                                    style: TextStyle(
                                      color: colors.primary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              isError
                                  ? svc.error!
                                  : (isDone
                                      ? 'Toca para verlo en Clips'
                                      : (svc.title ?? 'Procesando vídeo…')),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colors.subtext,
                                fontSize: 12,
                              ),
                            ),
                            if (!isError) ...[
                              const SizedBox(height: 7),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: isDone ? 1.0 : svc.progress,
                                  minHeight: 4,
                                  backgroundColor:
                                      colors.border.withValues(alpha: 0.4),
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    colors.primary,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (isError) ...[
                        const SizedBox(width: 6),
                        TextButton(
                          onPressed: svc.retry,
                          style: TextButton.styleFrom(
                            foregroundColor: colors.primary,
                            visualDensity: VisualDensity.compact,
                          ),
                          child: const Text('Reintentar'),
                        ),
                        IconButton(
                          onPressed: svc.dismiss,
                          icon: AdaptiveIcon(Icons.close_rounded,
                              size: 18, color: colors.subtext),
                          visualDensity: VisualDensity.compact,
                        ),
                      ] else if (isDone) ...[
                        const SizedBox(width: 8),
                        AdaptiveIcon(Icons.check_circle_rounded,
                            color: colors.primary, size: 22),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
