import 'dart:ui';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'dart:isolate';

class SpaCallTaskHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, SendPort? sendPort) async {
    // You can send periodic updates via sendPort if needed.
  }

  @override
  Future<void> onEvent(DateTime timestamp, SendPort? sendPort) async {
    // Called on each interval; we don't need to do anything.
  }

  // Newer versions require this; it's fine to no-op it.
  @override
  Future<void> onRepeatEvent(DateTime timestamp, SendPort? sendPort) async {
    // called when ForegroundTaskOptions.isOnceEvent = false (default)
  }

  @override
  Future<void> onDestroy(DateTime timestamp, SendPort? sendPort) async {}

  @override
  void onButtonPressed(String id) {
    // Handle notification button presses if you add any
    // e.g., if (id == 'end') { ... }
  }

  @override
  void onNotificationPressed() {
    // Bring app to foreground when user taps the notification.
    FlutterForegroundTask.launchApp("/");
  }
}
