import 'package:flutter/material.dart';
import '../models/bms_state.dart';

class MetricsScreen extends StatelessWidget {
  const MetricsScreen({
    super.key,
    required this.state,     // Membawa memori state aplikasi saat ini
    required this.onRefresh, // Membawa fungsi tarik-ke-bawah dari main.dart
  });

  final BmsState state;
  final Future<void> Function() onRefresh;

  // Build adalah tempat kita menggambar UI Layar Metrics (Dashboard Utama)
  @override
  Widget build(BuildContext context) {
    // RefreshIndicator digunakan agar layar bisa ditarik dari atas ke bawah untuk me-refresh data (koneksi ulang MQTT)
    return RefreshIndicator(
      color: const Color(0xFF00BCD4), // Warna indikator loading (Cyan)
      backgroundColor: const Color(0xFF1A1A1A), // Warna latar belakang indikator loading
      onRefresh: onRefresh, // Memanggil fungsi reconnect saat ditarik
      
      // SingleChildScrollView membuat seluruh isi layar bisa di-scroll ke bawah jika halamannya panjang
      child: SingleChildScrollView(
        // AlwaysScrollableScrollPhysics wajib ada agar layar tetap bisa ditarik (refresh) 
        // meskipun isi kontennya sedikit dan belum memenuhi panjang layar.
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(), // Memberikan efek pantulan ala iOS saat di ujung atas/bawah
        ),
        padding: const EdgeInsets.all(16), // Memberikan jarak pinggir (margin dalam) sebesar 16 pixel di semua sisi
        
        // Column menyusun widget/tampilan dari atas ke bawah (vertikal)
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, // Semua tulisan rata kiri
          children: [
            // Memanggil widget kustom (buatan sendiri) bernama _SectionHeader untuk Judul Layar
            _SectionHeader(
              title: 'Electrical Metrics',
              subtitle: 'Real-time power and battery monitoring',
              status: state.bmsStatus,
            ),
            const SizedBox(height: 16),
            _TotalVoltageCard(state: state),
            const SizedBox(height: 16),
            _SmallGridCard(
              title: 'Cell Voltages',
              values: state.cellVoltages,
              unit: 'V',
              decimal: 3,
              color: const Color(0xFF00BCD4),
            ),
            const SizedBox(height: 16),
            // _SmallGridCard(
            //   title: 'Wire Resistance',
            //   values: state.wireRes,
            //   unit: 'mΩ',
            //   decimal: 3,
            //   color: Colors.orangeAccent,
            // ),
          ],
        ),
      ),
    );
  }
}

// Widget kustom ini bertugas menampilkan Judul Halaman dan Kotak Status Online/Offline
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.subtitle,
    required this.status,
  });

  final String title;
  final String subtitle;
  final String status;

  @override
  Widget build(BuildContext context) {
    // Mengecek apakah statusnya 'online'. Jika ya, warnanya hijau, jika tidak, merah.
    final bool isOnline = status.toLowerCase() == 'online';
    final Color statusColor = isOnline
        ? const Color(0xFF4CAF50) // Hijau
        : const Color(0xFFD32F2F); // Merah

    // Row menyusun elemen secara horizontal (kiri ke kanan)
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween, // Jarak antar elemen dijauhkan (judul di ujung kiri, status di ujung kanan)
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Expanded agar kolom Judul mengambil semua sisa ruang yang ada di layar
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800, // Cetak sangat tebal
                ),
              ),
              const SizedBox(height: 4), // Spasi kosong vertikal 4 pixel
              Text(
                subtitle,
                style: const TextStyle(color: Colors.white54, fontSize: 12),
              ),
            ],
          ),
        ),
        // Kotak kecil (Badge) untuk indikator Online/Offline
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: statusColor.withValues(alpha: 0.1), // Background transparan sedikit
            borderRadius: BorderRadius.circular(12), // Sudut melengkung
            border: Border.all(color: statusColor.withValues(alpha: 0.3)), // Garis tepi tipis
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min, // Lebar kotak menyesuaikan isi di dalamnya
            children: [
              // Lingkaran kecil yang bisa menyala (berbayang) jika online
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: statusColor,
                  shape: BoxShape.circle,
                  boxShadow: [
                    if (isOnline) // Bayangan neon hanya muncul kalau status online
                      BoxShadow(
                        color: statusColor.withValues(alpha: 0.4),
                        blurRadius: 4,
                        spreadRadius: 1,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8), // Jarak antara lingkaran dan tulisan
              // Tulisan ONLINE / OFFLINE
              Text(
                status.toUpperCase(),
                style: TextStyle(
                  color: statusColor,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// Widget Kustom untuk Kartu (Card) Informasi Utama (Voltase, Arus, Daya, dll)
class _TotalVoltageCard extends StatelessWidget {
  const _TotalVoltageCard({required this.state});

  final BmsState state;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity, // Memenuhi lebar layar secara penuh
      padding: const EdgeInsets.all(20), // Memberi ruang jeda teks ke tepi kotak sebesar 20 pixel
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A), // Warna abu-abu gelap
        borderRadius: BorderRadius.circular(24), // Tepi membulat yang manis
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)), // Garis tepi tipis agar kotak lebih menonjol
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // --- Bagian SOC (Persentase Baterai) berupa Lingkaran ---
              Row(
                children: [
                  SizedBox(
                    width: 70, // Ukuran lebar kotak lingkaran (Gauge)
                    height: 70, // Ukuran tinggi kotak lingkaran
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        // Lingkaran progres
                        CircularProgressIndicator(
                          // Jika socEKF bernilai 50, maka nilainya 50/100 = 0.5 (setengah lingkaran)
                          value: state.socEKF / 100, 
                          strokeWidth: 8, // Ketebalan garis lingkaran
                          backgroundColor: Colors.white.withValues(alpha: 0.05), // Warna latar belakang sisa lingkaran
                          color: const Color(0xFF00BCD4), // Warna garis utama (Cyan)
                          strokeCap: StrokeCap.round, // Ujung garis tumpul membulat
                        ),
                        // Angka di tengah-tengah lingkaran
                        Center(
                          child: Text(
                            // Format 1 angka di belakang koma (contoh: 50.1%)
                            '${state.socEKF.toStringAsFixed(1)}%', 
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              color: Color(0xFF00BCD4),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 40),
                  
                  // --- Bagian Teks Total Voltage ---
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total Voltage',
                        style: Theme.of(
                          context,
                        ).textTheme.titleSmall?.copyWith(color: Colors.white54),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        // Format ke 2 desimal (contoh: 52.45 V)
                        '${state.totalVoltage.toStringAsFixed(2)} V', 
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: 0.5,
                            ),
                      ),
                    ],
                  ),
                ],
              ),
              // Menampilkan label "Charging/Discharging" berdasarkan nilai Arus (Current)
              _StatusIndicator(state: state), 
            ],
          ),
          const SizedBox(height: 24), // Jeda vertikal
          
          // --- Baris Arus, Daya, Kapasitas ---
          Row(
            children: [
              // Expanded membagi lebar kolom secara rata (1/3 masing-masing)
              Expanded(
                child: _MetricItem(
                  label: 'Current', // Label Arus (A)
                  value: '${state.current.toStringAsFixed(1)} A',
                ),
              ),
              Expanded(
                child: _MetricItem(
                  label: 'Power', // Label Daya (W)
                  value: '${state.power.toStringAsFixed(1)} W',
                ),
              ),
              Expanded(
                child: _MetricItem(
                  label: 'Capacity', // Label Kapasitas tersisa (Ah)
                  value: '${state.capacityRemain.toStringAsFixed(1)} Ah',
                ),
              ),
            ],
          ),
          const Divider(height: 32, color: Colors.white10),
          Row(
            children: [
              Expanded(
                child: _MetricItem(
                  label: 'MOS Temp',
                  value: '${state.tempMos.toStringAsFixed(1)}°C',
                ),
              ),
              Expanded(
                child: _MetricItem(
                  label: 'Bat T1',
                  value: '${state.batTemp1.toStringAsFixed(1)}°C',
                ),
              ),
              Expanded(
                child: _MetricItem(
                  label: 'Bat T2',
                  value: '${state.batTemp2.toStringAsFixed(1)}°C',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusIndicator extends StatelessWidget {
  const _StatusIndicator({required this.state});
  final BmsState state;

  @override
  Widget build(BuildContext context) {
    String label = 'Idle';
    Color color = Colors.white30;

    if (state.current > 0.1) {
      label = 'Charging';
      color = const Color(0xFF4CAF50);
    } else if (state.current < -0.1) {
      label = 'Discharging';
      color = Colors.orange;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _MetricItem extends StatelessWidget {
  const _MetricItem({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white38, fontSize: 10),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
      ],
    );
  }
}

// Widget Kustom untuk menampilkan Kotak-kotak kecil nilai masing-masing baterai (Cell Voltages)
class _SmallGridCard extends StatelessWidget {
  const _SmallGridCard({
    required this.title,
    required this.values,
    required this.unit,
    required this.decimal,
    required this.color,
  });

  final String title;
  final List<double> values; // Menerima data daftar (list/array) seperti nilai voltase tiap cell
  final String unit; // Misal 'V'
  final int decimal; // Berapa angka dibelakang koma
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Judul Kotak Utama (Misalnya "Cell Voltages")
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 12),
          
          // GridView berfungsi menata elemen menjadi format kotak-kotak tabel (kisi)
          GridView.builder(
            shrinkWrap: true, // Biar tinggi tabel menyesuaikan jumlah isinya
            physics: const NeverScrollableScrollPhysics(), // Scroll dinonaktifkan di sini karena sudah ada scroll utama di luar
            itemCount: values.length, // Berapa banyak kotak yang akan digambar (tergantung panjang array cell)
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4, // Dibagi menjadi 4 kolom menyamping
              mainAxisSpacing: 8, // Jarak vertikal antar kotak 8 pixel
              crossAxisSpacing: 8, // Jarak horizontal antar kotak 8 pixel
              childAspectRatio: 1.2, // Rasio ukuran per kotaknya (Agak lebar dikit)
            ),
            // Proses "menggambar" masing-masing kotak berdasarkan index (urutan ke-berapa)
            itemBuilder: (context, index) {
              return Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.03),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center, // Posisikan teks di tengah atas-bawah
                  children: [
                    // Label angka sel (urutan baterai ke-1, ke-2, dst)
                    Text(
                      '${index + 1}',
                      style: const TextStyle(
                        fontSize: 9,
                        color: Colors.white30,
                      ),
                    ),
                    // Menampilkan isi datanya (Misalnya 3.250)
                    Text(
                      values[index].toStringAsFixed(decimal),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: color,
                      ),
                    ),
                    // Teks satuan di bawah angka (Misalnya 'V')
                    Text(
                      unit,
                      style: const TextStyle(
                        fontSize: 8,
                        color: Colors.white24,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
