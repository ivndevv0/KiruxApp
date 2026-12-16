import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/api/krix_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/adaptive_icon.dart';
import '../../widgets/common/liquid_glass.dart';

class KrixChatScreen extends StatefulWidget {
  final String? initialPrompt;
  const KrixChatScreen({super.key, this.initialPrompt});

  @override
  State<KrixChatScreen> createState() => _KrixChatScreenState();
}

class _KrixChatScreenState extends State<KrixChatScreen> {
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();
  final _focusNode = FocusNode();
  final List<_KrixMessage> _msgs = [];
  bool _loading = false;
  bool _hasText = false;
  int? _copiedIndex;

  static const List<_QuickPrompt> _quickPrompts = [
    _QuickPrompt(
      icon: Icons.auto_awesome_rounded,
      label: 'Ideas para publicar',
      prompt: 'Dame 3 ideas creativas y cortas para publicar hoy en Kirux.',
    ),
    _QuickPrompt(
      icon: Icons.summarize_rounded,
      label: 'Resumir un texto',
      prompt: 'Ayúdame a resumir un texto de forma clara y directa.',
    ),
    _QuickPrompt(
      icon: Icons.code_rounded,
      label: 'Ayuda con código',
      prompt: 'Necesito ayuda para resolver un problema de programación.',
    ),
    _QuickPrompt(
      icon: Icons.lightbulb_outline_rounded,
      label: 'Explicar algo fácil',
      prompt: 'Explícame un concepto complejo de forma sencilla.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_onInputChanged);
    final initial = widget.initialPrompt?.trim();
    if (initial != null && initial.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _send(initial);
      });
    }
  }

  void _onInputChanged() {
    final nextHasText = _ctrl.text.trim().isNotEmpty;
    if (nextHasText != _hasText) {
      setState(() => _hasText = nextHasText);
    }
  }

  @override
  void dispose() {
    _ctrl.removeListener(_onInputChanged);
    _ctrl.dispose();
    _scroll.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _send(String text) async {
    final t = text.trim();
    if (t.isEmpty || _loading) return;
    HapticFeedback.lightImpact();

    setState(() {
      _msgs.add(_KrixMessage(
        text: t,
        isUser: true,
        timestamp: DateTime.now(),
      ));
      _loading = true;
    });
    _ctrl.clear();
    _scrollDown();

    try {
      final reply = await KrixService.chat(t);
      if (!mounted) return;
      final cleanReply = reply.trim().isEmpty
          ? 'No recibí una respuesta en este momento. Intenta de nuevo.'
          : reply.trim();
      setState(() {
        _msgs.add(_KrixMessage(
          text: cleanReply,
          isUser: false,
          timestamp: DateTime.now(),
        ));
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      final cleanError = e.toString().replaceFirst('Exception: ', '').trim();
      setState(() {
        _msgs.add(_KrixMessage(
          text: cleanError.isNotEmpty
              ? cleanError
              : 'No se pudo conectar con Krix.',
          isUser: false,
          isError: true,
          retryPrompt: t,
          timestamp: DateTime.now(),
        ));
        _loading = false;
      });
    }
    _scrollDown();
  }

  void _clearConversation() {
    if (_msgs.isEmpty || _loading) return;
    HapticFeedback.selectionClick();
    setState(() {
      _msgs.clear();
      _copiedIndex = null;
    });
  }

  void _copyMessage(int index, String text) {
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.lightImpact();
    setState(() => _copiedIndex = index);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted && _copiedIndex == index) {
        setState(() => _copiedIndex = null);
      }
    });
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent + 120,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    });
  }

  String _formatTime(DateTime time) {
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final topPadding = MediaQuery.paddingOf(context).top;
    const headerHeight = 64.0;

    return Scaffold(
      backgroundColor: colors.bg,
      body: Stack(
        children: [
          Column(
            children: [
              Expanded(
                child: _msgs.isEmpty && !_loading
                    ? _buildEmptyState(colors, topPadding + headerHeight)
                    : ListView.builder(
                        controller: _scroll,
                        physics: const BouncingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        padding: EdgeInsets.fromLTRB(
                          16,
                          topPadding + headerHeight + 16,
                          16,
                          18,
                        ),
                        itemCount: _msgs.length + (_loading ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (_loading && index == _msgs.length) {
                            return const Padding(
                              padding: EdgeInsets.only(top: 6, bottom: 12),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: _KrixThinkingIndicator(),
                              ),
                            );
                          }
                          final msg = _msgs[index];
                          return msg.isUser
                              ? _buildUserBubble(msg, colors)
                              : _buildAssistantMessage(msg, index, colors);
                        },
                      ),
              ),
              _buildComposer(colors),
            ],
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: _buildGlassHeader(colors, topPadding, headerHeight),
          ),
        ],
      ),
    );
  }

  Widget _buildGlassHeader(
    AppColors colors,
    double topPadding,
    double headerHeight,
  ) {
    final surfaceTint = colors.isDark
        ? colors.bg.withValues(alpha: 0.72)
        : colors.bg.withValues(alpha: 0.82);
    final hairline = colors.isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.06);

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          height: topPadding + headerHeight,
          padding: EdgeInsets.fromLTRB(8, topPadding, 12, 0),
          decoration: BoxDecoration(
            color: surfaceTint,
            border: Border(bottom: BorderSide(color: hairline, width: 0.8)),
          ),
          child: Row(
            children: [
              IconButton(
                icon: AdaptiveIcon(
                  Icons.arrow_back_ios_new_rounded,
                  color: colors.text,
                  size: 20,
                ),
                tooltip: 'Volver',
                onPressed: () => Navigator.maybePop(context),
              ),
              const SizedBox(width: 2),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(1.5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [
                          colors.primary,
                          const Color(0xFF14B8A6),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: ClipOval(
                      child: Image.asset(
                        'assets/images/krix.jpeg',
                        width: 34,
                        height: 34,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  Positioned(
                    right: -1,
                    bottom: -1,
                    child: Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: const Color(0xFF10D466),
                        shape: BoxShape.circle,
                        border: Border.all(color: colors.bg, width: 2),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Krix',
                          style: TextStyle(
                            color: colors.text,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: colors.primary.withValues(alpha: 0.32),
                              width: 0.8,
                            ),
                          ),
                          child: Text(
                            'IA',
                            style: TextStyle(
                              color: colors.primary,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 1),
                    Text(
                      _loading ? 'Procesando...' : 'Disponible',
                      style: TextStyle(
                        color: _loading
                            ? colors.primary
                            : colors.subtext.withValues(alpha: 0.85),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              if (_msgs.isNotEmpty)
                IconButton(
                  icon: AdaptiveIcon(
                    Icons.refresh_rounded,
                    color: colors.subtext,
                    size: 20,
                  ),
                  tooltip: 'Nueva conversación',
                  onPressed: _clearConversation,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(AppColors colors, double topOffset) {
    return Center(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(24, topOffset + 24, 24, 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      colors.primary.withValues(alpha: 0.9),
                      const Color(0xFF14B8A6).withValues(alpha: 0.85),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: colors.primary.withValues(alpha: 0.24),
                      blurRadius: 28,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: ClipOval(
                  child: Image.asset(
                    'assets/images/krix.jpeg',
                    width: 68,
                    height: 68,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                '¿En qué te ayudo hoy?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.text,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Escribe una pregunta o elige una sugerencia rápida.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.subtext.withValues(alpha: 0.85),
                  fontSize: 13.5,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 24),
              Wrap(
                spacing: 8,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: _quickPrompts.map((item) {
                  return LiquidGlassPill(
                    onTap: () => _send(item.prompt),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AdaptiveIcon(
                          item.icon,
                          size: 15,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          item.label,
                          style: TextStyle(
                            color: colors.text,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.1,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUserBubble(_KrixMessage msg, AppColors colors) {
    final maxWidth = MediaQuery.sizeOf(context).width * 0.78;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Align(
        alignment: Alignment.centerRight,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 11, 16, 9),
            decoration: BoxDecoration(
              gradient: colors.primaryGradient,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
                bottomLeft: Radius.circular(20),
                bottomRight: Radius.circular(6),
              ),
              boxShadow: [
                BoxShadow(
                  color: colors.primary.withValues(alpha: 0.18),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  msg.text,
                  style: TextStyle(
                    color: colors.onPrimary,
                    fontSize: 15,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _formatTime(msg.timestamp),
                  style: TextStyle(
                    color: colors.onPrimary.withValues(alpha: 0.68),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAssistantMessage(
    _KrixMessage msg,
    int index,
    AppColors colors,
  ) {
    final isCopied = _copiedIndex == index;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20, right: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: ClipOval(
              child: Image.asset(
                'assets/images/krix.jpeg',
                width: 26,
                height: 26,
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Krix',
                      style: TextStyle(
                        color: colors.text.withValues(alpha: 0.9),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.1,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _formatTime(msg.timestamp),
                      style: TextStyle(
                        color: colors.subtext.withValues(alpha: 0.65),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (msg.isError)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colors.error.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: colors.error.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          msg.text,
                          style: TextStyle(
                            color: colors.error,
                            fontSize: 14,
                            height: 1.45,
                          ),
                        ),
                        if (msg.retryPrompt != null) ...[
                          const SizedBox(height: 8),
                          GestureDetector(
                            onTap: () => _send(msg.retryPrompt!),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AdaptiveIcon(
                                  Icons.refresh_rounded,
                                  size: 14,
                                  color: colors.primary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Reintentar',
                                  style: TextStyle(
                                    color: colors.primary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  )
                else ...[
                  SelectableText(
                    msg.text,
                    style: TextStyle(
                      color: colors.text,
                      fontSize: 15,
                      height: 1.55,
                      letterSpacing: -0.1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () => _copyMessage(index, msg.text),
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AdaptiveIcon(
                            isCopied
                                ? Icons.check_rounded
                                : Icons.copy_rounded,
                            size: 14,
                            color: isCopied
                                ? colors.primary
                                : colors.subtext.withValues(alpha: 0.72),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            isCopied ? 'Copiado' : 'Copiar',
                            style: TextStyle(
                              color: isCopied
                                  ? colors.primary
                                  : colors.subtext.withValues(alpha: 0.72),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComposer(AppColors colors) {
    final canSend = _hasText && !_loading;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
        child: LiquidGlassSurface(
          borderRadius: 28,
          useNativeGlass: false,
          tintColor: colors.isDark
              ? const Color(0xCC111916)
              : const Color(0xEBFFFFFF),
          borderColor: colors.isDark
              ? Colors.white.withValues(alpha: 0.11)
              : Colors.black.withValues(alpha: 0.08),
          padding: const EdgeInsets.fromLTRB(16, 5, 6, 5),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: colors.isDark ? 0.34 : 0.08),
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  focusNode: _focusNode,
                  enabled: !_loading,
                  minLines: 1,
                  maxLines: 5,
                  textInputAction: TextInputAction.send,
                  onSubmitted: _send,
                  style: TextStyle(
                    color: colors.text,
                    fontSize: 15,
                    height: 1.35,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Pregúntale a Krix...',
                    hintStyle: TextStyle(
                      color: colors.subtext.withValues(alpha: 0.65),
                      fontSize: 15,
                    ),
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: canSend
                        ? colors.primary
                        : colors.subtext.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                    boxShadow: canSend
                        ? [
                            BoxShadow(
                              color: colors.primary.withValues(alpha: 0.35),
                              blurRadius: 12,
                              offset: const Offset(0, 3),
                            ),
                          ]
                        : null,
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: canSend ? () => _send(_ctrl.text) : null,
                      child: Center(
                        child: AdaptiveIcon(
                          Icons.arrow_upward_rounded,
                          size: 20,
                          color: canSend
                              ? colors.onPrimary
                              : colors.subtext.withValues(alpha: 0.5),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KrixThinkingIndicator extends StatefulWidget {
  const _KrixThinkingIndicator();

  @override
  State<_KrixThinkingIndicator> createState() => _KrixThinkingIndicatorState();
}

class _KrixThinkingIndicatorState extends State<_KrixThinkingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  static const List<String> _phases = [
    'Pensando...',
    'Analizando...',
    'Redactando...',
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final emerald = colors.primary;
    const teal = Color(0xFF14B8A6);
    const mint = Color(0xFF6EE7B7);

    final pillBg = colors.isDark
        ? const Color(0xCC0D1814)
        : const Color(0xEBF2FBF6);
    final borderCol = emerald.withValues(alpha: colors.isDark ? 0.28 : 0.24);

    if (reduceMotion) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: pillBg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: borderCol),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: emerald,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'Pensando...',
              style: TextStyle(
                color: colors.text.withValues(alpha: 0.85),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        final phaseIndex = ((t * _phases.length).floor()) % _phases.length;
        final label = _phases[phaseIndex];
        final shimmerPos = (t * 2.0) % 1.0;

        return ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 9, 16, 9),
              decoration: BoxDecoration(
                color: pillBg,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: borderCol, width: 1),
                boxShadow: [
                  BoxShadow(
                    color: emerald.withValues(
                      alpha: 0.12 + 0.08 * math.sin(t * 2 * math.pi),
                    ),
                    blurRadius: 18,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: CustomPaint(
                      painter: _KrixOrbitalPainter(
                        progress: t,
                        primary: emerald,
                        secondary: teal,
                        highlight: mint,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 22,
                    height: 16,
                    child: CustomPaint(
                      painter: _KrixLiquidWavePainter(
                        progress: t,
                        primary: emerald,
                        secondary: teal,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ShaderMask(
                    blendMode: BlendMode.srcIn,
                    shaderCallback: (bounds) {
                      final dx = (shimmerPos * 2.4) - 0.7;
                      return LinearGradient(
                        begin: Alignment(dx - 0.5, 0),
                        end: Alignment(dx + 0.5, 0),
                        colors: [
                          colors.text.withValues(alpha: 0.55),
                          colors.isDark ? mint : emerald,
                          colors.text.withValues(alpha: 0.55),
                        ],
                      ).createShader(bounds);
                    },
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 280),
                      switchInCurve: Curves.easeOut,
                      switchOutCurve: Curves.easeIn,
                      child: Text(
                        label,
                        key: ValueKey(label),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.1,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _KrixOrbitalPainter extends CustomPainter {
  final double progress;
  final Color primary;
  final Color secondary;
  final Color highlight;

  const _KrixOrbitalPainter({
    required this.progress,
    required this.primary,
    required this.secondary,
    required this.highlight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide / 2) - 2.2;
    final angle = progress * 2 * math.pi;

    // Soft breathing core glow
    final pulse = 0.78 + 0.22 * math.sin(angle);
    final glowPaint = Paint()
      ..color = primary.withValues(alpha: 0.24 * pulse)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawCircle(center, radius * 0.65, glowPaint);

    // Rotating sweep ring
    final ringRect = Rect.fromCircle(center: center, radius: radius);
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: 2 * math.pi,
        transform: GradientRotation(angle),
        colors: [
          primary.withValues(alpha: 0.05),
          secondary.withValues(alpha: 0.45),
          primary,
          highlight,
        ],
        stops: const [0.0, 0.45, 0.82, 1.0],
      ).createShader(ringRect);
    canvas.drawCircle(center, radius, ringPaint);

    // Orbiting luminous particle
    final orbPos = Offset(
      center.dx + radius * math.cos(angle - 0.1),
      center.dy + radius * math.sin(angle - 0.1),
    );
    canvas.drawCircle(
      orbPos,
      2.4,
      Paint()..color = highlight,
    );

    // Inner core dot
    canvas.drawCircle(
      center,
      2.6 * pulse,
      Paint()..color = primary,
    );
  }

  @override
  bool shouldRepaint(covariant _KrixOrbitalPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _KrixLiquidWavePainter extends CustomPainter {
  final double progress;
  final Color primary;
  final Color secondary;

  const _KrixLiquidWavePainter({
    required this.progress,
    required this.primary,
    required this.secondary,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const barCount = 4;
    const barWidth = 3.0;
    final spacing = (size.width - barCount * barWidth) / (barCount - 1);
    final centerY = size.height / 2;

    for (int i = 0; i < barCount; i++) {
      final phase = (progress * 4 * math.pi) - (i * 0.85);
      final normalized = (math.sin(phase) + 1) / 2;
      final barHeight = 4.5 + normalized * (size.height - 5.0);
      final left = i * (barWidth + spacing);
      final rect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(left + barWidth / 2, centerY),
          width: barWidth,
          height: barHeight,
        ),
        const Radius.circular(99),
      );
      final color = Color.lerp(primary, secondary, i / (barCount - 1))!;
      canvas.drawRRect(
        rect,
        Paint()..color = color.withValues(alpha: 0.55 + 0.45 * normalized),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _KrixLiquidWavePainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _QuickPrompt {
  final IconData icon;
  final String label;
  final String prompt;

  const _QuickPrompt({
    required this.icon,
    required this.label,
    required this.prompt,
  });
}

class _KrixMessage {
  final String text;
  final bool isUser;
  final bool isError;
  final String? retryPrompt;
  final DateTime timestamp;

  const _KrixMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
    this.isError = false,
    this.retryPrompt,
  });
}
