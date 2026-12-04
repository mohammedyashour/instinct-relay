import 'package:flutter/services.dart';

/// Runs a native call and returns [fallback] when the platform throws, so a
/// failed call never leaves a spinner stuck or an unhandled async error.
Future<T> safeCall<T>(Future<T> Function() call, T fallback) async {
  try {
    return await call();
  } on PlatformException {
    return fallback;
  } on MissingPluginException {
    return fallback;
  }
}
