import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';

/// User preference to tone down or remove animations.
class ReduceMotionController extends Notifier<bool> {
  static const _key = 'reduce_motion';

  @override
  bool build() => ref.watch(sharedPreferencesProvider).getBool(_key) ?? false;

  Future<void> setEnabled(bool value) async {
    state = value;
    await ref.read(sharedPreferencesProvider).setBool(_key, value);
  }

  void toggle() {
    setEnabled(!state);
  }
}

final reduceMotionProvider = NotifierProvider<ReduceMotionController, bool>(
  ReduceMotionController.new,
);
