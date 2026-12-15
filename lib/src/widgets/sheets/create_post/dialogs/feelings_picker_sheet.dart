import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../../../theme/app_theme.dart';
import '../constants/create_post_constants.dart';

Future<String?> showCreatePostFeelingsPicker(
  BuildContext context, {
  String? currentFeeling,
}) async {
  final colors = AppColors.of(context);
  String searchQuery = '';

  return showModalBottomSheet<String?>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setPickerState) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          decoration: BoxDecoration(
            color: colors.cardElevated,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: [
                  Text(
                    '¿Cómo te sientes o qué haces?',
                    style: TextStyle(
                      color: colors.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Spacer(),
                  if (currentFeeling != null)
                    TextButton(
                      onPressed: () {
                        Navigator.pop(ctx, '');
                      },
                      child: const Text('Quitar', style: TextStyle(color: Colors.redAccent)),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                onChanged: (val) => setPickerState(() => searchQuery = val.toLowerCase()),
                style: TextStyle(color: colors.text, fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Buscar sentimiento o actividad...',
                  hintStyle: TextStyle(color: colors.subtext, fontSize: 13),
                  prefixIcon: AdaptiveIcon(Icons.search_rounded, color: colors.subtext, size: 20),
                  isDense: true,
                  filled: true,
                  fillColor: colors.inputBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: ListView(
                  children: CreatePostConstants.feelingsCategories.entries.map((entry) {
                    final categoryTitle = entry.key;
                    final items = entry.value.where((item) {
                      if (searchQuery.isEmpty) return true;
                      return item['label']!.toLowerCase().contains(searchQuery);
                    }).toList();

                    if (items.isEmpty) return const SizedBox();

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 8, bottom: 8),
                          child: Text(
                            categoryTitle,
                            style: TextStyle(
                              color: colors.primary,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: items.map((item) {
                            final feelingString = '${item['emoji']} ${item['label']}';
                            final isSel = currentFeeling == feelingString;
                            return GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                Navigator.pop(ctx, feelingString);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: isSel ? colors.primary.withValues(alpha: 0.22) : colors.inputBg,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isSel ? colors.primary : colors.border.withValues(alpha: 0.6),
                                    width: isSel ? 1.5 : 1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(item['emoji']!, style: const TextStyle(fontSize: 16)),
                                    const SizedBox(width: 6),
                                    Text(
                                      item['label']!,
                                      style: TextStyle(
                                        color: isSel ? colors.primary : colors.text,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 10),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}
