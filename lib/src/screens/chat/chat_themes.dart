import 'package:flutter/material.dart';

enum ChatStyle {
  whatsapp,
  instagram,
  kirux,
}

class ChatTheme {
  final String id;
  final String name;
  final String description;
  final ChatStyle style;
  final Color primary;
  final Color secondary;
  final Color background;
  final Color appBarBg;
  final LinearGradient? appBarGradient;
  final Color bubbleMine;
  final LinearGradient? bubbleMineGradient;
  final Color bubbleOther;
  final Color textMine;
  final Color textOther;
  final Color timeMineColor;
  final Color timeOtherColor;
  final Color inputBg;
  final Color inputBorder;
  final Color checkColor;
  final bool showDoodle;
  final Color doodleColor;

  bool get isLight => background.computeLuminance() > 0.5;

  const ChatTheme({
    required this.id,
    required this.name,
    required this.description,
    required this.style,
    required this.primary,
    required this.secondary,
    required this.background,
    required this.appBarBg,
    this.appBarGradient,
    required this.bubbleMine,
    this.bubbleMineGradient,
    required this.bubbleOther,
    required this.textMine,
    required this.textOther,
    required this.timeMineColor,
    required this.timeOtherColor,
    required this.inputBg,
    required this.inputBorder,
    required this.checkColor,
    this.showDoodle = false,
    this.doodleColor = Colors.white10,
  });

  static const List<ChatTheme> allThemes = [
    ChatTheme(
      id: 'esmeralda',
      name: 'Esmeralda',
      description: 'Minimalismo oscuro con acento verde esmeralda',
      style: ChatStyle.kirux,
      primary: Color(0xFF10D466),
      secondary: Color(0xFF14B8A6),
      background: Color(0xFF060908),
      appBarBg: Color(0xFF0B110E),
      appBarGradient: LinearGradient(
        colors: [Color(0xFF0A1410), Color(0xFF0B110E)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      bubbleMine: Color(0xFF10D466),
      bubbleMineGradient: LinearGradient(
        colors: [Color(0xFF0FB85A), Color(0xFF14D972)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      bubbleOther: Color(0xFF141C19),
      textMine: Color(0xFF05130A),
      textOther: Color(0xFFF2F7F4),
      timeMineColor: Color(0x9905130A),
      timeOtherColor: Color(0xFF7D9388),
      inputBg: Color(0xFF101815),
      inputBorder: Color(0xFF1D2B24),
      checkColor: Color(0xFF043018),
      showDoodle: false,
      doodleColor: Color(0x0A10D466),
    ),
    ChatTheme(
      id: 'cristal',
      name: 'Cristal Claro',
      description: 'Superficie luminosa estilo iOS con burbujas limpias',
      style: ChatStyle.kirux,
      primary: Color(0xFF0EA953),
      secondary: Color(0xFF10D466),
      background: Color(0xFFF6F8F7),
      appBarBg: Color(0xFFFFFFFF),
      bubbleMine: Color(0xFF10C862),
      bubbleMineGradient: LinearGradient(
        colors: [Color(0xFF0EB95A), Color(0xFF19D66D)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      bubbleOther: Color(0xFFFFFFFF),
      textMine: Colors.white,
      textOther: Color(0xFF111815),
      timeMineColor: Color(0xB3FFFFFF),
      timeOtherColor: Color(0xFF6B7B73),
      inputBg: Color(0xFFFFFFFF),
      inputBorder: Color(0xFFE1E8E4),
      checkColor: Color(0xFFFFFFFF),
      showDoodle: false,
      doodleColor: Color(0x0A000000),
    ),
    ChatTheme(
      id: 'grafito',
      name: 'Grafito Puro',
      description: 'Monocromático minimalista en carbón y plata',
      style: ChatStyle.kirux,
      primary: Color(0xFFE2E8F0),
      secondary: Color(0xFF94A3B8),
      background: Color(0xFF07080A),
      appBarBg: Color(0xFF101216),
      bubbleMine: Color(0xFF252A34),
      bubbleMineGradient: LinearGradient(
        colors: [Color(0xFF232833), Color(0xFF2E3543)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      bubbleOther: Color(0xFF15181E),
      textMine: Color(0xFFF8FAFC),
      textOther: Color(0xFFE2E8F0),
      timeMineColor: Color(0xFF94A3B8),
      timeOtherColor: Color(0xFF64748B),
      inputBg: Color(0xFF13161C),
      inputBorder: Color(0xFF222731),
      checkColor: Color(0xFF38BDF8),
      showDoodle: false,
    ),
    ChatTheme(
      id: 'whatsapp_verde',
      name: 'Verde Mensajero',
      description: 'Burbujas verde bosque con textura sutil y doble tick azul',
      style: ChatStyle.whatsapp,
      primary: Color(0xFF00A884),
      secondary: Color(0xFF25D366),
      background: Color(0xFF0B141A),
      appBarBg: Color(0xFF141E24),
      bubbleMine: Color(0xFF005C4B),
      bubbleOther: Color(0xFF1B2730),
      textMine: Color(0xFFE9EDEF),
      textOther: Color(0xFFE9EDEF),
      timeMineColor: Color(0xFF9FB1BC),
      timeOtherColor: Color(0xFF8696A0),
      inputBg: Color(0xFF18242C),
      inputBorder: Color(0xFF263640),
      checkColor: Color(0xFF53BDEB),
      showDoodle: true,
      doodleColor: Color(0x0BFFFFFF),
    ),
    ChatTheme(
      id: 'atardecer',
      name: 'Atardecer',
      description: 'Gradiente cálido violeta, magenta y coral sobre negro puro',
      style: ChatStyle.instagram,
      primary: Color(0xFFE1306C),
      secondary: Color(0xFFF77737),
      background: Color(0xFF050507),
      appBarBg: Color(0xFF101014),
      appBarGradient: LinearGradient(
        colors: [Color(0xFF1B1328), Color(0xFF181016)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      bubbleMine: Color(0xFFE1306C),
      bubbleMineGradient: LinearGradient(
        colors: [Color(0xFF833AB4), Color(0xFFE1306C), Color(0xFFF77737)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      bubbleOther: Color(0xFF1C1C22),
      textMine: Colors.white,
      textOther: Color(0xFFF5F5F7),
      timeMineColor: Color(0xBFFFFFFF),
      timeOtherColor: Color(0xFF8E8E99),
      inputBg: Color(0xFF16161B),
      inputBorder: Color(0xFF282832),
      checkColor: Color(0xFFFFB4C8),
      showDoodle: false,
    ),
    ChatTheme(
      id: 'aurora',
      name: 'Aurora',
      description: 'Azul cobalto, índigo y destellos cyan',
      style: ChatStyle.instagram,
      primary: Color(0xFF3897F0),
      secondary: Color(0xFF6366F1),
      background: Color(0xFF05070E),
      appBarBg: Color(0xFF0C101E),
      appBarGradient: LinearGradient(
        colors: [Color(0xFF0A1428), Color(0xFF111328)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      bubbleMine: Color(0xFF3897F0),
      bubbleMineGradient: LinearGradient(
        colors: [Color(0xFF0284C7), Color(0xFF4F46E5)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      bubbleOther: Color(0xFF15192B),
      textMine: Colors.white,
      textOther: Color(0xFFF1F5F9),
      timeMineColor: Color(0xBFFFFFFF),
      timeOtherColor: Color(0xFF8896B0),
      inputBg: Color(0xFF121626),
      inputBorder: Color(0xFF232944),
      checkColor: Color(0xFF7DD3FC),
      showDoodle: false,
    ),
    ChatTheme(
      id: 'sakura',
      name: 'Sakura',
      description: 'Rosa suave y rubí sobre fondo ciruela oscuro',
      style: ChatStyle.instagram,
      primary: Color(0xFFFF3D7F),
      secondary: Color(0xFFFF759F),
      background: Color(0xFF0C070A),
      appBarBg: Color(0xFF1A0F16),
      bubbleMine: Color(0xFFFF3D7F),
      bubbleMineGradient: LinearGradient(
        colors: [Color(0xFFE11D62), Color(0xFFFF6B9D)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      bubbleOther: Color(0xFF22141D),
      textMine: Colors.white,
      textOther: Color(0xFFFFF1F6),
      timeMineColor: Color(0xBFFFFFFF),
      timeOtherColor: Color(0xFFB08498),
      inputBg: Color(0xFF1C1018),
      inputBorder: Color(0xFF351D2B),
      checkColor: Color(0xFFFFB3CC),
      showDoodle: false,
    ),
    ChatTheme(
      id: 'oceano',
      name: 'Océano',
      description: 'Azules profundos con matices turquesa',
      style: ChatStyle.instagram,
      primary: Color(0xFF0EA5E9),
      secondary: Color(0xFF06B6D4),
      background: Color(0xFF040D16),
      appBarBg: Color(0xFF091928),
      bubbleMine: Color(0xFF0284C7),
      bubbleMineGradient: LinearGradient(
        colors: [Color(0xFF0369A1), Color(0xFF06B6D4)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      bubbleOther: Color(0xFF0F2234),
      textMine: Colors.white,
      textOther: Color(0xFFF0F9FF),
      timeMineColor: Color(0xBFFFFFFF),
      timeOtherColor: Color(0xFF7DA3BE),
      inputBg: Color(0xFF0C1D2E),
      inputBorder: Color(0xFF17344E),
      checkColor: Color(0xFF7DD3FC),
      showDoodle: true,
      doodleColor: Color(0x0A38BDF8),
    ),
    ChatTheme(
      id: 'obsidiana_oro',
      name: 'Obsidiana & Oro',
      description: 'Negro mate elegante con acento dorado cálido',
      style: ChatStyle.instagram,
      primary: Color(0xFFEAB308),
      secondary: Color(0xFFF59E0B),
      background: Color(0xFF080808),
      appBarBg: Color(0xFF131312),
      bubbleMine: Color(0xFFEAB308),
      bubbleMineGradient: LinearGradient(
        colors: [Color(0xFFCA8A04), Color(0xFFFACC15)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      bubbleOther: Color(0xFF1A1A18),
      textMine: Color(0xFF141105),
      textOther: Color(0xFFFAF9F5),
      timeMineColor: Color(0x99141105),
      timeOtherColor: Color(0xFF9A9585),
      inputBg: Color(0xFF151513),
      inputBorder: Color(0xFF2B281E),
      checkColor: Color(0xFF422006),
      showDoodle: false,
    ),
    ChatTheme(
      id: 'caramelo',
      name: 'Caramelo Neón',
      description: 'Violeta eléctrico y fucsia luminoso',
      style: ChatStyle.instagram,
      primary: Color(0xFFA855F7),
      secondary: Color(0xFFEC4899),
      background: Color(0xFF080510),
      appBarBg: Color(0xFF140D24),
      bubbleMine: Color(0xFFA855F7),
      bubbleMineGradient: LinearGradient(
        colors: [Color(0xFF7C3AED), Color(0xFFD946EF)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      bubbleOther: Color(0xFF1B132E),
      textMine: Colors.white,
      textOther: Color(0xFFFAF5FF),
      timeMineColor: Color(0xBFFFFFFF),
      timeOtherColor: Color(0xFFA58EC0),
      inputBg: Color(0xFF160F26),
      inputBorder: Color(0xFF2E204D),
      checkColor: Color(0xFFF0ABFC),
      showDoodle: false,
    ),
  ];

  static ChatTheme getThemeById(String? id) {
    if (id == null || id.isEmpty) return allThemes.first;
    return allThemes.firstWhere(
      (t) => t.id == id || (t.id == 'esmeralda' && id == 'kirux_neon'),
      orElse: () => allThemes.first,
    );
  }

  static ChatTheme get defaultTheme => allThemes[0];
}

class ChatDoodlePainter extends CustomPainter {
  final Color color;
  const ChatDoodlePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;

    const step = 68.0;

    for (double y = 18; y < size.height; y += step) {
      for (double x = 18; x < size.width; x += step) {
        final variant = ((x / step).floor() + (y / step).floor()) % 6;

        switch (variant) {
          case 0:
            _drawStar(canvas, Offset(x, y), 5, paint);
            break;
          case 1:
            _drawSpeechBubble(canvas, Offset(x, y), paint);
            break;
          case 2:
            _drawMusicNote(canvas, Offset(x, y), paint);
            break;
          case 3:
            _drawHeart(canvas, Offset(x, y), paint);
            break;
          case 4:
            _drawSpark(canvas, Offset(x, y), paint);
            break;
          case 5:
          default:
            canvas.drawCircle(Offset(x, y), 3.5, paint);
            break;
        }
      }
    }
  }

  void _drawStar(Canvas canvas, Offset center, double r, Paint paint) {
    canvas.drawLine(
        Offset(center.dx - r, center.dy), Offset(center.dx + r, center.dy), paint);
    canvas.drawLine(
        Offset(center.dx, center.dy - r), Offset(center.dx, center.dy + r), paint);
  }

  void _drawSpeechBubble(Canvas canvas, Offset center, Paint paint) {
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: 13, height: 9),
      const Radius.circular(3),
    );
    canvas.drawRRect(rect, paint);
  }

  void _drawMusicNote(Canvas canvas, Offset center, Paint paint) {
    canvas.drawCircle(Offset(center.dx - 3, center.dy + 3), 2.2, paint);
    canvas.drawLine(Offset(center.dx - 1, center.dy + 3),
        Offset(center.dx - 1, center.dy - 4), paint);
  }

  void _drawHeart(Canvas canvas, Offset center, Paint paint) {
    canvas.drawCircle(Offset(center.dx - 2.6, center.dy - 1.5), 2.0, paint);
    canvas.drawCircle(Offset(center.dx + 2.6, center.dy - 1.5), 2.0, paint);
  }

  void _drawSpark(Canvas canvas, Offset center, Paint paint) {
    canvas.drawCircle(
      Offset(center.dx, center.dy),
      1.4,
      Paint()
        ..color = paint.color
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant ChatDoodlePainter oldDelegate) =>
      oldDelegate.color != color;
}
