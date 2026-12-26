import 'dart:async';
import 'package:flutter/widgets.dart';
import '../network/changes.dart';

/// Keeps a screen current without anyone leaving it and coming back. While it can be seen it reads again every
/// [liveEvery], and straight away after this app changes something.
mixin LiveRefresh<T extends StatefulWidget> on State<T> {
  /// Reads again quietly: no spinner, nothing cleared, and an error leaves what is shown.
  Future<void> liveReload();

  Duration get liveEvery => const Duration(seconds: 12);

  Timer? _liveTimer;
  DateTime _liveRead = DateTime.now();
  int _liveSeen = dataVersion.value;
  bool _liveBusy = false;

  @override
  void initState() {
    super.initState();
    _liveTimer = Timer.periodic(const Duration(seconds: 1), (_) => _liveTick());
  }

  @override
  void dispose() {
    _liveTimer?.cancel();
    super.dispose();
  }

  bool get _liveVisible {
    final life = WidgetsBinding.instance.lifecycleState;
    if (life == AppLifecycleState.hidden || life == AppLifecycleState.paused) {
      return false;
    }
    // A hidden tab has its tickers off, and a screen under another is not the current one.
    return TickerMode.valuesOf(context).enabled && (ModalRoute.of(context)?.isCurrent ?? true);
  }

  Future<void> _liveTick() async {
    if (!mounted || _liveBusy) return;
    final since = DateTime.now().difference(_liveRead);
    final changed = dataVersion.value != _liveSeen;
    if (!(changed && since >= const Duration(seconds: 1)) &&
        since < liveEvery) {
      return;
    }
    if (!_liveVisible) return;
    _liveBusy = true;
    _liveSeen = dataVersion.value;
    try {
      await liveReload();
    } catch (_) {
      // The next round tries again.
    }
    _liveRead = DateTime.now();
    _liveBusy = false;
  }
}
