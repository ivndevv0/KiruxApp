import 'package:flutter/material.dart';
import '../../models/system/update_model.dart';
import '../../services/system/update_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/url_helper.dart';

class UpdateDialog extends StatelessWidget {
  final UpdateModel update;
  final bool showLater;

  const UpdateDialog({
    super.key,
    required this.update,
    this.showLater = true,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final cardBg = colors.cardElevated;
    final textColor = colors.text;
    final subtextColor = colors.subtext;

    return AlertDialog(
      backgroundColor: cardBg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
          color: colors.primary.withValues(alpha: 0.3),
        ),
      ),
      contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              gradient: colors.primaryGradient,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: colors.primary.withValues(alpha: 0.35),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Icon(
              Icons.system_update_rounded,
              color: colors.onPrimary,
              size: 36,
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: colors.primary.withValues(alpha: 0.3)),
            ),
            child: Text(
              'NUEVA ACTUALIZACIÓN',
              style: TextStyle(
                color: colors.primary,
                fontWeight: FontWeight.w800,
                fontSize: 12,
                letterSpacing: 1.1,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            update.title.isNotEmpty ? update.title : 'Kirux v${update.version}',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.w900,
              fontSize: 18,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Versión ${update.version} (Build ${update.versionCode}) lista para instalar desde el servidor.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: subtextColor,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          if (update.changelog.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.inputBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: colors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Novedades:',
                    style: TextStyle(
                      color: colors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ...update.changelog.take(3).map((item) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('• ', style: TextStyle(color: colors.primary, fontWeight: FontWeight.bold)),
                            Expanded(
                              child: Text(
                                item,
                                style: TextStyle(color: textColor, fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                      )),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                UpdateService.showVersionBottomSheet(context);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.primary,
                foregroundColor: colors.onPrimary,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.download_rounded, size: 20),
              label: const Text(
                'Descargar e Instalar',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  onPressed: () => UrlHelper.launchDiscord(),
                  icon: const Icon(Icons.discord, size: 16),
                  label: const Text('Discord'),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF5865F2),
                  ),
                ),
              ),
              if (showLater && !update.mandatory)
                Expanded(
                  child: TextButton(
                    onPressed: () {
                      UpdateService.recordUpdatePopupDismissed();
                      Navigator.of(context).pop();
                    },
                    child: Text(
                      'Más tarde',
                      style: TextStyle(
                        color: subtextColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> showUpdateDialog(BuildContext context, UpdateModel update, {bool showLater = true}) async {
  await showDialog(
    context: context,
    barrierDismissible: !update.mandatory,
    builder: (_) => UpdateDialog(update: update, showLater: showLater),
  );
}
