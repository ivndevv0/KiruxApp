import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../models/system/update_model.dart';
import '../../services/system/update_service.dart';
import '../../theme/app_theme.dart';

class UpdateDialog extends StatefulWidget {
  final UpdateModel update;
  final bool showLater;
  final bool asSheet;

  const UpdateDialog({
    super.key,
    required this.update,
    this.showLater = true,
    this.asSheet = false,
  });

  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> {
  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final canDismiss = widget.showLater && !widget.update.mandatory;
    final isIOS = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

    final content = <Widget>[
      Center(
        child: AdaptiveIcon(
          Icons.system_update_alt_rounded,
          size: 36,
          color: colors.primary,
        ),
      ),
      const SizedBox(height: 14),
      Text(
        isIOS ? 'Actualización de Kirux' : 'Nueva APK disponible',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: colors.text,
          fontSize: 20,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(height: 6),
      Text(
        'Versión ${widget.update.version} · Build ${widget.update.versionCode}',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: colors.subtext,
          fontSize: 14,
        ),
      ),
      if (widget.update.changelog.isNotEmpty) ...[
        const SizedBox(height: 18),
        Text(
          'Novedades',
          style: TextStyle(
            color: colors.text,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        ...widget.update.changelog.take(4).map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('• ', style: TextStyle(color: colors.primary)),
                    Expanded(
                      child: Text(
                        item,
                        style: TextStyle(
                          color: colors.subtext,
                          height: 1.35,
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
        onPressed: () => Navigator.of(context).pop(true),
        icon: const AdaptiveIcon(Icons.download_rounded),
        label: const Text('Descargar e instalar'),
        style: FilledButton.styleFrom(
          backgroundColor: colors.primary,
          foregroundColor: colors.onPrimary,
          padding: const EdgeInsets.symmetric(vertical: 13),
        ),
      ),
      if (canDismiss) ...[
        const SizedBox(height: 6),
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Más tarde'),
        ),
      ],
    ];

    if (widget.asSheet) {
      return PopScope(
        canPop: canDismiss,
        child: Container(
          width: double.infinity,
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.92,
          ),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(color: colors.border),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: colors.border,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ...content,
                ],
              ),
            ),
          ),
        ),
      );
    }

    return PopScope(
      canPop: canDismiss,
      child: Scaffold(
        backgroundColor: colors.bg,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: colors.card,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: colors.border),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: content,
                  ),
                ),
              ),
            ),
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

  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
    final result = await showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      isDismissible: canDismiss,
      enableDrag: canDismiss,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (_) => UpdateDialog(
        update: update,
        showLater: showLater,
        asSheet: true,
      ),
    );
    if (result == true && context.mounted) {
      await UpdateService.showVersionBottomSheet(context);
    } else if (canDismiss) {
      UpdateService.recordUpdatePopupDismissed();
    }
    return;
  }

  final continueToUpdater = await showGeneralDialog<bool>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: canDismiss,
    barrierLabel: canDismiss ? 'Cerrar aviso de actualización' : null,
    barrierColor: Colors.black,
    transitionDuration: const Duration(milliseconds: 400),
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
