import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import 'adaptive_icon.dart';

class KiruxSheetOption<T> {
  final T value;
  final String label;
  final String? subtitle;
  final IconData icon;
  final Color? color;
  final bool destructive;
  final bool selected;

  const KiruxSheetOption({
    required this.value,
    required this.label,
    required this.icon,
    this.subtitle,
    this.color,
    this.destructive = false,
    this.selected = false,
  });
}

Future<T?> showKiruxOptionsSheet<T>(
  BuildContext context, {
  String? title,
  required List<KiruxSheetOption<T>> options,
}) {
  final colors = AppColors.of(context);
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) {
      final bottom = MediaQuery.paddingOf(ctx).bottom;
      return Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: EdgeInsets.fromLTRB(12, 10, 12, bottom + 10),
        decoration: BoxDecoration(
          color: colors.cardElevated,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: colors.border.withValues(alpha: 0.7)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: colors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            if (title != null && title.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 2, 10, 10),
                child: Text(
                  title,
                  style: TextStyle(
                    color: colors.text,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            for (final opt in options)
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => Navigator.pop(ctx, opt.value),
                  borderRadius: BorderRadius.circular(14),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 13,
                    ),
                    child: Row(
                      children: [
                        AdaptiveIcon(
                          opt.icon,
                          size: 21,
                          color: opt.destructive
                              ? Colors.redAccent
                              : (opt.color ?? colors.text),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                opt.label,
                                style: TextStyle(
                                  color: opt.destructive
                                      ? Colors.redAccent
                                      : colors.text,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (opt.subtitle != null &&
                                  opt.subtitle!.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  opt.subtitle!,
                                  style: TextStyle(
                                    color: colors.subtext,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (opt.selected)
                          AdaptiveIcon(
                            Icons.check_rounded,
                            size: 20,
                            color: colors.primary,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}
