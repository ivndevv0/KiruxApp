import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../services/api/api_service.dart';
import '../../theme/app_theme.dart';

class ReportSheet extends StatefulWidget {
  final String postId;
  final String? reportedUserId;

  const ReportSheet({
    super.key,
    required this.postId,
    this.reportedUserId,
  });

  @override
  State<ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<ReportSheet> {
  String? _selectedCategory;
  String? _selectedSub;
  final TextEditingController _detailsController = TextEditingController();
  bool _sending = false;

  static const Map<String, Map<String, dynamic>> _categories = {
    'spam': {
      'label': 'Spam o Publicidad no deseada',
      'icon': Icons.mark_email_unread_rounded,
      'color': Color(0xFFF59E0B),
      'subs': [
        'Contenido repetitivo',
        'Publicidad engañosa',
        'Bots o cuentas falsas',
        'Enlaces maliciosos o estafas'
      ],
    },
    'offensive': {
      'label': 'Acoso o Lenguaje Ofensivo',
      'icon': Icons.sentiment_very_dissatisfied_rounded,
      'color': Color(0xFFEF4444),
      'subs': [
        'Insultos directos',
        'Discurso de odio',
        'Racismo o discriminación',
        'Acoso o ciberbullying'
      ],
    },
    'sexual': {
      'label': 'Contenido Sexual o Explícito',
      'icon': Icons.no_adult_content_rounded,
      'color': Color(0xFFEC4899),
      'subs': [
        'Contenido explícito o pornografía',
        'Menores en situación de riesgo',
        'Acoso sexual',
        'Desnudez no consentida'
      ],
    },
    'violence': {
      'label': 'Violencia o Autolesión',
      'icon': Icons.warning_rounded,
      'color': Color(0xFFDC2626),
      'subs': [
        'Amenazas directas',
        'Violencia gráfica explícita',
        'Incitación a la violencia',
        'Autolesión o suicidio'
      ],
    },
    'misinformation': {
      'label': 'Desinformación o Fraude',
      'icon': Icons.fact_check_rounded,
      'color': Color(0xFF8B5CF6),
      'subs': [
        'Noticias falsas o engaño',
        'Fraude o estafa económica',
        'Suplantación de identidad',
        'Manipulación dañina'
      ],
    },
    'privacy': {
      'label': 'Privacidad y Datos Personales',
      'icon': Icons.privacy_tip_rounded,
      'color': Color(0xFF0EA5E9),
      'subs': [
        'Datos personales expuestos (Doxxing)',
        'Fotos o videos sin consentimiento',
        'Información financiera privada'
      ],
    },
    'copyright': {
      'label': 'Infracción de Propiedad Intelectual',
      'icon': Icons.copyright_rounded,
      'color': Color(0xFF059669),
      'subs': [
        'Contenido plagiado',
        'Uso no autorizado de material con copyright',
        'Uso indebido de marca registrada'
      ],
    },
    'other': {
      'label': 'Otro motivo',
      'icon': Icons.help_outline_rounded,
      'color': Color(0xFF6B7280),
      'subs': [
        'Comportamiento sospechoso',
        'No encaja en las opciones anteriores'
      ],
    },
  };

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final cat = _selectedCategory;
    if (cat == null) return;
    final catData = _categories[cat]!;
    final catLabel = catData['label'] as String;
    final sub = _selectedSub;
    final reason = sub != null ? '$catLabel: $sub' : catLabel;
    final details = _detailsController.text.trim();

    setState(() => _sending = true);
    HapticFeedback.mediumImpact();

    try {
      await ApiService.reportPost(
        widget.postId,
        reason,
        details: details.isNotEmpty ? details : null,
        reportedUserId: widget.reportedUserId,
      );

      if (mounted) {
        final messenger = ScaffoldMessenger.of(context);
        Navigator.pop(context);
        messenger.showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                AdaptiveIcon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Reporte enviado correctamente. Nuestro equipo revisará el contenido.',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            backgroundColor: AppTheme.primaryColor,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const AdaptiveIcon(Icons.error_outline_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'No se pudo enviar el reporte: $e',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final bg = colors.cardElevated;
    final textColor = colors.text;
    final subColor = colors.subtext;
    final cardBg = colors.inputBg;
    final borderColor = colors.border;

    final subs = _selectedCategory != null
        ? List<String>.from(_categories[_selectedCategory]!['subs'] as List)
        : <String>[];

    final canSubmit = _selectedCategory != null && !_sending;

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      expand: false,
      builder: (_, ctrl) => Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 30,
              offset: const Offset(0, -6),
            ),
          ],
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.red.withValues(alpha: 0.2)),
                    ),
                    child: const AdaptiveIcon(Icons.flag_rounded, color: Colors.red, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Reportar publicación',
                          style: TextStyle(
                            color: textColor,
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Tu reporte es completamente anónimo y confidencial',
                          style: TextStyle(color: subColor, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: AdaptiveIcon(Icons.close_rounded, color: subColor),
                    onPressed: () => Navigator.pop(context),
                    style: IconButton.styleFrom(
                      backgroundColor: colors.inputBg,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: colors.divider),
            Expanded(
              child: ListView(
                controller: ctrl,
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                children: [
                  Text(
                    '1. SELECCIONA EL MOTIVO PRINCIPAL',
                    style: TextStyle(
                      color: subColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ..._categories.entries.map((e) {
                    final isSelected = _selectedCategory == e.key;
                    final color = e.value['color'] as Color;
                    return GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _selectedCategory = e.key;
                          _selectedSub = null;
                        });
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: isSelected ? color.withValues(alpha: 0.12) : cardBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isSelected ? color : borderColor.withValues(alpha: 0.6),
                            width: isSelected ? 1.8 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: isSelected ? 0.25 : 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: AdaptiveIcon(
                                e.value['icon'] as IconData,
                                color: color,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                e.value['label'] as String,
                                style: TextStyle(
                                  color: isSelected ? color : textColor,
                                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            if (isSelected)
                              AdaptiveIcon(Icons.check_circle_rounded, color: color, size: 20),
                          ],
                        ),
                      ),
                    );
                  }),

                  if (_selectedCategory != null && subs.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text(
                      '2. ESPECIFICA EL DETALLE (OPCIONAL)',
                      style: TextStyle(
                        color: subColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: subs.map((sub) {
                        final isSelected = _selectedSub == sub;
                        final color = _categories[_selectedCategory]!['color'] as Color;
                        return GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _selectedSub = isSelected ? null : sub;
                            });
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: isSelected ? color.withValues(alpha: 0.15) : cardBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSelected ? color : borderColor,
                                width: isSelected ? 1.5 : 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (isSelected) ...[
                                  AdaptiveIcon(Icons.check_rounded, color: color, size: 14),
                                  const SizedBox(width: 6),
                                ],
                                Text(
                                  sub,
                                  style: TextStyle(
                                    color: isSelected ? color : textColor,
                                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],

                  if (_selectedCategory != null) ...[
                    const SizedBox(height: 20),
                    Text(
                      '3. INFORMACIÓN ADICIONAL (OPCIONAL)',
                      style: TextStyle(
                        color: subColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _detailsController,
                      maxLines: 3,
                      style: TextStyle(fontSize: 14, color: textColor),
                      decoration: InputDecoration(
                        hintText: 'Añade cualquier detalle que nos ayude a evaluar este reporte...',
                        hintStyle: TextStyle(color: subColor.withValues(alpha: 0.7), fontSize: 13),
                        filled: true,
                        fillColor: cardBg,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: borderColor),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: borderColor),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: colors.primary, width: 1.5),
                        ),
                        contentPadding: const EdgeInsets.all(14),
                      ),
                    ),
                  ],

                  const SizedBox(height: 20),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                8,
                18,
                MediaQuery.of(context).padding.bottom + 14,
              ),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: canSubmit ? _send : null,
                  icon: _sending
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const AdaptiveIcon(Icons.send_rounded, size: 18),
                  label: Text(
                    _sending ? 'Enviando reporte...' : 'Enviar reporte',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red.shade600,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.red.withValues(alpha: 0.25),
                    disabledForegroundColor: Colors.white.withValues(alpha: 0.5),
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
