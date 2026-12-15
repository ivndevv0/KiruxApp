import 'dart:async';

import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../models/system/update_model.dart';
import '../../services/system/update_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/url_helper.dart';
import '../common/managed_animation_image.dart';

const _updateIntroDuration = Duration(seconds: 5);
const _updateIntroTransitionDuration = Duration(milliseconds: 220);
const _updateIntroAsset = 'assets/images/kirux-update-intro.gif';

class UpdateDialog extends StatefulWidget {
  final UpdateModel update;
  final bool showLater;

  const UpdateDialog({
    super.key,
    required this.update,
    this.showLater = true,
  });

  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> {
  Timer? _introTimer;

  @override
  void initState() {
    super.initState();
    _introTimer = Timer(
      _updateIntroDuration + _updateIntroTransitionDuration,
      _continueToUpdater,
    );
  }

  void _continueToUpdater() {
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  void dispose() {
    _introTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canDismiss = widget.showLater && !widget.update.mandatory;

    return PopScope(
      canPop: canDismiss,
      child: Material(
        color: const Color(0xFF07140E),
        child: SizedBox.expand(
          child: ManagedAnimationImage(
            mediaKey: 'update_intro',
            fallbackAsset: _updateIntroAsset,
            fit: BoxFit.cover,
            alignment: Alignment.center,
            filterQuality: FilterQuality.medium,
            semanticLabel: 'Kirux está preparando una actualización',
          ),
        ),
      ),
    );
  }
}

class _LegacyUpdateDialog extends StatelessWidget {
  final UpdateModel update;
  final bool showLater;

  const _LegacyUpdateDialog({required this.update, required this.showLater});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return AlertDialog(
      backgroundColor: colors.cardElevated,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: colors.primary.withValues(alpha: 0.3)),
      ),
      title: Text(
        update.title.isNotEmpty ? update.title : 'Kirux v${update.version}',
        textAlign: TextAlign.center,
        style: TextStyle(color: colors.text, fontWeight: FontWeight.w900),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AdaptiveIcon(Icons.system_update_rounded, size: 42, color: colors.primary),
            const SizedBox(height: 12),
            Text(
              'Versión ${update.version} (Build ${update.versionCode}) lista para instalar.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.subtext, fontSize: 13),
            ),
            if (update.changelog.isNotEmpty) ...[
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Novedades',
                  style: TextStyle(
                      color: colors.primary, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 6),
              ...update.changelog.take(3).map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('• ', style: TextStyle(color: colors.primary)),
                          Expanded(
                            child: Text(item,
                                style: TextStyle(
                                    color: colors.text, fontSize: 12)),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
          ],
        ),
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        if (showLater && !update.mandatory)
          TextButton(
            onPressed: () {
              UpdateService.recordUpdatePopupDismissed();
              Navigator.of(context).pop();
            },
            child: const Text('Más tarde'),
          ),
        TextButton.icon(
          onPressed: () => UrlHelper.launchDiscord(),
          icon: const AdaptiveIcon(Icons.discord, size: 16),
          label: const Text('Discord'),
          style: TextButton.styleFrom(foregroundColor: const Color(0xFF5865F2)),
        ),
        FilledButton.icon(
          onPressed: () {
            Navigator.of(context).pop();
            UpdateService.showVersionBottomSheet(context);
          },
          icon: const AdaptiveIcon(Icons.download_rounded, size: 18),
          label: const Text('Descargar e instalar'),
        ),
      ],
    );
  }
}

Future<void> showUpdateDialog(
  BuildContext context,
  UpdateModel update, {
  bool showLater = true,
}) async {
  final canDismiss = showLater && !update.mandatory;

  final isMobile = !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  if (!isMobile) {
    await showDialog<void>(
      context: context,
      barrierDismissible: !update.mandatory,
      builder: (_) => _LegacyUpdateDialog(update: update, showLater: showLater),
    );
    return;
  }

  final continueToUpdater = await showGeneralDialog<bool>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: canDismiss,
    barrierLabel: canDismiss ? 'Cerrar aviso de actualización' : null,
    barrierColor: Colors.black,
    transitionDuration: _updateIntroTransitionDuration,
    pageBuilder: (_, __, ___) => UpdateDialog(
      update: update,
      showLater: showLater,
    ),
    transitionBuilder: (_, animation, __, child) => FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
      child: child,
    ),
  );

  if (continueToUpdater == true && context.mounted) {
    await UpdateService.showVersionBottomSheet(context);
  } else if (canDismiss) {
    UpdateService.recordUpdatePopupDismissed();
  }
}
