import 'dart:async';
import 'dart:math';

import 'package:battery_plus/battery_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';

// 應用程式進入點：啟動 MyApp 並建立 Widget 樹。
void main() => runApp(const MyApp());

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

// 地圖頁面：以緊湊卡片呈現目前位置與附近救援地點。
class MapPage extends StatelessWidget {
  const MapPage({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Container(
          height: 280,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Stack(
            children: [
              CustomPaint(
                size: Size.infinite,
                painter: _MapPlaceholderPainter(colorScheme),
              ),
              Align(
                alignment: const Alignment(0, -0.15),
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: colorScheme.primary.withValues(alpha: 0.35),
                        blurRadius: 16,
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.navigation,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: Card(
                  margin: EdgeInsets.zero,
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: colorScheme.secondaryContainer,
                      foregroundColor: colorScheme.onSecondaryContainer,
                      child: const Icon(Icons.location_on_outlined),
                    ),
                    title: const Text('目前位置'),
                    subtitle: const Text('玉山登山步道'),
                    trailing: IconButton(
                      tooltip: '重新定位',
                      onPressed: () {},
                      icon: const Icon(Icons.my_location),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          '附近資源',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        const Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: Icon(Icons.local_hospital_outlined),
            title: Text('登山服務站'),
            subtitle: Text('距離約 1.8 公里'),
            trailing: Icon(Icons.chevron_right),
          ),
        ),
        const SizedBox(height: 8),
        const Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: Icon(Icons.call_outlined),
            title: Text('緊急救援中心'),
            subtitle: Text('距離約 3.4 公里'),
            trailing: Icon(Icons.chevron_right),
          ),
        ),
      ],
    );
  }
}

// 繪製地圖頁的簡化示意背景，不需要額外地圖套件。
class _MapPlaceholderPainter extends CustomPainter {
  const _MapPlaceholderPainter(this.colorScheme);

  final ColorScheme colorScheme;

  @override
  void paint(Canvas canvas, Size size) {
    final background = Paint()
      ..color = colorScheme.surfaceContainerLow
      ..style = PaintingStyle.fill;
    canvas.drawRect(Offset.zero & size, background);

    final road = Paint()
      ..color = colorScheme.outlineVariant
      ..strokeWidth = 12
      ..style = PaintingStyle.stroke;
    final secondaryRoad = Paint()
      ..color = colorScheme.outlineVariant.withValues(alpha: 0.65)
      ..strokeWidth = 5
      ..style = PaintingStyle.stroke;

    canvas.drawLine(
      Offset(-20, size.height * 0.25),
      Offset(size.width + 20, size.height * 0.7),
      road,
    );
    canvas.drawLine(
      Offset(size.width * 0.2, -20),
      Offset(size.width * 0.72, size.height + 20),
      secondaryRoad,
    );
    canvas.drawLine(
      Offset(size.width * 0.72, -20),
      Offset(size.width * 0.35, size.height + 20),
      secondaryRoad,
    );
  }

  @override
  bool shouldRepaint(covariant _MapPlaceholderPainter oldDelegate) =>
      oldDelegate.colorScheme != colorScheme;
}

// 緊急連絡頁面：提供緊急電話與常用聯絡人。
class EmergencyContactsPage extends StatelessWidget {
  const EmergencyContactsPage({super.key});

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
                  onPressed: () {},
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
        Text(
          '緊急聯絡人',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person_outline)),
            title: const Text('家人'),
            subtitle: const Text('0912-345-678'),
            trailing: IconButton(
              tooltip: '撥打家人',
              onPressed: () {},
              icon: const Icon(Icons.phone_outlined),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.group_outlined)),
            title: const Text('登山隊長'),
            subtitle: const Text('0987-654-321'),
            trailing: IconButton(
              tooltip: '撥打登山隊長',
              onPressed: () {},
              icon: const Icon(Icons.phone_outlined),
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
