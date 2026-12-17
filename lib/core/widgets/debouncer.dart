import 'dart:async';

import 'package:flutter/foundation.dart';

/// Simple search/input debouncer preventing excessive rebuilds while typing.
class AppDebouncer {
  AppDebouncer({this.delay = const Duration(milliseconds: 220)});

  final Duration delay;
  Timer? _timer;

  void run(VoidCallback action) {
    _timer?.cancel();
    _timer = Timer(delay, action);
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
  }
}
