import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';

import '../app_info.dart';
import '../config/app_config.dart';
import '../models/app_settings.dart';
import 'firestore_rest.dart';

/// ایپ کھلی ہو تو ہر ~90 سیکنڈ بعد "آخری بار دیکھا گیا" اور (صارف کی اجازت ہو تو) لائیو لوکیشن۔
/// صرف فور گراؤنڈ میں؛ پس منظر میں لوکیشن نہیں لی جاتی۔
class LiveService with WidgetsBindingObserver {
  LiveService._();
  static final LiveService instance = LiveService._();

  Timer? _timer;
  bool _started = false, _fg = true, _busy = false;

  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 90), (_) => beat());
    beat();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _fg = state == AppLifecycleState.resumed;
    if (_fg) beat();
  }

  Future<void> beat() async {
    final s = AppSettings.instance;
    if (!_fg || _busy || s.statsConsent != 1 || !AppConfig.statsReady) return;
    _busy = true;
    try {
      double? lat, lon;
      if (s.liveConsent == 1) {
        try {
          final perm = await Geolocator.checkPermission();
          if (perm == LocationPermission.whileInUse || perm == LocationPermission.always) {
            final pos = await Geolocator.getCurrentPosition(
              locationSettings: const LocationSettings(
                accuracy: LocationAccuracy.medium,
                timeLimit: Duration(seconds: 15),
              ),
            );
            lat = pos.latitude;
            lon = pos.longitude;
          }
        } catch (_) {
          // لوکیشن نہیں ملی - صرف "آخری بار دیکھا گیا" بھیجیں
        }
      }

      final name =
          'projects/${AppConfig.firebaseProjectId}/databases/(default)/documents/installs/${s.installId}';
      final fields = <String, dynamic>{
        'version': {'stringValue': kAppVersion},
      };
      final mask = <String>['version'];
      final transforms = <Map<String, String>>[
        {'fieldPath': 'lastSeen', 'setToServerValue': 'REQUEST_TIME'},
      ];
      if (lat != null && lon != null) {
        fields['liveLat'] = {'doubleValue': double.parse(lat.toStringAsFixed(5))};
        fields['liveLon'] = {'doubleValue': double.parse(lon.toStringAsFixed(5))};
        mask.addAll(['liveLat', 'liveLon']);
        transforms.add({'fieldPath': 'liveAt', 'setToServerValue': 'REQUEST_TIME'});
      } else if (s.liveConsent == 0) {
        // صارف نے شیئرنگ منع کر دی: سرور سے پرانی لائیو لوکیشن ہٹا دیں
        mask.addAll(['liveLat', 'liveLon', 'liveAt']);
      }

      await fsRequest('POST', ':commit', body: {
        'writes': [
          {
            'update': {'name': name, 'fields': fields},
            'updateMask': {'fieldPaths': mask},
            'updateTransforms': transforms,
          },
        ],
      });
    } catch (_) {
      // خاموشی سے نظر انداز
    } finally {
      _busy = false;
    }
  }
}
