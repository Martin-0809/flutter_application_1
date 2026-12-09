import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_application_1/nearby_resource_service.dart';

// 應用程式進入點：先註冊 Android 地圖實作，再建立 Widget 樹。
void main() {
  if (!kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      !MapLibrePlatform.isRegistered) {
    MapLibreNativePlugin.registerWith();
  }
  runApp(const MyApp());
}

// 應用程式根元件，負責設定整體主題與首頁。
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      // 啟用 Material 3，並以綠色種子產生深色配色方案。
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF4CAF50),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF101511),
      ),
      home: const HomePage(),
    );
  }
}

// 首頁的 StatefulWidget；感測器資料與介面選擇都需要保存為可更新狀態。
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  // Battery 負責讀取電量與監聽充電狀態變化。
  final Battery _battery = Battery();
  int _level = 100;
  int _currentIndex = 0;

  // 加速度計的 XYZ 軸即時數據。
  double _x = 0, _y = 0, _z = 0;
  // 保存訂閱可在 Widget 銷毀時取消，避免資源洩漏。
  StreamSubscription<AccelerometerEvent>? _accelSub;
  StreamSubscription<BatteryState>? _sub;

  @override
  void initState() {
    super.initState();
    // 啟動時讀取一次電量。
    _updateLevel();
    // 電池狀態變更時重新取得電量。
    _sub = _battery.onBatteryStateChanged.listen((state) {
      _updateLevel();
    });

    // 持續接收加速度計事件，並在畫面仍掛載時更新介面。
    _accelSub = accelerometerEventStream().listen((event) {
      if (!mounted) return;
      setState(() {
        _x = event.x;
        _y = event.y;
        _z = event.z;
      });
    });
  }

  @override
  void dispose() {
    // 頁面移除後取消資料流，釋放感測器與電池監聽資源。
    _sub?.cancel();
    _accelSub?.cancel();
    super.dispose();
  }

  // 非同步取得目前電量；若頁面已離開則不再呼叫 setState。
  Future<void> _updateLevel() async {
    final level = await _battery.batteryLevel;
    if (!mounted) return;
    setState(() {
      _level = level;
    });
  }

  // 計算三軸合加速度：sqrt(X² + Y² + Z²)。
  double get _totalAcceleration => sqrt(_x * _x + _y * _y + _z * _z);

  @override
  Widget build(BuildContext context) {
    // 從目前主題取得 Material 3 配色，讓介面保持一致。
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      // 頂部應用列：顯示 App 圖示、名稱與個人資料按鈕。
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                Icons.shield_outlined,
                color: colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(switch (_currentIndex) {
                1 => '地圖',
                2 => '緊急連絡',
                3 => '設定',
                _ => '登山跌落偵測',
              }, style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton(
              tooltip: '個人資料',
              onPressed: () {},
              icon: const CircleAvatar(child: Icon(Icons.person_outline)),
            ),
          ),
        ],
      ),
      // 可捲動的主內容區。
      body: switch (_currentIndex) {
        1 => const MapPage(),
        2 => const EmergencyContactsPage(),
        3 => const SettingsPage(),
        _ => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            // 主要偵測卡片：顯示偵測狀態、合加速度與電量。
            Card(
              color: colorScheme.primaryContainer,
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.sensors,
                          size: 32,
                          color: colorScheme.onPrimaryContainer,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '即時偵測中',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  color: colorScheme.onPrimaryContainer,
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                        ),
                        Icon(
                          Icons.circle,
                          size: 12,
                          color: colorScheme.tertiary,
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(
                      '${_totalAcceleration.toStringAsFixed(2)} m/s²',
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(
                            color: colorScheme.onPrimaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '合加速度',
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: colorScheme.onPrimaryContainer),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Icon(
                          Icons.battery_5_bar,
                          size: 20,
                          color: colorScheme.onPrimaryContainer,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: _level / 100,
                              minHeight: 8,
                              backgroundColor: colorScheme.onPrimaryContainer
                                  .withValues(alpha: 0.15),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          '$_level%',
                          style: TextStyle(
                            color: colorScheme.onPrimaryContainer,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            // 加速度計區塊標題。
            Text(
              '加速度計',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            // 三個分離卡片分別顯示 X、Y、Z 軸數值。
            Row(
              children: [
                Expanded(
                  child: _AxisCard(label: 'X', value: _x, color: Colors.red),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _AxisCard(label: 'Y', value: _y, color: Colors.green),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _AxisCard(label: 'Z', value: _z, color: Colors.blue),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // 緊急求助按鈕；目前先保留介面，日後可接入撥號或通知功能。
            FilledButton.icon(
              onPressed: () {},
              icon: const Icon(Icons.emergency_outlined),
              label: const Text('緊急求助'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
            ),
          ],
        ),
      },
      // M3E 懸浮藥丸導覽列：保留選取互動，並加上圓角、陰影與安全區間距。
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Container(
            height: 72,
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(36),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(36),
              child: NavigationBar(
                height: 72,
                elevation: 0,
                backgroundColor: Colors.transparent,
                surfaceTintColor: Colors.transparent,
                indicatorColor: colorScheme.primaryContainer,
                indicatorShape: const StadiumBorder(),
                labelBehavior:
                    NavigationDestinationLabelBehavior.onlyShowSelected,
                selectedIndex: _currentIndex,
                onDestinationSelected: (index) {
                  setState(() {
                    _currentIndex = index;
                  });
                },
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home),
                    label: '首頁',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.map_outlined),
                    selectedIcon: Icon(Icons.map),
                    label: '地圖',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.warning_amber_outlined),
                    selectedIcon: Icon(Icons.warning_amber),
                    label: '緊急連絡',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.settings_outlined),
                    selectedIcon: Icon(Icons.settings),
                    label: '設定',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// 地圖頁面：以 MapLibre 顯示底圖、目前位置與附近救援地點。
class MapPage extends StatefulWidget {
  const MapPage({super.key});

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  static const _fallbackLocation = LatLng(23.4704, 120.9576);
  static const _mapStyle = 'https://tiles.openfreemap.org/styles/liberty';

  MapLibreMapController? _mapController;
  Position? _position;
  StreamSubscription<Position>? _positionSubscription;
  final NearbyResourceService _nearbyResourceService = NearbyResourceService();
  List<NearbyResource> _nearbyResources = const [];
  int _nearbyRequestId = 0;
  bool _isLocating = true;
  bool _isLoadingNearbyResources = false;
  String? _locationMessage;
  String? _nearbyResourcesError;

  @override
  void initState() {
    super.initState();
    unawaited(_locate());
  }

  @override
  void dispose() {
    _positionSubscription?.cancel();
    _nearbyResourceService.close();
    super.dispose();
  }

  Future<void> _locate() async {
    setState(() {
      _isLocating = true;
      _locationMessage = null;
    });

    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _setLocationMessage('請開啟裝置定位服務');
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        _setLocationMessage('定位權限未授予');
        return;
      }
      if (permission == LocationPermission.deniedForever) {
        _setLocationMessage('定位權限已永久拒絕，請至系統設定開啟');
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (!mounted) return;

      setState(() {
        _position = position;
        _locationMessage = null;
      });
      unawaited(_loadNearbyResources(position));
      await _updateMapPosition(position, recenter: true);
      _listenForLocationUpdates();
    } on TimeoutException {
      _setLocationMessage('定位逾時，請稍後重新定位');
    } on LocationServiceDisabledException {
      _setLocationMessage('請開啟裝置定位服務');
    } on PermissionDefinitionsNotFoundException catch (error) {
      _setLocationMessage('定位權限設定錯誤：${error.message ?? '請檢查應用程式設定'}');
    } on PlatformException catch (error) {
      _setLocationMessage('無法取得目前位置：${error.message ?? error.code}');
    } finally {
      if (mounted) {
        setState(() {
          _isLocating = false;
        });
      }
    }
  }

  void _setLocationMessage(String message) {
    if (!mounted) return;
    setState(() {
      _locationMessage = message;
    });
  }

  Future<void> _loadNearbyResources(Position position) async {
    final requestId = ++_nearbyRequestId;
    setState(() {
      _isLoadingNearbyResources = true;
      _nearbyResourcesError = null;
    });

    try {
      final resources = await _nearbyResourceService.fetch(
        latitude: position.latitude,
        longitude: position.longitude,
      );
      if (!mounted || requestId != _nearbyRequestId) return;
      setState(() {
        _nearbyResources = resources;
      });
    } on NearbyResourceException catch (error) {
      if (!mounted || requestId != _nearbyRequestId) return;
      setState(() {
        _nearbyResourcesError = error.message;
      });
    } finally {
      if (mounted && requestId == _nearbyRequestId) {
        setState(() {
          _isLoadingNearbyResources = false;
        });
      }
    }
  }

  void _listenForLocationUpdates() {
    _positionSubscription ??=
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 5,
          ),
        ).listen(
          (position) {
            if (!mounted) return;
            final resources =
                _nearbyResources
                    .map(
                      (resource) => resource.copyWith(
                        distanceMeters: Geolocator.distanceBetween(
                          position.latitude,
                          position.longitude,
                          resource.latitude,
                          resource.longitude,
                        ),
                      ),
                    )
                    .toList()
                  ..sort(
                    (a, b) => a.distanceMeters.compareTo(b.distanceMeters),
                  );
            setState(() {
              _position = position;
              _nearbyResources = resources;
              _locationMessage = null;
            });
            unawaited(_updateMapPosition(position));
          },
          onError: (Object error) {
            _setLocationMessage('定位更新失敗：$error');
          },
        );
  }

  void _onMapCreated(MapLibreMapController controller) {
    _mapController = controller;
    final position = _position;
    if (position != null) {
      unawaited(_updateMapPosition(position));
    }
  }

  Future<void> _updateMapPosition(
    Position position, {
    bool recenter = false,
  }) async {
    final controller = _mapController;
    if (controller == null) return;

    final target = LatLng(position.latitude, position.longitude);
    try {
      await controller.updateManualLocation(
        ManualLocationUpdate(
          target: target,
          horizontalAccuracy: position.accuracy,
          altitude: position.altitude,
          bearing: position.heading >= 0 ? position.heading : null,
          speed: position.speed,
          timestamp: position.timestamp,
        ),
      );
      if (recenter) {
        await controller.animateCamera(CameraUpdate.newLatLngZoom(target, 15));
      }
    } on PlatformException catch (error) {
      _setLocationMessage('無法在地圖顯示目前位置：${error.message ?? error.code}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: MapLibreMap(
                  initialCameraPosition: const CameraPosition(
                    target: _fallbackLocation,
                    zoom: 8,
                  ),
                  styleString: _mapStyle,
                  locationSource: const ManualLocationSource(),
                  myLocationEnabled: true,
                  attributionButtonPosition: AttributionButtonPosition.topRight,
                  scaleControlEnabled: true,
                  scaleControlPosition: ScaleControlPosition.topLeft,
                  onMapCreated: _onMapCreated,
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: Card(
                  margin: EdgeInsets.zero,
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: colorScheme.secondaryContainer,
                      foregroundColor: colorScheme.onSecondaryContainer,
                      child: const Icon(Icons.location_on_outlined),
                    ),
                    title: const Text('目前位置'),
                    subtitle: Text(
                      [
                        if (_position != null)
                          '${_position!.latitude.toStringAsFixed(5)}, '
                              '${_position!.longitude.toStringAsFixed(5)}',
                        ?_locationMessage,
                        if (_position == null && _locationMessage == null)
                          '正在取得目前位置…',
                      ].join('\n'),
                    ),
                    trailing: IconButton(
                      tooltip: '重新定位',
                      onPressed: _isLocating ? null : _locate,
                      icon: _isLocating
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.my_location),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                '附近資源',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(
              tooltip: '重新搜尋附近資源',
              onPressed: _position == null || _isLoadingNearbyResources
                  ? null
                  : () => _loadNearbyResources(_position!),
              icon: _isLoadingNearbyResources
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh),
            ),
          ],
        ),
        Text(
          '15 公里範圍 · 資料來源：© OpenStreetMap contributors',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        if (_isLoadingNearbyResources)
          const Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              title: Text('正在搜尋附近資源…'),
            ),
          )
        else if (_nearbyResourcesError != null)
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.cloud_off_outlined),
              title: const Text('無法載入附近資源'),
              subtitle: Text(_nearbyResourcesError!),
              trailing: IconButton(
                tooltip: '重試',
                onPressed: _position == null
                    ? null
                    : () => _loadNearbyResources(_position!),
                icon: const Icon(Icons.refresh),
              ),
            ),
          )
        else if (_position == null)
          const Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: Icon(Icons.location_searching),
              title: Text('取得目前位置後即可搜尋附近資源'),
            ),
          )
        else if (_nearbyResources.isEmpty)
          const Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('15 公里內沒有找到已登記的資源'),
            ),
          )
        else
          for (final resource in _nearbyResources.take(10))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: Icon(_resourceIcon(resource.kind)),
                  title: Text(resource.name),
                  subtitle: Text(resource.kind.label),
                  trailing: Text(_formatDistance(resource.distanceMeters)),
                ),
              ),
            ),
      ],
    );
  }

  IconData _resourceIcon(NearbyResourceKind kind) => switch (kind) {
    NearbyResourceKind.medical => Icons.local_hospital_outlined,
    NearbyResourceKind.police => Icons.local_police_outlined,
    NearbyResourceKind.fire => Icons.fire_truck_outlined,
    NearbyResourceKind.rescue => Icons.emergency_outlined,
    NearbyResourceKind.shelter => Icons.cabin_outlined,
    NearbyResourceKind.water => Icons.water_drop_outlined,
  };

  String _formatDistance(double meters) => meters < 1000
      ? '${meters.round()} 公尺'
      : '${(meters / 1000).toStringAsFixed(1)} 公里';
}

class _EmergencyContact {
  const _EmergencyContact({required this.name, required this.phone});

  final String name;
  final String phone;

  Map<String, String> toJson() => {'name': name, 'phone': phone};

  static _EmergencyContact fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['name'] is! String ||
        value['phone'] is! String) {
      throw const FormatException('聯絡人資料格式錯誤');
    }

    final name = (value['name'] as String).trim();
    final phone = (value['phone'] as String).trim();
    if (name.isEmpty || phone.isEmpty) {
      throw const FormatException('聯絡人資料不可為空');
    }
    return _EmergencyContact(name: name, phone: phone);
  }
}

class _ContactFormDialog extends StatefulWidget {
  const _ContactFormDialog({this.contact});

  final _EmergencyContact? contact;

  @override
  State<_ContactFormDialog> createState() => _ContactFormDialogState();
}

class _ContactFormDialogState extends State<_ContactFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.contact?.name ?? '');
    _phoneController = TextEditingController(text: widget.contact?.phone ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      _EmergencyContact(
        name: _nameController.text.trim(),
        phone: _phoneController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.contact == null ? '新增聯絡人' : '編輯聯絡人'),
    content: Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            key: const Key('contact-name-field'),
            controller: _nameController,
            autofocus: true,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: '姓名或稱呼',
              hintText: '例如：家人',
            ),
            validator: (value) =>
                value == null || value.trim().isEmpty ? '請輸入姓名或稱呼' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('contact-phone-field'),
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: '電話號碼',
              hintText: '例如：0912-345-678',
            ),
            validator: (value) {
              final phone = value?.trim() ?? '';
              if (phone.isEmpty) return '請輸入電話號碼';
              if (!RegExp(r'^\+?[0-9()\-\s]{3,20}$').hasMatch(phone)) {
                return '請輸入有效的電話號碼';
              }
              return null;
            },
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('取消'),
      ),
      FilledButton(onPressed: _save, child: const Text('儲存')),
    ],
  );
}

// 緊急連絡頁面：管理本機聯絡人資料，並提供撥號功能。
class EmergencyContactsPage extends StatefulWidget {
  const EmergencyContactsPage({super.key});

  @override
  State<EmergencyContactsPage> createState() => _EmergencyContactsPageState();
}

class _EmergencyContactsPageState extends State<EmergencyContactsPage> {
  static const _storageKey = 'emergency_contacts';

  List<_EmergencyContact> _contacts = const [];
  bool _isLoading = true;
  bool _isSaving = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    unawaited(_loadContacts());
  }

  Future<void> _loadContacts() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final preferences = await SharedPreferences.getInstance();
      final storedContacts = preferences.getString(_storageKey);
      final decodedContacts = storedContacts == null
          ? <Object?>[]
          : jsonDecode(storedContacts);
      if (decodedContacts is! List<Object?>) {
        throw const FormatException('聯絡人資料格式錯誤');
      }
      final contacts = decodedContacts.map(_EmergencyContact.fromJson).toList();
      if (!mounted) return;
      setState(() {
        _contacts = contacts;
        _isLoading = false;
      });
    } on FormatException {
      _setLoadError('聯絡人資料格式錯誤，請重試。');
    } on PlatformException {
      _setLoadError('無法讀取聯絡人資料，請檢查裝置儲存空間後重試。');
    } on MissingPluginException {
      _setLoadError('聯絡人儲存功能尚未啟用，請重新啟動 App。');
    }
  }

  void _setLoadError(String message) {
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _loadError = message;
    });
  }

  Future<void> _saveContacts(List<_EmergencyContact> contacts) async {
    setState(() {
      _isSaving = true;
    });

    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setString(
        _storageKey,
        jsonEncode(contacts.map((contact) => contact.toJson()).toList()),
      );
      if (!mounted) return;
      if (!saved) {
        setState(() {
          _isSaving = false;
        });
        _showMessage('無法儲存聯絡人，請檢查裝置儲存空間後重試。');
        return;
      }

      setState(() {
        _contacts = contacts;
        _isSaving = false;
      });
    } on PlatformException {
      _showSaveError('無法儲存聯絡人，請檢查裝置儲存空間後重試。');
    } on MissingPluginException {
      _showSaveError('聯絡人儲存功能尚未啟用，請重新啟動 App。');
    }
  }

  void _showSaveError(String message) {
    if (!mounted) return;
    setState(() {
      _isSaving = false;
    });
    _showMessage(message);
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _editContact({_EmergencyContact? contact, int? index}) async {
    final updatedContact = await showDialog<_EmergencyContact>(
      context: context,
      builder: (context) => _ContactFormDialog(contact: contact),
    );

    if (updatedContact == null || !mounted) return;
    final contacts = List<_EmergencyContact>.of(_contacts);
    if (index == null) {
      contacts.add(updatedContact);
    } else {
      contacts[index] = updatedContact;
    }
    await _saveContacts(contacts);
  }

  Future<void> _deleteContact(int index) async {
    final contact = _contacts[index];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('刪除聯絡人'),
        content: Text('確定要刪除「${contact.name}」嗎？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('刪除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final contacts = List<_EmergencyContact>.of(_contacts)..removeAt(index);
    await _saveContacts(contacts);
  }

  Future<void> _callNumber(String phone) async {
    try {
      final launched = await launchUrl(Uri(scheme: 'tel', path: phone));
      if (!launched) _showMessage('無法啟動撥號功能，請確認裝置支援電話撥號。');
    } on PlatformException {
      _showMessage('無法啟動撥號功能，請確認裝置支援電話撥號。');
    } on MissingPluginException {
      _showMessage('撥號功能尚未啟用，請重新啟動 App。');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Card(
          color: colorScheme.errorContainer,
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.emergency,
                  size: 36,
                  color: colorScheme.onErrorContainer,
                ),
                const SizedBox(height: 12),
                Text(
                  '緊急求助',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: colorScheme.onErrorContainer,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '遇到危險時請立即聯絡救援單位',
                  style: TextStyle(color: colorScheme.onErrorContainer),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _isSaving ? null : () => _callNumber('119'),
                  icon: const Icon(Icons.phone),
                  label: const Text('撥打 119'),
                  style: FilledButton.styleFrom(
                    backgroundColor: colorScheme.error,
                    foregroundColor: colorScheme.onError,
                    minimumSize: const Size.fromHeight(52),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                '緊急聯絡人',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            FilledButton.icon(
              onPressed: _isLoading || _loadError != null || _isSaving
                  ? null
                  : () => _editContact(),
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('新增'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_isSaving) const LinearProgressIndicator(),
        if (_isLoading)
          const Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              title: Text('正在載入聯絡人…'),
            ),
          )
        else if (_loadError != null)
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.error_outline),
              title: Text(_loadError!),
              trailing: IconButton(
                tooltip: '重新載入',
                onPressed: _isSaving ? null : _loadContacts,
                icon: const Icon(Icons.refresh),
              ),
            ),
          )
        else if (_contacts.isEmpty)
          const Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: Icon(Icons.person_add_alt_1),
              title: Text('尚未新增緊急聯絡人'),
              subtitle: Text('新增聯絡人後，可直接從這裡撥打電話。'),
            ),
          )
        else
          for (var index = 0; index < _contacts.length; index++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.person_outline),
                  ),
                  title: Text(_contacts[index].name),
                  subtitle: Text(_contacts[index].phone),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: '撥打${_contacts[index].name}',
                        onPressed: _isSaving
                            ? null
                            : () => _callNumber(_contacts[index].phone),
                        icon: const Icon(Icons.phone_outlined),
                      ),
                      PopupMenuButton<String>(
                        tooltip: '聯絡人操作',
                        enabled: !_isSaving,
                        onSelected: (action) {
                          if (action == 'edit') {
                            _editContact(
                              contact: _contacts[index],
                              index: index,
                            );
                          } else if (action == 'delete') {
                            _deleteContact(index);
                          }
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(value: 'edit', child: Text('編輯')),
                          PopupMenuItem(value: 'delete', child: Text('刪除')),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
      ],
    );
  }
}

// 設定頁面：透過底部導覽列切換時顯示。
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _fallDetection = true;
  bool _backgroundMonitoring = true;
  bool _hapticFeedback = true;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Text(
          '偵測',
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(color: colorScheme.primary),
        ),
        const SizedBox(height: 8),
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.warning_amber_outlined),
                title: const Text('跌落偵測'),
                subtitle: const Text('偵測異常加速度並啟動緊急流程'),
                value: _fallDetection,
                onChanged: (value) {
                  setState(() {
                    _fallDetection = value;
                  });
                },
              ),
              const Divider(height: 1),
              SwitchListTile(
                secondary: const Icon(Icons.notifications_active_outlined),
                title: const Text('震動提醒'),
                subtitle: const Text('偵測到異常時提供觸覺回饋'),
                value: _hapticFeedback,
                onChanged: (value) {
                  setState(() {
                    _hapticFeedback = value;
                  });
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text(
          '監控',
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(color: colorScheme.primary),
        ),
        const SizedBox(height: 8),
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.sensors),
                title: const Text('背景監控'),
                subtitle: const Text('離開首頁時繼續監測加速度'),
                value: _backgroundMonitoring,
                onChanged: (value) {
                  setState(() {
                    _backgroundMonitoring = value;
                  });
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.info_outline),
                title: const Text('關於'),
                subtitle: const Text('登山跌落偵測'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {},
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// 共用的三軸數值卡片元件，透過參數顯示軸名稱、數值與代表顏色。
class _AxisCard extends StatelessWidget {
  const _AxisCard({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        child: Column(
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: color.withValues(alpha: 0.18),
              foregroundColor: color,
              child: Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              value.toStringAsFixed(2),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: colorScheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
