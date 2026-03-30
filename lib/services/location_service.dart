import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:fl_amap/fl_amap.dart';
import 'package:permission_handler/permission_handler.dart';

enum LocationPermissionState {
  notDetermined,
  granted,
  denied,
  deniedForever,
  serviceDisabled,
}

class LocationService extends ChangeNotifier {
  final FlAMapLocation _amap = FlAMapLocation();
  double? _latitude;
  double? _longitude;
  double? _accuracy;
  LocationPermissionState _permissionState =
      LocationPermissionState.notDetermined;
  bool _isTracking = false;
  bool _initialized = false;

  double? get latitude => _latitude;
  double? get longitude => _longitude;
  double? get accuracy => _accuracy;
  LocationPermissionState get permissionState => _permissionState;
  bool get isTracking => _isTracking;
  bool get hasLocation => _latitude != null && _longitude != null;

  /// 位置更新回调
  void Function(double lat, double lng)? onLocationUpdate;

  /// 请求定位权限（完整降级链路）
  Future<LocationPermissionState> requestPermission() async {
    // 检查定位服务是否开启
    if (!await Permission.location.serviceStatus.isEnabled) {
      _permissionState = LocationPermissionState.serviceDisabled;
      notifyListeners();
      return _permissionState;
    }

    final status = await Permission.locationWhenInUse.request();

    if (status.isGranted) {
      _permissionState = LocationPermissionState.granted;
    } else if (status.isPermanentlyDenied) {
      _permissionState = LocationPermissionState.deniedForever;
    } else {
      _permissionState = LocationPermissionState.denied;
    }

    notifyListeners();
    return _permissionState;
  }

  /// 检查当前权限状态
  Future<LocationPermissionState> checkPermission() async {
    if (!await Permission.location.serviceStatus.isEnabled) {
      _permissionState = LocationPermissionState.serviceDisabled;
    } else if (await Permission.locationWhenInUse.isGranted) {
      _permissionState = LocationPermissionState.granted;
    } else if (await Permission.locationWhenInUse.isPermanentlyDenied) {
      _permissionState = LocationPermissionState.deniedForever;
    } else {
      _permissionState = LocationPermissionState.notDetermined;
    }
    notifyListeners();
    return _permissionState;
  }

  /// 打开系统设置页
  Future<void> openSettings() async {
    await openAppSettings();
  }

  /// 开始连续定位
  Future<void> startTracking() async {
    if (_permissionState != LocationPermissionState.granted) {
      return;
    }

    if (!_initialized) {
      // 初始化高德定位（API Key 在 AndroidManifest.xml 和 Info.plist 中配置）
      _initialized = await _amap.initialize(
        optionForAndroid: const AMapLocationOptionForAndroid(
          locationMode: AMapLocationMode.heightAccuracy,
          interval: 1000,
          needAddress: false,
        ),
        optionForIOS: const AMapLocationOptionForIOS(
          desiredAccuracy: CLLocationAccuracy.kCLLocationAccuracyBest,
          withReGeocode: false,
          locationTimeout: 3,
        ),
      );
    }

    // 添加位置回调监听
    _amap.addListener(
      onLocationChanged: _onLocationResult,
    );

    // 启动连续定位
    await _amap.startLocation(
      optionForAndroid: const AMapLocationOptionForAndroid(
        locationMode: AMapLocationMode.heightAccuracy,
        interval: 1000,
        needAddress: false,
      ),
      optionForIOS: const AMapLocationOptionForIOS(
        desiredAccuracy: CLLocationAccuracy.kCLLocationAccuracyBest,
        withReGeocode: false,
      ),
    );

    _isTracking = true;
    notifyListeners();
  }

  /// 停止定位
  Future<void> stopTracking() async {
    await _amap.stopLocation();
    _isTracking = false;
    notifyListeners();
  }

  void _onLocationResult(AMapLocation? location) {
    if (location != null &&
        location.latitude != null &&
        location.longitude != null) {
      _latitude = location.latitude;
      _longitude = location.longitude;

      // 精度：Android 和 iOS 字段不同
      if (location is AMapLocationForAndroid) {
        _accuracy = location.accuracy;
      } else if (location is AMapLocationForIOS) {
        _accuracy = location.horizontalAccuracy;
      }

      notifyListeners();
      onLocationUpdate?.call(_latitude!, _longitude!);
    }
  }

  @override
  void dispose() {
    stopTracking();
    _amap.dispose();
    super.dispose();
  }
}
