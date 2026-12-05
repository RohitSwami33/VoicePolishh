import 'package:permission_handler/permission_handler.dart';

/// Runtime RECORD_AUDIO permission (required for overlay isolate recording).
class MicPermission {
  static Future<bool> ensureGranted() async {
    if (await Permission.microphone.isGranted) return true;
    final status = await Permission.microphone.request();
    return status.isGranted;
  }

  static Future<bool> get isGranted => Permission.microphone.isGranted;
}
