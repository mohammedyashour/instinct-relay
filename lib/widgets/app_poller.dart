import 'dart:async';

import 'package:flutter/widgets.dart';

/// A periodic callback that stops while the app is in the background and
/// refreshes once when it comes back.
class AppPoller with WidgetsBindingObserver {
  AppPoller(this.interval, this.tick, {this.refreshOnResume = true}) {
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  final Duration interval;
  final void Function() tick;
  final bool refreshOnResume;
  Timer? _timer;

  void _start() {
    _timer?.cancel();
    _timer = Timer.periodic(interval, (_) => tick());
  }

  bool get running => _timer?.isActive ?? false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!running) {
        _start();
        if (refreshOnResume) tick();
      }
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _timer = null;
  }
}
