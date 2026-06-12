import 'package:permission_handler/permission_handler.dart';
import '../utils/logger.dart';

class PermissionHelper {
  PermissionHelper._();

  /// Request all permissions required for the app to function.
  /// Returns true only if every required permission is granted.
  static Future<bool> requestAll() async {
    final permissions = [
      Permission.microphone,
      Permission.locationWhenInUse,
      Permission.nearbyWifiDevices,
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.bluetoothAdvertise,
    ];

    final statuses = await permissions.request();

    bool allGranted = true;
    statuses.forEach((permission, status) {
      if (!status.isGranted) {
        appLogger.w('Permission denied: $permission → $status');
        allGranted = false;
      }
    });

    return allGranted;
  }

  /// Check if microphone is granted (needed before starting audio).
  static Future<bool> hasMicrophone() async {
    return await Permission.microphone.isGranted;
  }

  /// Check if location is granted (needed for Wi-Fi Direct discovery).
  static Future<bool> hasLocation() async {
    return await Permission.locationWhenInUse.isGranted;
  }

  /// Open app settings so user can grant permissions manually.
  static Future<void> openSettings() async {
    await openAppSettings();
  }
}
