import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import '../utils/logger.dart';

/// Manages the Android foreground service that keeps audio alive in background.
/// On iOS, background audio mode in Info.plist handles this instead.
class BackgroundServiceManager {
  BackgroundServiceManager._();

  static final BackgroundServiceManager instance =
      BackgroundServiceManager._();

  /// Initialize foreground task config. Call once at app start.
  void init() {
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'rider_mesh_channel',
        channelName: 'Rider Mesh Active',
        channelDescription: 'Keeps your rider session active in background.',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: false,
        playSound: false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.repeat(5000),
        autoRunOnBoot: false,
        autoRunOnMyPackageReplaced: false,
        allowWakeLock: true,
        allowWifiLock: true,
      ),
    );
    appLogger.i('BackgroundServiceManager initialized');
  }

  /// Start the foreground service with a persistent notification.
  Future<bool> start() async {
    if (await FlutterForegroundTask.isRunningService) {
      appLogger.i('Foreground service already running');
      return true;
    }

    final result = await FlutterForegroundTask.startService(
      serviceId: 1001,
      notificationTitle: 'Rider Mesh Active',
      notificationText: 'Session running — tap to return',
      callback: _backgroundCallback,
    );

    appLogger.i('Foreground service start → $result');
    return result is ServiceRequestSuccess;
  }

  /// Stop the foreground service.
  Future<void> stop() async {
    await FlutterForegroundTask.stopService();
    appLogger.i('Foreground service stopped');
  }

  /// Update the notification text (e.g. show rider count).
  Future<void> updateNotification(String text) async {
    await FlutterForegroundTask.updateService(
      notificationTitle: 'Rider Mesh Active',
      notificationText: text,
    );
  }
}

/// Top-level callback required by flutter_foreground_task.
/// Must be a top-level function (not inside a class).
@pragma('vm:entry-point')
void _backgroundCallback() {
  FlutterForegroundTask.setTaskHandler(_RiderMeshTaskHandler());
}

class _RiderMeshTaskHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    // Background service started — audio pipeline is managed natively
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    // Called every 5 seconds — can send heartbeat or check connection health
  }

  @override
  Future<void> onDestroy(DateTime timestamp) async {
    // Service stopping — cleanup if needed
  }
}
