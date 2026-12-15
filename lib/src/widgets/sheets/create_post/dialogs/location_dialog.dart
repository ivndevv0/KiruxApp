import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../../../theme/app_theme.dart';

Future<String?> showCreatePostLocationDialog(
  BuildContext context, {
  String? currentLocation,
}) async {
  final colors = AppColors.of(context);
  final locCtrl = TextEditingController(text: currentLocation ?? '');
  final quickLocations = [
    'Madrid, España',
    'Barcelona, España',
    'Buenos Aires, Argentina',
    'Ciudad de México',
    'Bogotá, Colombia',
    'Santiago, Chile',
    'Tokyo, Japón',
    'En Casa 🏠',
    'En la Oficina 💼',
    'De Vacaciones 🏖️',
  ];

  return showDialog<String?>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: colors.cardElevated,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Row(
        children: [
          const AdaptiveIcon(Icons.location_on_rounded, color: Color(0xFF38BDF8)),
          const SizedBox(width: 8),
          Text('Añadir Ubicación', style: TextStyle(color: colors.text, fontSize: 18)),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: locCtrl,
            style: TextStyle(color: colors.text),
            decoration: InputDecoration(
              hintText: '¿Dónde te encuentras?',
              hintStyle: TextStyle(color: colors.subtext),
              filled: true,
              fillColor: colors.inputBg,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Sugerencias rápidas:',
            style: TextStyle(color: colors.subtext, fontSize: 11, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: quickLocations.map((loc) {
              return GestureDetector(
                onTap: () {
                  locCtrl.text = loc;
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: colors.inputBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: colors.border.withValues(alpha: 0.5)),
                  ),
                  child: Text(loc, style: TextStyle(color: colors.text, fontSize: 11)),
                ),
              );
            }).toList(),
          ),
        ],
      ),
      actions: [
        if (currentLocation != null)
          TextButton(
            onPressed: () {
              Navigator.pop(ctx, '');
            },
            child: const Text('Quitar', style: TextStyle(color: Colors.redAccent)),
          ),
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text('Cancelar', style: TextStyle(color: colors.subtext)),
        ),
        ElevatedButton(
          onPressed: () {
            final val = locCtrl.text.trim();
            Navigator.pop(ctx, val.isNotEmpty ? val : '');
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF38BDF8),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: const Text('Guardar'),
        ),
      ],
    ),
  );
}
