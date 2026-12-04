import 'dart:async';
import 'dart:math';

import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final Battery _battery = Battery();
  int _level = 100;
  int _currentIndex = 0;

  // XYZ 軸即時數據
  double _x = 0, _y = 0, _z = 0;
  StreamSubscription<AccelerometerEvent>? _accelSub;
  StreamSubscription<BatteryState>? _sub;

  @override
  void initState() {
    super.initState();
    _updateLevel();
    _sub = _battery.onBatteryStateChanged.listen((state) {
      _updateLevel();
    });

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
    _sub?.cancel();
    _accelSub?.cancel();
    super.dispose();
  }

  Future<void> _updateLevel() async {
    final level = await _battery.batteryLevel;
    if (!mounted) return;
    setState(() {
      _level = level;
    });
  }

  double get _totalAcceleration => sqrt(_x * _x + _y * _y + _z * _z);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // 頂部標題列
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(
                color: Color(0xFF0C0C0E),
                border: Border(bottom: BorderSide(color: Colors.white10)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.shield_outlined,
                      color: Colors.deepOrange,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    '登山跌落偵測',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF262628),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.account_tree_outlined,
                          color: Color(0xFF0A84FF),
                          size: 18,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'time',
                          style: TextStyle(color: Color(0xFF0A84FF)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  const CircleAvatar(
                    backgroundColor: Color(0xFF262628),
                    child: Icon(Icons.person_outline),
                  ),
                ],
              ),
            ),

            // 內容區
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFF16261C),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: Colors.white10),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: const BoxDecoration(
                            color: Color(0xFF23422E),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.sensors,
                            color: Color(0xFF32D74B),
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '即時偵測中',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text('$_level%'),
                              const SizedBox(height: 4),
                              Text(
                                'X: ${_x.toStringAsFixed(2)}  Y: ${_y.toStringAsFixed(2)}  Z: ${_z.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '合加速度: ${_totalAcceleration.toStringAsFixed(2)} m/s²',
                                style: const TextStyle(
                                  color: Color(0xFF32D74B),
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: '首頁'),
          BottomNavigationBarItem(icon: Icon(Icons.map_outlined), label: '地圖'),
          BottomNavigationBarItem(
            icon: Icon(Icons.warning_amber_rounded),
            label: '緊急連絡',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.settings), label: '設定'),
        ],
      ),
    );
  }
}
