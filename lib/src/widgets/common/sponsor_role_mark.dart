import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';

class SponsorRoleMark extends StatelessWidget {
  const SponsorRoleMark({super.key, this.size = 14});

  final double size;

  @override
  Widget build(BuildContext context) {
    const blue = Color(0xFF3196F5);
    return Tooltip(
      message: 'Patrocinador',
      child: Container(
        width: size * 1.55,
        height: size * 1.55,
        decoration: const BoxDecoration(
          color: blue,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: AdaptiveIcon(
          Icons.explore_rounded,
          size: size,
          color: Color(0xFF061B1A),
        ),
      ),
    );
  }
}
