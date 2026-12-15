import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../theme/app_theme.dart';

class OfflineMinigameDialog extends StatefulWidget {
  const OfflineMinigameDialog({super.key});

  static Future<void> show(BuildContext context) => showDialog<void>(
        context: context,
        barrierDismissible: false,
        useSafeArea: false,
        builder: (_) => const OfflineMinigameDialog(),
      );

  @override
  State<OfflineMinigameDialog> createState() => _OfflineMinigameDialogState();
}

class _OfflineMinigameDialogState extends State<OfflineMinigameDialog>
    with SingleTickerProviderStateMixin {
  static const double _maxTime = 1.0;
  static const double _timePerHit = 0.2;
  static const double _wrongTapPenalty = 0.3;
  static const String _recordKey = 'kirux_offline_minigame_record_v2';
  static const int _visibleRows = 5;

  final Random _random = Random();
  final List<int> _tiles = <int>[];
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  double _timeLeft = _maxTime;
  int _score = 0;
  int _record = 0;
  int _turn = 0;
  bool _playing = true;
  bool _gameOver = false;
  int? _wrongLane;
  bool _showHit = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    _resetGame();
    unawaited(_loadRecord());
  }

  Future<void> _loadRecord() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mounted) setState(() => _record = prefs.getInt(_recordKey) ?? 0);
    } catch (_) {}
  }

  Future<void> _saveRecord(int score) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_recordKey, score);
    } catch (_) {}
  }

  void _resetGame() {
    _ticker.stop();
    _tiles
      ..clear()
      ..addAll(List<int>.generate(_visibleRows + 2, (_) => _random.nextInt(2)));
    _lastTick = Duration.zero;
    _timeLeft = _maxTime;
    _score = 0;
    _turn++;
    _playing = true;
    _gameOver = false;
    _wrongLane = null;
    _showHit = false;
    _ticker.start();
    if (mounted) setState(() {});
  }

  void _tick(Duration elapsed) {
    if (!_playing || _gameOver) return;
    if (_lastTick == Duration.zero) {
      _lastTick = elapsed;
      return;
    }
    final delta = (elapsed - _lastTick).inMicroseconds / 1000000;
    _lastTick = elapsed;
    if (delta <= 0) return;
    final next = max(0.0, _timeLeft - delta);
    setState(() => _timeLeft = next);
    if (next <= 0) _finishGame();
  }

  void _tapLane(int lane) {
    if (!_playing || _gameOver || _tiles.isEmpty) return;
    if (lane == _tiles.first) {
      HapticFeedback.lightImpact();
      setState(() {
        _score++;
        _timeLeft = min(_maxTime, _timeLeft + _timePerHit);
        _tiles.removeAt(0);
        _tiles.add(_random.nextInt(2));
        _turn++;
        _showHit = true;
        _wrongLane = null;
      });
      if (_score > _record) {
        _record = _score;
        unawaited(_saveRecord(_record));
      }
      Future<void>.delayed(const Duration(milliseconds: 100), () {
        if (mounted) setState(() => _showHit = false);
      });
      return;
    }

    HapticFeedback.mediumImpact();
    final next = max(0.0, _timeLeft - _wrongTapPenalty);
    setState(() {
      _timeLeft = next;
      _wrongLane = lane;
    });
    Future<void>.delayed(const Duration(milliseconds: 140), () {
      if (mounted) setState(() => _wrongLane = null);
    });
    if (next <= 0) _finishGame();
  }

  void _finishGame() {
    if (_gameOver) return;
    setState(() {
      _timeLeft = 0;
      _playing = false;
      _gameOver = true;
    });
    _ticker.stop();
    HapticFeedback.heavyImpact();
    if (_score > _record) {
      _record = _score;
      unawaited(_saveRecord(_record));
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final timeProgress = (_timeLeft / _maxTime).clamp(0.0, 1.0);
    final timeColor = _timeLeft <= 0.35 ? colors.error : colors.primary;

    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 12),
              child: Row(
                children: [
                  AdaptiveIcon(Icons.wifi_off_rounded, color: colors.primary, size: 20),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('KIRUX SIN CONEXIÓN',
                            style: TextStyle(
                              color: colors.text,
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.1,
                            )),
                        Text('Récord local: $_record',
                            style: TextStyle(
                              color: colors.subtext,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            )),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Volver a Kirux',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: AdaptiveIcon(Icons.close_rounded, color: colors.subtext),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('PUNTOS  $_score',
                          style: TextStyle(
                              color: colors.text,
                              fontWeight: FontWeight.w900,
                              fontSize: 16)),
                      Text('${_timeLeft.toStringAsFixed(1)} s',
                          style: TextStyle(
                              color: timeColor,
                              fontWeight: FontWeight.w900,
                              fontSize: 18)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: LinearProgressIndicator(
                      value: timeProgress,
                      minHeight: 9,
                      backgroundColor: colors.cardElevated,
                      valueColor: AlwaysStoppedAnimation<Color>(timeColor),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return Stack(
                      children: [
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 100),
                          switchInCurve: Curves.easeOut,
                          switchOutCurve: Curves.easeIn,
                          transitionBuilder: (child, animation) =>
                              SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, 0.12),
                              end: Offset.zero,
                            ).animate(animation),
                            child: FadeTransition(
                                opacity: animation, child: child),
                          ),
                          child: Column(
                            key: ValueKey<int>(_turn),
                            children: [
                              for (var index = 0; index < _visibleRows; index++)
                                Expanded(
                                  child: Row(
                                    children: [
                                      for (var lane = 0; lane < 2; lane++) ...[
                                        if (lane > 0) const SizedBox(width: 9),
                                        Expanded(
                                          child: _buildTile(
                                            colors: colors,
                                            lane: lane,
                                            isActive: _tiles[index] == lane,
                                            isFirst: index == 0,
                                            onTap: index == 0
                                                ? () => _tapLane(lane)
                                                : null,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (_gameOver) _buildGameOver(colors),
                      ],
                    );
                  },
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
              child: Text(
                'Toca solo la casilla superior. Acierto: +0,2 s · Error: −0,3 s',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: colors.subtext,
                    fontWeight: FontWeight.w600,
                    fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTile({
    required AppColors colors,
    required int lane,
    required bool isActive,
    required bool isFirst,
    required VoidCallback? onTap,
  }) {
    final palette = lane == 0 ? colors.primary : colors.secondary;
    final isWrong = _wrongLane == lane && isFirst;
    final activeColor = isWrong ? colors.error : palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 100),
            decoration: BoxDecoration(
              color: isActive
                  ? activeColor.withValues(alpha: _showHit ? 0.55 : 0.28)
                  : colors.cardElevated.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isActive
                    ? activeColor.withValues(alpha: isFirst ? 0.95 : 0.48)
                    : colors.border.withValues(alpha: 0.55),
                width: isActive && isFirst ? 2.5 : 1,
              ),
              boxShadow: isActive && isFirst
                  ? [
                      BoxShadow(
                        color: activeColor.withValues(alpha: 0.22),
                        blurRadius: 15,
                        spreadRadius: 1,
                      )
                    ]
                  : null,
            ),
            child: Center(
              child: isActive
                  ? AdaptiveIcon(Icons.bolt_rounded,
                      color: colors.text.withValues(alpha: isFirst ? 1 : 0.42),
                      size: isFirst ? 28 : 20)
                  : null,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGameOver(AppColors colors) => Positioned.fill(
        child: Container(
          decoration: BoxDecoration(
            color: colors.bg.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AdaptiveIcon(Icons.hourglass_disabled_rounded,
                    color: colors.primary, size: 52),
                const SizedBox(height: 10),
                Text('¡Se acabó el tiempo!',
                    style: TextStyle(
                        color: colors.text,
                        fontWeight: FontWeight.w900,
                        fontSize: 22)),
                const SizedBox(height: 6),
                Text('Puntuación: $_score · Récord: $_record',
                    style: TextStyle(
                        color: colors.subtext, fontWeight: FontWeight.w700)),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _resetGame,
                  icon: const AdaptiveIcon(Icons.replay_rounded),
                  label: const Text('Jugar otra vez'),
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.primary,
                    foregroundColor: colors.onPrimary,
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text('Volver a Kirux',
                      style: TextStyle(color: colors.subtext)),
                ),
              ],
            ),
          ),
        ),
      );
}
