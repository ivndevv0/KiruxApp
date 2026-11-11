import 'package:flutter/material.dart';
import '../../../../theme/app_theme.dart';

Future<String?> showCreatePostMusicDialog(
  BuildContext context, {
  String? currentMusic,
}) async {
  final colors = AppColors.of(context);
  final musicCtrl = TextEditingController(text: currentMusic ?? '');

  // Updated trending suggestions
  final quickMusic = [
    'Bad Bunny - DtMF',
    'Peso Pluma - La Durango',
    'Feid - Luna',
    'Karol G - Si Antes Te Hubiera Conocido',
    'Quevedo - Columbia',
    'Bizarrap & Shakira - BZRP Session 53',
    'The Weeknd - Timeless',
    'Kendrick Lamar - Not Like Us',
    'Sabrina Carpenter - Espresso',
    'Rosalía - Omega',
  ];

  return showDialog<String?>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: colors.cardElevated,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEC4899).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.music_note_rounded,
                    color: Color(0xFFEC4899),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Música',
                      style: TextStyle(
                        color: colors.text,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '¿Qué estás escuchando?',
                      style: TextStyle(
                        color: colors.subtext,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                if (currentMusic != null && currentMusic.isNotEmpty)
                  GestureDetector(
                    onTap: () => Navigator.pop(ctx, ''),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'Quitar',
                        style: TextStyle(
                          color: Colors.redAccent,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),

            // Text field
            TextField(
              controller: musicCtrl,
              style: TextStyle(color: colors.text, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Artista — Canción...',
                hintStyle: TextStyle(color: colors.subtext.withValues(alpha: 0.6)),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: colors.subtext,
                  size: 20,
                ),
                filled: true,
                fillColor: colors.inputBg,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFFEC4899), width: 1.2),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Trending label
            Text(
              'Tendencias',
              style: TextStyle(
                color: colors.subtext,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 10),

            // Song chips
            Wrap(
              spacing: 6,
              runSpacing: 7,
              children: quickMusic.map((song) {
                return GestureDetector(
                  onTap: () => musicCtrl.text = song,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: colors.inputBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: colors.border.withValues(alpha: 0.5),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.music_note_rounded,
                          size: 11,
                          color: Color(0xFFEC4899),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          song,
                          style: TextStyle(
                            color: colors.text,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),

            // Actions
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      'Cancelar',
                      style: TextStyle(
                        color: colors.subtext,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: () {
                      final val = musicCtrl.text.trim();
                      Navigator.pop(ctx, val.isNotEmpty ? val : '');
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFEC4899),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Guardar',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
