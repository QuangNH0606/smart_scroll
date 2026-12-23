import 'package:flutter/foundation.dart';

/// A reactive notifier wrapping a value, allowing silent updates without notifying listeners.
class RefreshNotifier<T> extends ChangeNotifier implements ValueListenable<T> {
  RefreshNotifier(this._value);
  T _value;

  @override
  T get value => _value;

  set value(T newValue) {
    if (_value == newValue) {
      return;
    }
    _value = newValue;
    notifyListeners();
  }

  /// Sets the value silently without notifying listeners.
  /// Useful during internal animation synchronization.
  void setValueWithNoNotify(T newValue) {
    if (_value == newValue) {
      return;
    }
    _value = newValue;
  }

  @override
  String toString() => '${describeIdentity(this)}($value)';
}
