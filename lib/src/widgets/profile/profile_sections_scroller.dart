import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../common/adaptive_icon.dart';

class ProfileSectionsScroller extends StatefulWidget {
  final List<Widget> children;
  const ProfileSectionsScroller({super.key, required this.children});
  @override
  State<ProfileSectionsScroller> createState() =>
      _ProfileSectionsScrollerState();
}

class _ProfileSectionsScrollerState extends State<ProfileSectionsScroller> {
  final _controller = ScrollController();
  bool _canBack = false, _canForward = false;
  @override
  void initState() {
    super.initState();
    _controller.addListener(_updateEdges);
    _scheduleEdges();
  }

  void _scheduleEdges() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateEdges());
  }

  void _updateEdges() {
    if (!mounted || !_controller.hasClients) return;
    final back = _controller.offset > 1;
    final forward =
        _controller.offset < _controller.position.maxScrollExtent - 1;
    if (back != _canBack || forward != _canForward) {
      setState(() {
        _canBack = back;
        _canForward = forward;
      });
    }
  }

  @override
  void didUpdateWidget(covariant ProfileSectionsScroller oldWidget) {
    super.didUpdateWidget(oldWidget);
    _scheduleEdges();
  }

  @override
  void dispose() {
    _controller.removeListener(_updateEdges);
    _controller.dispose();
    super.dispose();
  }

  void _move(int direction) {
    if (!_controller.hasClients) return;
    final position = _controller.position;
    final target =
        (_controller.offset + direction * position.viewportDimension * .75)
            .clamp(position.minScrollExtent, position.maxScrollExtent)
            .toDouble();
    _controller.animateTo(target,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return SizedBox(
      height: math.max(64, MediaQuery.textScalerOf(context).scale(14) + 40),
      child: Row(children: [
        IconButton(
          tooltip: 'Ver secciones anteriores',
          onPressed: _canBack ? () => _move(-1) : null,
          icon: AdaptiveIcon(Icons.chevron_left_rounded,
              color: _canBack
                  ? colors.text
                  : colors.subtext.withValues(alpha: .35)),
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        ),
        Expanded(
            child: NotificationListener<ScrollMetricsNotification>(
          onNotification: (_) {
            _scheduleEdges();
            return false;
          },
          child: ScrollConfiguration(
            behavior:
                ScrollConfiguration.of(context).copyWith(dragDevices: const {
              PointerDeviceKind.touch,
              PointerDeviceKind.mouse,
              PointerDeviceKind.trackpad,
              PointerDeviceKind.stylus,
              PointerDeviceKind.invertedStylus,
            }),
            child: SingleChildScrollView(
              key: const PageStorageKey('profile-section-scroll'),
              controller: _controller,
              primary: false,
              scrollDirection: Axis.horizontal,
              physics: const ClampingScrollPhysics(),
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                  mainAxisSize: MainAxisSize.min, children: widget.children),
            ),
          ),
        )),
        IconButton(
          tooltip: 'Ver más secciones',
          onPressed: _canForward ? () => _move(1) : null,
          icon: AdaptiveIcon(Icons.chevron_right_rounded,
              color: _canForward
                  ? colors.text
                  : colors.subtext.withValues(alpha: .35)),
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        ),
      ]),
    );
  }
}
