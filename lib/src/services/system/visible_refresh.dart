import 'dart:async';

import 'package:flutter/widgets.dart';

import 'app_refresh_service.dart';

mixin VisibleRefresh<T extends StatefulWidget> on State<T> {
  late final Timer _visibleRefreshTimer;
  late final String _visibleRefreshKey;
  bool _refreshingVisibleContent = false;

  Future<void> refreshVisibleContent();

  @override
  void initState() {
    super.initState();
    _visibleRefreshKey = 'visible:${identityHashCode(this)}';
    AppRefreshService.instance.registerListener(
      _visibleRefreshKey,
      _refreshWhenVisible,
    );
    _visibleRefreshTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => unawaited(_refreshWhenVisible()),
    );
  }

  Future<void> _refreshWhenVisible() async {
    if (!mounted ||
        _refreshingVisibleContent ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
        ModalRoute.of(context)?.isCurrent == false ||
        !TickerMode.of(context)) {
      return;
    }
    _refreshingVisibleContent = true;
    try {
      await refreshVisibleContent();
    } catch (error) {
      debugPrint('Automatic refresh failed: $error');
    } finally {
      _refreshingVisibleContent = false;
    }
  }

  @override
  void dispose() {
    _visibleRefreshTimer.cancel();
    AppRefreshService.instance.unregisterListener(_visibleRefreshKey);
    super.dispose();
  }
}
