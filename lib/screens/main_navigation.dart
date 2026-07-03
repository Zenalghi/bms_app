import 'package:flutter/material.dart';

import '../models/bms_state.dart';
import 'DB_screen.dart';
import 'control_screen.dart';
import 'metrics_screen.dart';
import 'bms_control_screen.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({
    super.key,
    required this.stateStream,
    required this.onRelayToggle,
    required this.onBmsSwitchToggle,
    required this.onBmsNumberSubmit,
    required this.onRefresh,
    required this.onOledPageChange,
  });

  final Stream<BmsState> stateStream;
  final void Function(int index, bool value) onRelayToggle;
  final void Function(String switchName, bool value) onBmsSwitchToggle;
  final void Function(String settingName, String value) onBmsNumberSubmit;
  final Future<void> Function() onRefresh;
  final void Function(String pagePayload) onOledPageChange;

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _selectedIndex = 0;
  late PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _selectedIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  // --- FUNGSI UNTUK MENAMPILKAN POPUP OLED ---
  // Menampilkan sebuah modal (bottom sheet) dari bawah layar yang berisi
  // daftar menu untuk mengontrol tampilan layar OLED fisik di perangkat keras jarak jauh.
  void _showOledPopup(BuildContext context) {
    final pages = [
      'Main Dashboard',
      'Cell Diagnostics',
      'Environment & Power',
      'Network & System',
      'CELL VOLTAGES',
      'WIRE RESISTOR',
      'SYSTEM PERFORMANCE',
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1A1A),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'OLED Display Remote',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),

              // TOMBOL NEXT PAGE
              ElevatedButton.icon(
                icon: const Icon(Icons.skip_next),
                label: const Text(
                  'NEXT PAGE',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                  backgroundColor: const Color(
                    0xFF00BCD4,
                  ).withValues(alpha: 0.2),
                  foregroundColor: const Color(0xFF00BCD4),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                onPressed: () {
                  widget.onOledPageChange('NEXT');
                },
              ),
              const SizedBox(height: 16),
              const Divider(color: Colors.white10),
              const SizedBox(height: 8),

              // LIST 7 HALAMAN SPESIFIK
              ...List.generate(pages.length, (index) {
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: Colors.white.withValues(alpha: 0.05),
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  title: Text(
                    pages[index],
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  trailing: const Icon(
                    Icons.cast,
                    size: 18,
                    color: Colors.white30,
                  ),
                  onTap: () {
                    // Mengirim payload berupa String angka "1", "2", dst
                    widget.onOledPageChange('${index + 1}');
                  },
                );
              }),
            ],
          ),
        );
      },
    );
  }
  // -------------------------------------------

  @override
  Widget build(BuildContext context) {
    // StreamBuilder mendengarkan perubahan data BmsState secara real-time.
    // Jika ada data baru (misal voltase berubah), UI akan otomatis build ulang.
    return StreamBuilder<BmsState>(
      stream: widget.stateStream,
      initialData: BmsState.initial(),
      builder: (context, snapshot) {
        final state = snapshot.data ?? BmsState.initial();

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'BMS MONITOR & Relay Control',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
              ),
            ),
            actions: [
              IconButton(
                icon: const Icon(
                  Icons.cast_connected,
                  color: Color.fromARGB(255, 0, 188, 212),
                ),
                tooltip: 'OLED Remote Control',
                onPressed: () => _showOledPopup(context),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: SafeArea(
            // PageView digunakan untuk mengatur perpindahan halaman dengan geser (swipe) kiri-kanan
            child: PageView(
              controller: _pageController,
              onPageChanged: (index) {
                // Ketika halaman digeser, perbarui state index agar icon di bawah ikut berubah
                setState(() {
                  _selectedIndex = index;
                });
              },
              children: [
                // Halaman 1: Metrics (Dashboard Utama BMS)
                MetricsScreen(state: state, onRefresh: widget.onRefresh),
                // Halaman 2: Pengaturan BMS (Switch & Parameter)
                BmsControlScreen(
                  state: state,
                  onBmsSwitchToggle: widget.onBmsSwitchToggle,
                  onBmsNumberSubmit: widget.onBmsNumberSubmit,
                  onRefresh: widget.onRefresh,
                ),
                DbScreen(),
                ControlScreen(
                  state: state,
                  onRelayToggle: widget.onRelayToggle,
                  onRefresh: widget.onRefresh,
                ),
              ],
            ),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (index) {
              setState(() => _selectedIndex = index);
              // MENGGUNAKAN JUMPTOPAGE AGAR PINDAH SECARA INSTAN TANPA LEWAT HALAMAN TENGAH
              // Ketika icon navigasi bawah di-klik, langsung loncat ke halaman tersebut
              _pageController.jumpToPage(index);
            },
            height: 72,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.bolt_outlined),
                selectedIcon: Icon(Icons.bolt),
                label: 'Metrics',
              ),
              NavigationDestination(
                icon: Icon(Icons.battery_charging_full_outlined),
                selectedIcon: Icon(Icons.battery_charging_full),
                label: 'BMS',
              ),
              NavigationDestination(
                icon: Icon(Icons.analytics_outlined),
                selectedIcon: Icon(Icons.analytics),
                label: 'Cloud Data',
              ),
              NavigationDestination(
                icon: Icon(Icons.settings_remote_outlined),
                selectedIcon: Icon(Icons.settings_remote),
                label: 'Relays',
              ),
            ],
          ),
        );
      },
    );
  }
}
