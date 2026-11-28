import 'dart:async';

import 'package:flutter/services.dart';

import '../app_info.dart';
import '../config/app_config.dart';
import '../models/app_settings.dart';

/// ڈویلپر کی خبریں (نوٹیفکیشن) اور پس منظر کی جانچ۔
/// اصل کام native (PushCore.kt) کرتا ہے؛ یہاں صرف ترتیب بھیجی جاتی ہے۔
class PushService {
  static const _ch = MethodChannel('gps_camera/files');
  static Timer? _timer;

  /// ایپ شروع ہونے پر: اجازت مانگیں، پس منظر کا کام لگائیں، کھلی ایپ میں ہر منٹ نئی خبر دیکھیں
  static Future<void> init() async {
    if (!AppConfig.statsReady) return;
    await configure();
    try {
      await _ch.invokeMethod('requestNotifPermission');
    } catch (_) {}
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 60), (_) => _poll());
    _poll();
  }

  /// سیٹنگ بدلنے پر دوبارہ بھیجیں (نوٹیفکیشن آن/آف، اجازت)
  static Future<void> configure() async {
    if (!AppConfig.statsReady) return;
    final s = AppSettings.instance;
    try {
      await _ch.invokeMethod('pushSetup', {
        'push': s.pushOn,
        'stats': s.statsConsent == 1,
        'project': AppConfig.firebaseProjectId,
        'apiKey': AppConfig.firebaseApiKey,
        'androidKey': AppConfig.firebaseAndroidKey,
        'pkg': AppConfig.androidPackage,
        'sha1': AppConfig.androidCertSha1,
        'install': s.installId,
        'version': kAppVersion,
      });
    } catch (_) {}
  }

  static Future<void> _poll() async {
    if (!AppSettings.instance.pushOn) return;
    try {
      await _ch.invokeMethod('pushPollNow');
    } catch (_) {}
  }

  /// سسٹم کی App info کھولیں (وہاں سے صارف خود ایپ ہٹا سکتا ہے)
  static Future<void> openAppInfo() async {
    try {
      await _ch.invokeMethod('openAppInfo');
    } catch (_) {}
  }
}
