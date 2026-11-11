import 'package:flutter/material.dart';
import '../../../../theme/app_theme.dart';

class CharacterRing extends StatelessWidget {
  final int count;
  final int maxChars;
  final AppColors colors;

  const CharacterRing({
    super.key,
    required this.count,
    required this.maxChars,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final remaining = maxChars - count;
    final progress = (count / maxChars).clamp(0.0, 1.0);
    final isNearLimit = remaining < 40;
    final isOverLimit = remaining < 0;

    final ringColor = isOverLimit
        ? AppTheme.errorColor
        : isNearLimit
            ? AppTheme.warningColor
            : colors.primary;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isNearLimit || count > 0)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Text(
              '$remaining',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: isOverLimit
                    ? AppTheme.errorColor
                    : isNearLimit
                        ? AppTheme.warningColor
                        : colors.subtext,
              ),
            ),
          ),
        SizedBox(
          width: 22,
          height: 22,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CircularProgressIndicator(
                value: 1.0,
                strokeWidth: 2.3,
                valueColor: AlwaysStoppedAnimation<Color>(
                  colors.border.withValues(alpha: 0.35),
                ),
              ),
              CircularProgressIndicator(
                value: progress,
                strokeWidth: 2.3,
                valueColor: AlwaysStoppedAnimation<Color>(ringColor),
                strokeCap: StrokeCap.round,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
