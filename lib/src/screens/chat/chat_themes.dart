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
      name: 'Esmeralda Nocturno',
      description: 'Verdes esmeralda brillantes con fondo negro carbón',
      style: ChatStyle.kirux,
      primary: Color(0xFF00C853),
      secondary: Color(0xFF00E676),
      background: Color(0xFF090D16),
      appBarBg: Color(0xFF0F172A),
      appBarGradient: LinearGradient(
        colors: [Color(0xFF0A1F18), Color(0xFF0F172A)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      bubbleMine: Color(0xFF00C853),
      bubbleMineGradient: LinearGradient(
        colors: [Color(0xFF00A843), Color(0xFF00E676)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      bubbleOther: Color(0xFF1E293B),
      textMine: Colors.black,
      textOther: Colors.white,
      timeMineColor: Colors.black54,
      timeOtherColor: Colors.white54,
      inputBg: Color(0xFF131B2E),
      inputBorder: Color(0xFF1E293B),
      checkColor: Color(0xFF00E676),
      showDoodle: true,
      doodleColor: Color(0x0E00E676),
    ),

    ChatTheme(
      id: 'whatsapp_verde',
      name: 'Verde Mensajero',
      description: 'Burbujas verde esmeralda oscuro con fondo de doodles y doble tick azul',
      style: ChatStyle.whatsapp,
      primary: Color(0xFF00A884),
      secondary: Color(0xFF25D366),
      background: Color(0xFF0B141A),
      appBarBg: Color(0xFF1F2C34),
      bubbleMine: Color(0xFF005C4B),
      bubbleOther: Color(0xFF1F2C34),
      textMine: Color(0xFFE9EDEF),
      textOther: Color(0xFFE9EDEF),
      timeMineColor: Color(0xFF8696A0),
      timeOtherColor: Color(0xFF8696A0),
      inputBg: Color(0xFF1F2C34),
      inputBorder: Color(0xFF2A3942),
      checkColor: Color(0xFF53BDEB),
      showDoodle: true,
      doodleColor: Color(0x10FFFFFF),
    ),

    ChatTheme(
      id: 'atardecer',
      name: 'Atardecer Insta',
      description: 'Gradiente cálido púrpura, magenta y naranja de Instagram DMs',
      style: ChatStyle.instagram,
      primary: Color(0xFFE1306C),
      secondary: Color(0xFFF77737),
      background: Color(0xFF000000),
      appBarBg: Color(0xFF121212),
      appBarGradient: LinearGradient(
        colors: [Color(0xFF405DE6), Color(0xFF833AB4), Color(0xFFE1306C)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      bubbleMine: Color(0xFFE1306C),
      bubbleMineGradient: LinearGradient(
        colors: [Color(0xFF833AB4), Color(0xFFFD1D1D), Color(0xFFFCAF45)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      bubbleOther: Color(0xFF262626),
      textMine: Colors.white,
      textOther: Colors.white,
      timeMineColor: Colors.white70,
      timeOtherColor: Colors.white60,
      inputBg: Color(0xFF262626),
      inputBorder: Color(0xFF363636),
      checkColor: Color(0xFFFF85A2),
      showDoodle: false,
    ),

    ChatTheme(
      id: 'aurora',
      name: 'Aurora Cíber',
      description: 'Burbujas estilizadas en azul cobalto, violeta y cyan',
      style: ChatStyle.instagram,
      primary: Color(0xFF3897F0),
      secondary: Color(0xFF7000FF),
      background: Color(0xFF05050A),
      appBarBg: Color(0xFF0F101E),
      appBarGradient: LinearGradient(
        colors: [Color(0xFF0052D4), Color(0xFF4364F7), Color(0xFF6FB1FC)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      bubbleMine: Color(0xFF3897F0),
      bubbleMineGradient: LinearGradient(
        colors: [Color(0xFF0052D4), Color(0xFF651FFF), Color(0xFF00E5FF)],
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
      ),
      bubbleOther: Color(0xFF1A1C2E),
      textMine: Colors.white,
      textOther: Colors.white,
      timeMineColor: Colors.white70,
      timeOtherColor: Colors.white60,
      inputBg: Color(0xFF1A1C2E),
      inputBorder: Color(0xFF2E3250),
      checkColor: Color(0xFF00E5FF),
      showDoodle: false,
    ),

    ChatTheme(
      id: 'sakura',
      name: 'Cerezo Sakura',
      description: 'Tono pastel rosado y rubí suave',
      style: ChatStyle.instagram,
      primary: Color(0xFFFF2D70),
      secondary: Color(0xFFFF6B9E),
      background: Color(0xFF0E070B),
      appBarBg: Color(0xFF24101A),
      appBarGradient: LinearGradient(
        colors: [Color(0xFFFF2D70), Color(0xFFFF7597)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      bubbleMine: Color(0xFFFF2D70),
      bubbleMineGradient: LinearGradient(
        colors: [Color(0xFFFF2D70), Color(0xFFFF85A2)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      bubbleOther: Color(0xFF2A1622),
      textMine: Colors.white,
      textOther: Colors.white,
      timeMineColor: Colors.white70,
      timeOtherColor: Colors.white60,
      inputBg: Color(0xFF2A1622),
      inputBorder: Color(0xFF452237),
      checkColor: Color(0xFFFF85A2),
      showDoodle: false,
    ),

    ChatTheme(
      id: 'oceano',
      name: 'Abismo Marino',
      description: 'Azules profundos del océano con acentos turquesa',
      style: ChatStyle.instagram,
      primary: Color(0xFF0288D1),
      secondary: Color(0xFF00BCD4),
      background: Color(0xFF03101C),
      appBarBg: Color(0xFF0A2238),
      appBarGradient: LinearGradient(
        colors: [Color(0xFF0A2238), Color(0xFF0288D1)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      bubbleMine: Color(0xFF0288D1),
      bubbleMineGradient: LinearGradient(
        colors: [Color(0xFF01579B), Color(0xFF00B0FF)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      bubbleOther: Color(0xFF0D253A),
      textMine: Colors.white,
      textOther: Colors.white,
      timeMineColor: Colors.white70,
      timeOtherColor: Colors.white60,
      inputBg: Color(0xFF0D253A),
      inputBorder: Color(0xFF163E5F),
      checkColor: Color(0xFF40C4FF),
      showDoodle: true,
      doodleColor: Color(0x0E00B0FF),
    ),

    ChatTheme(
      id: 'obsidiana_oro',
      name: 'Obsidiana & Oro',
      description: 'Negro mate elegante con gradientes de oro puro',
      style: ChatStyle.instagram,
      primary: Color(0xFFFFD700),
      secondary: Color(0xFFFFA000),
      background: Color(0xFF0A0A0A),
      appBarBg: Color(0xFF171717),
      appBarGradient: LinearGradient(
        colors: [Color(0xFF1A1A1A), Color(0xFF2C2510)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      bubbleMine: Color(0xFFFFD700),
      bubbleMineGradient: LinearGradient(
        colors: [Color(0xFFD4AF37), Color(0xFFFFE066)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      bubbleOther: Color(0xFF1F1F1F),
      textMine: Colors.black,
      textOther: Colors.white,
      timeMineColor: Colors.black54,
      timeOtherColor: Colors.white54,
      inputBg: Color(0xFF1A1A1A),
      inputBorder: Color(0xFF333333),
      checkColor: Color(0xFFFFD700),
      showDoodle: false,
    ),

    ChatTheme(
      id: 'caramelo',
      name: 'Caramelo Neón',
      description: 'Gradiente arcoíris pastel hiper vibrante',
      style: ChatStyle.instagram,
      primary: Color(0xFFA855F7),
      secondary: Color(0xFFEC4899),
      background: Color(0xFF0A0512),
      appBarBg: Color(0xFF1A0E2E),
      appBarGradient: LinearGradient(
        colors: [Color(0xFF6366F1), Color(0xFFA855F7), Color(0xFFEC4899)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      bubbleMine: Color(0xFFA855F7),
      bubbleMineGradient: LinearGradient(
        colors: [Color(0xFF7C3AED), Color(0xFFD946EF), Color(0xFF06B6D4)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      bubbleOther: Color(0xFF1E1430),
      textMine: Colors.white,
      textOther: Colors.white,
      timeMineColor: Colors.white70,
      timeOtherColor: Colors.white60,
      inputBg: Color(0xFF1E1430),
      inputBorder: Color(0xFF3B2760),
      checkColor: Color(0xFF38BDF8),
      showDoodle: false,
    ),
  ];

  static ChatTheme getThemeById(String? id) {
    if (id == null || id.isEmpty) return allThemes.first;
    return allThemes.firstWhere(
      (t) => t.id == id || t.id == 'kirux_neon' && id == 'esmeralda',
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
      ..strokeWidth = 1.3;

    const step = 60.0;

    for (double y = 14; y < size.height; y += step) {
      for (double x = 14; x < size.width; x += step) {
        final variant = ((x / step).floor() + (y / step).floor()) % 6;

        switch (variant) {
          case 0:
            _drawStar(canvas, Offset(x, y), 6, paint);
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
            canvas.drawCircle(Offset(x, y), 4.5, paint);
            break;
        }
      }
    }
  }

  void _drawStar(Canvas canvas, Offset center, double r, Paint paint) {
    canvas.drawLine(Offset(center.dx - r, center.dy), Offset(center.dx + r, center.dy), paint);
    canvas.drawLine(Offset(center.dx, center.dy - r), Offset(center.dx, center.dy + r), paint);
  }

  void _drawSpeechBubble(Canvas canvas, Offset center, Paint paint) {
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: 14, height: 10),
      const Radius.circular(3),
    );
    canvas.drawRRect(rect, paint);
  }

  void _drawMusicNote(Canvas canvas, Offset center, Paint paint) {
    canvas.drawCircle(Offset(center.dx - 3, center.dy + 3), 2.5, paint);
    canvas.drawLine(Offset(center.dx - 1, center.dy + 3), Offset(center.dx - 1, center.dy - 4), paint);
  }

  void _drawHeart(Canvas canvas, Offset center, Paint paint) {
    canvas.drawCircle(Offset(center.dx - 3, center.dy - 2), 2.2, paint);
    canvas.drawCircle(Offset(center.dx + 3, center.dy - 2), 2.2, paint);
  }

  void _drawSpark(Canvas canvas, Offset center, Paint paint) {
    canvas.drawCircle(Offset(center.dx, center.dy), 1.5, Paint()..color = paint.color..style = PaintingStyle.fill);
  }

  @override
  bool shouldRepaint(covariant ChatDoodlePainter oldDelegate) => oldDelegate.color != color;
}