import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';

const adminBg = Color(0xFF080B09);
const adminSurface = Color(0xFF111816);
const adminBorder = Color(0xFF26332D);
const adminText = Color(0xFFF1F5F9);
const adminSub = Color(0xFF9CA5AD);

BoxDecoration adminCardDeco({Color? border, Color? color}) => BoxDecoration(
      color: color ?? adminSurface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: border ?? adminBorder.withValues(alpha: 0.8)),
    );

class AdminSectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  const AdminSectionHeader({
    super.key,
    required this.title,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Row(children: [
        AdaptiveIcon(icon, color: color, size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Text(title,
              style: TextStyle(
                  color: color, fontWeight: FontWeight.w800, fontSize: 15)),
        ),
      ]);
}

class AdminChip extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;
  const AdminChip({
    super.key,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withValues(alpha: 0.4)),
          ),
          child: Text(label,
              style: TextStyle(
                  color: color, fontSize: 11, fontWeight: FontWeight.w700)),
        ),
      );
}
