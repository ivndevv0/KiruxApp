import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../../../theme/app_theme.dart';

Future<String?> showCreatePostCodeSnippetDialog(BuildContext context) async {
  final colors = AppColors.of(context);
  final codeCtrl = TextEditingController();
  String selectedLang = 'dart';
  final languages = ['dart', 'javascript', 'python', 'cpp', 'html', 'json', 'sql', 'css', 'rust'];

  return showDialog<String?>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setDialogState) {
        return AlertDialog(
          backgroundColor: colors.cardElevated,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Row(
            children: [
              AdaptiveIcon(Icons.code_rounded, color: colors.primary),
              const SizedBox(width: 10),
              Text('Insertar Código', style: TextStyle(color: colors.text, fontSize: 18)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedLang,
                  dropdownColor: colors.cardElevated,
                  decoration: InputDecoration(
                    labelText: 'Lenguaje',
                    labelStyle: TextStyle(color: colors.subtext),
                    filled: true,
                    fillColor: colors.inputBg,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  items: languages.map((lang) {
                    return DropdownMenuItem(
                      value: lang,
                      child: Text(lang.toUpperCase(), style: TextStyle(color: colors.text)),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setDialogState(() => selectedLang = val);
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: codeCtrl,
                  maxLines: 6,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                  decoration: InputDecoration(
                    hintText: '// Pega tu código aquí...',
                    hintStyle: TextStyle(color: colors.subtext.withValues(alpha: 0.6)),
                    filled: true,
                    fillColor: colors.inputBg,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancelar', style: TextStyle(color: colors.subtext)),
            ),
            ElevatedButton(
              onPressed: () {
                final rawCode = codeCtrl.text.trim();
                if (rawCode.isNotEmpty) {
                  Navigator.pop(ctx, '\n```$selectedLang\n$rawCode\n```\n');
                } else {
                  Navigator.pop(ctx);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.primary,
                foregroundColor: colors.onPrimary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Insertar'),
            ),
          ],
        );
      },
    ),
  );
}
