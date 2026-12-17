import 'package:flutter/material.dart';

class AuthCrystalBackground extends StatelessWidget {
  final Widget child;
  const AuthCrystalBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/maintenance_crystal.jpg',
              fit: BoxFit.cover, excludeFromSemantics: true),
          ColoredBox(
              color: Theme.of(context)
                  .scaffoldBackgroundColor
                  .withValues(alpha: .82)),
          child,
        ],
      );
}
