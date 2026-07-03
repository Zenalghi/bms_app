import 'package:flutter/material.dart';
import '../models/bms_state.dart';

class BmsControlScreen extends StatelessWidget {
  const BmsControlScreen({
    super.key,
    required this.state,
    required this.onBmsSwitchToggle,
    required this.onBmsNumberSubmit,
    required this.onRefresh,
  });

  final BmsState state;
  final void Function(String switchName, bool value) onBmsSwitchToggle;
  final void Function(String settingName, String value) onBmsNumberSubmit;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    // 1. RefreshIndicator membungkus seluruh layar.
    // Jika layar ditarik ke bawah oleh pengguna, maka fungsi onRefresh (reconnect MQTT) akan dipanggil.
    return RefreshIndicator(
      color: const Color(0xFF00BCD4), // Warna indikator loading putar
      backgroundColor: const Color(0xFF1A1A1A), // Latar belakang indikator
      onRefresh: onRefresh, // Panggil fungsi saat layar ditarik
      child: SingleChildScrollView(
        // 2. Ubah physics agar selalu bisa di-scroll / ditarik ke bawah
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'BMS Internal Control',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            const Text(
              'Manage Jikong BMS parameters and protections',
              style: TextStyle(color: Colors.white54),
            ),
            const SizedBox(height: 24),

            // --- BMS STATUS PILL (Pil Status) ---
            // Bagian ini menggambar sebuah "pil" atau kotak melengkung yang menandakan status alat
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), // Padding dalam
              decoration: BoxDecoration(
                // Jika statusnya 'online', warnai hijau transparan. Kalau offline, merah transparan.
                color: state.bmsStatus == 'online'
                    ? Colors.green.withValues(alpha: 0.2)
                    : Colors.red.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  // Garis tepi menyesuaikan warna status
                  color: state.bmsStatus == 'online'
                      ? Colors.green
                      : Colors.red,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min, // Lebar kotak sekecil isinya saja
                children: [
                  // Icon sinyal wifi
                  Icon(
                    Icons.wifi,
                    color: state.bmsStatus == 'online'
                        ? Colors.green
                        : Colors.red,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'BMS ${state.bmsStatus.toUpperCase()}',
                    style: TextStyle(
                      color: state.bmsStatus == 'online'
                          ? Colors.green
                          : Colors.red,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // --- SWITCHES CARD (Kartu Kumpulan Saklar) ---
            // Ini adalah kotak besar yang menampung tombol-tombol saklar untuk fitur internal BMS
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1A1A1A), // Warna kotak gelap
                borderRadius: BorderRadius.circular(20), // Sudut bulat
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Protection Switches',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.white70,
                    ),
                  ),
                  const Divider(color: Colors.white10, height: 40), // Garis pembatas tipis
                  
                  // Memanggil widget cetakan buatan sendiri (_BmsSwitchRow)
                  // Saklar 1: Charge (Isi Daya)
                  _BmsSwitchRow(
                    label: 'Charge Switch',
                    isActive: state.isCharging, // Status saat ini menyala/mati
                    color: Colors.green, // Warna saklar kalau menyala
                    // Kalau saklar digeser pengguna, panggil fungsi onBmsSwitchToggle dengan membawa nama 'charge'
                    onChanged: (v) => onBmsSwitchToggle('charge', v), 
                  ),
                  const SizedBox(height: 40),
                  
                  // Saklar 2: Discharge (Kuras Daya)
                  _BmsSwitchRow(
                    label: 'Discharge Switch',
                    isActive: state.isDischarging,
                    color: Colors.orange,
                    onChanged: (v) => onBmsSwitchToggle('discharge', v),
                  ),
                  const SizedBox(height: 40),
                  
                  // Saklar 3: Balance (Penyeimbang Baterai)
                  _BmsSwitchRow(
                    label: 'Balance Switch',
                    isActive: state.isBalancing,
                    color: Colors.blue,
                    onChanged: (v) => onBmsSwitchToggle('balance', v),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // SETTINGS CARD
            // Container(
            //   padding: const EdgeInsets.all(16),
            //   decoration: BoxDecoration(
            //     color: const Color(0xFF1A1A1A),
            //     borderRadius: BorderRadius.circular(20),
            //   ),
            //   child: Column(
            //     crossAxisAlignment: CrossAxisAlignment.start,
            //     children: [
            //       const Text(
            //         'Hardware Settings',
            //         style: TextStyle(
            //           fontWeight: FontWeight.bold,
            //           color: Colors.white70,
            //         ),
            //       ),
            //       const Divider(color: Colors.white10, height: 30),
            //       _BmsNumberRow(
            //         context: context,
            //         label: 'Cell Count',
            //         value: state.cellCountSetting.toString(),
            //         unit: 'S',
            //         topicKey: 'cell_count_setting',
            //         onSubmit: onBmsNumberSubmit,
            //       ),
            //       const Divider(color: Colors.white10, height: 24),
            //       _BmsNumberRow(
            //         context: context,
            //         label: 'Capacity',
            //         value: state.capacitySetting.toStringAsFixed(1),
            //         unit: 'Ah',
            //         topicKey: 'capacity_setting',
            //         onSubmit: onBmsNumberSubmit,
            //       ),
            //       const Divider(color: Colors.white10, height: 24),
            //       _BmsNumberRow(
            //         context: context,
            //         label: 'Bal. Trigger',
            //         value: state.balanceTrigV.toStringAsFixed(3),
            //         unit: 'V',
            //         topicKey: 'balance_trig_v',
            //         onSubmit: onBmsNumberSubmit,
            //       ),
            //     ],
            //   ),
            // ),
          ],
        ),
      ),
    );
  }
}

// Widget kustom (_BmsSwitchRow) untuk membuat satu baris komponen saklar.
// Memisahkan kode desain ke dalam widget sendiri membuat kode di atas tidak berantakan
// dan bisa dipakai berulang kali cukup dengan mengisi parameter label, warna, dll.
class _BmsSwitchRow extends StatelessWidget {
  const _BmsSwitchRow({
    required this.label,
    required this.isActive, // Apakah posisinya ON (true) atau OFF (false)
    required this.color,    // Warna tema khusus untuk saklar ini
    required this.onChanged, // Fungsi yang akan dijalankan ketika saklar diklik
  });
  final String label;
  final bool isActive;
  final Color color;
  final Function(bool) onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween, // Jauhkan posisi teks dan saklar ke ujung-ujung
      children: [
        Row(
          children: [
            // Ikon tombol power
            Icon(
              Icons.power_settings_new,
              // Jika saklar aktif, warnai pakai warna khusus, jika mati kasih warna abu-abu pudar
              color: isActive ? color : Colors.white30,
            ),
            const SizedBox(width: 12),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
        // Switch adalah tombol geser khas HP (ON/OFF).
        // adaptive berarti tampilannya akan menyesuaikan gaya Android atau gaya iOS secara otomatis.
        Switch.adaptive(
          value: isActive, // Posisi saat ini
          activeColor: color, // Warna saat aktif
          onChanged: onChanged, // Fungsi pemicu saat ditekan
        ),
      ],
    );
  }
}

class _BmsNumberRow extends StatelessWidget {
  const _BmsNumberRow({
    required this.context,
    required this.label,
    required this.value,
    required this.unit,
    required this.topicKey,
    required this.onSubmit,
  });
  final BuildContext context;
  final String label;
  final String value;
  final String unit;
  final String topicKey;
  final Function(String, String) onSubmit;

  void _showEditDialog() {
    final TextEditingController ctrl = TextEditingController(text: value);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF252525),
        title: Text('Set $label'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            suffixText: unit,
            border: const OutlineInputBorder(),
          ),
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('CANCEL'),
          ),
          ElevatedButton(
            onPressed: () {
              onSubmit(topicKey, ctrl.text);
              Navigator.pop(ctx);
            },
            child: const Text('SAVE'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        InkWell(
          onTap: _showEditDialog,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Text(
                  '$value $unit',
                  style: const TextStyle(
                    color: Colors.cyan,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.edit, size: 14, color: Colors.cyan),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
