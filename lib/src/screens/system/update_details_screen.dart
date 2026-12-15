import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../models/system/update_model.dart';
import '../../services/system/update_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/url_helper.dart';

class UpdateDetailsScreen extends StatelessWidget {
  final UpdateModel update;

  const UpdateDetailsScreen({super.key, required this.update});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final downloadUrl = UpdateService.normalizeApkUrl(update.apkUrl);

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.bg,
        elevation: 0,
        leading: IconButton(
          icon: AdaptiveIcon(Icons.arrow_back_ios_new_rounded,
              color: colors.text),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Actualizaciones',
          style: TextStyle(color: colors.text, fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AdaptiveIcon(
                    Icons.system_update_alt_rounded,
                    color: colors.primary,
                    size: 30,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    update.updateAvailable
                        ? 'Actualización disponible'
                        : 'Versión publicada',
                    style: TextStyle(
                      color: colors.text,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Kirux v${update.version} · Build ${update.versionCode}',
                    style: TextStyle(
                      color: colors.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Versión instalada: v${update.currentVersion} · Build ${update.currentBuild}',
                    style: TextStyle(color: colors.subtext, fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (update.changelog.isNotEmpty) ...[
              Text(
                'Novedades',
                style: TextStyle(
                  color: colors.text,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              ...update.changelog.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('• ', style: TextStyle(color: colors.primary)),
                      Expanded(
                        child: Text(
                          item,
                          style: TextStyle(
                            color: colors.subtext,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: downloadUrl == null
                  ? null
                  : () => UrlHelper.openUrl(downloadUrl),
              icon: const AdaptiveIcon(Icons.download_rounded),
              label: const Text('Descargar actualización'),
              style: FilledButton.styleFrom(
                backgroundColor: colors.primary,
                foregroundColor: colors.onPrimary,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
            if (downloadUrl == null) ...[
              const SizedBox(height: 8),
              Text(
                'Esta versión no tiene un enlace de descarga HTTPS disponible.',
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.subtext, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
