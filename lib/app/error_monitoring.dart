import 'package:western_malabar/app/env.dart';

class AppErrorMonitoring {
  static bool get isEnabled => false && (Env.sentryDsn?.isNotEmpty ?? false);

  static Future<void> initialize({
    required Future<void> Function() appRunner,
  }) async {
    await appRunner();
  }

  static Future<void> captureException(
    Object error, {
    StackTrace? stackTrace,
    String? hint,
  }) async {
    // Reserved for future monitoring integration once the Android plugin
    // matrix is stabilized for this app.
    return;
  }
}
