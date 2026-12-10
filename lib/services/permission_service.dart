import 'dart:io';

import 'package:permission_handler/permission_handler.dart';

import '../models/dictation_status.dart';

class PermissionService {
  Future<PermissionOutcome> requestMicrophone() async {
    final PermissionStatus current = await Permission.microphone.status;
    if (current.isGranted || current.isLimited) {
      return PermissionOutcome.granted;
    }

    final PermissionStatus result = await Permission.microphone.request();
    if (result.isGranted || result.isLimited) {
      return PermissionOutcome.granted;
    }
    if (result.isPermanentlyDenied) {
      return PermissionOutcome.permanentlyDenied;
    }
    if (result.isRestricted) {
      return PermissionOutcome.restricted;
    }
    return PermissionOutcome.denied;
  }

  Future<bool> requestBluetoothIfNeeded() async {
    if (!Platform.isAndroid) {
      return true;
    }
    try {
      final PermissionStatus status = await Permission.bluetoothConnect.status;
      if (status.isGranted) {
        return true;
      }
      final PermissionStatus result =
          await Permission.bluetoothConnect.request();
      return result.isGranted;
    } catch (_) {
      return false;
    }
  }

  Future<void> openSettings() async {
    await openAppSettings();
  }
}
