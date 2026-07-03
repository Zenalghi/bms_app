import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import '../models/firebase_state.dart';

class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // 1. Membuat target referensi ke Firebase Realtime Database khusus pada label data (node) 'bms_realtime'
    // Node ini menyimpan rangkuman data sensor terkini yang selalu dikirimkan oleh alat (ESP32).
    final databaseRef = FirebaseDatabase.instance.ref('bms_realtime');

    // 2. StreamBuilder mirip dengan telinga yang terus mendengarkan perubahan data secara langsung di cloud
    // Jika ada satu data saja yang berubah di database, layar ini akan OTOMATIS tergambar ulang menampilkan angka terbaru.
    return StreamBuilder<DatabaseEvent>(
      stream: databaseRef.onValue, // Sumber suara/data yang didengarkan
      builder: (context, snapshot) {
        // Objek kosong untuk menyimpan data BMS (nilai 0 / awal)
        FirebaseBmsData data = FirebaseBmsData.initial();

        // 3. Mengecek jika proses download data berhasil dan datanya tidak kosong
        if (snapshot.hasData && snapshot.data!.snapshot.value != null) {
          // data mentah yang datang dari database berformat (Key, Value) JSON yang abstrak, kita jadikan Map.
          final rawData = Map<dynamic, dynamic>.from(
            snapshot.data!.snapshot.value as Map,
          );
          
          // Mengkonversi format Map tadi menjadi Model Data terstruktur rapi yang sudah kita buat (FirebaseBmsData)
          // Sekarang kita bisa memanggil nilai variabelnya mudah, misal `data.voltage`, `data.power`, dsb.
          data = FirebaseBmsData.fromMap(rawData);
        }

        // 4. Membungkus nilai-nilai data (dari Firebase tadi) ke dalam daftar/array agar mudah ditata dalam Grid (Kotak-kotak)
        // Tiap titik punya nama, format tulisan tebalnya (beserta desimal), dan warna kotaknya
        final items = [
          _DataPoint("SOC (EKF)", "${data.socEKF.toStringAsFixed(1)}%", const Color(0xFF00BCD4)),
          _DataPoint("SOC (CC)", "${data.socCC.toStringAsFixed(1)}%", Colors.orangeAccent),
          _DataPoint("Voltage", "${data.voltage.toStringAsFixed(2)}V", Colors.greenAccent),
          _DataPoint("Current", "${data.current.toStringAsFixed(2)}A", Colors.yellowAccent),
          _DataPoint("Power", "${data.power.toStringAsFixed(1)}W", Colors.purpleAccent),
          _DataPoint("Avg Cell", "${data.avgCellV.toStringAsFixed(3)}V", Colors.blueAccent),
          _DataPoint("Delta V", "${data.deltaV.toStringAsFixed(3)}V", Colors.redAccent),
          _DataPoint("Max Cell", "${data.maxCellV.toStringAsFixed(3)}V", Colors.green),
          _DataPoint("Min Cell", "${data.minCellV.toStringAsFixed(3)}V", Colors.red),
          _DataPoint("MOS Temp", "${data.mosTemp}°C", Colors.deepOrangeAccent),
          _DataPoint("Bat Temp 1", "${data.batTemp1}°C", Colors.tealAccent),
          _DataPoint("Bat Temp 2", "${data.batTemp2}°C", Colors.tealAccent),
          _DataPoint("Room Temp", "${data.roomTemp.toStringAsFixed(1)}°C", Colors.pinkAccent),
          _DataPoint("Humidity", "${data.roomHum.toStringAsFixed(0)}%", Colors.lightBlueAccent),
        ];

        // 5. Membuat Layout yang bisa discroll secara utuh (jika datanya sangat banyak)
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Judul Halaman
              const Text(
                'Data Cloud',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              const Text(
                'BMS Data from Firebase',
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),
              const SizedBox(height: 20),

              // 6. Membuat struktur Tampilan Tabel Berkotak-kotak (Grid)
              GridView.builder(
                shrinkWrap: true, // Tabel hanya memakan tempat sebesar isi anak-anaknya, bukan seluruh layar
                physics: const NeverScrollableScrollPhysics(), // Mematikan scroll Grid, biarkan layar utama saja yang bisa scroll
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2, // Tabel dibagi menjadi dua Kolom / Kotak bersebelahan
                  crossAxisSpacing: 12, // Jarak horizontal antar kotak 12 pixel
                  mainAxisSpacing: 12, // Jarak vertikal antar baris 12 pixel
                  childAspectRatio: 1.4, // Perbandingan panjang/lebar kotak. Kotak jadi lumayan lebar (landscape sedikit)
                ),
                itemCount: items.length, // Menghitung total data agar tabel tahu kapan harus berhenti
                // Proses melukis setiap kotakan dengan memanggil fungsi _buildCard dan menyisipkan data masing-masing
                itemBuilder: (context, index) => _buildCard(items[index]),
              ),
            ],
          ),
        );
      },
    );
  }

  // Fungsi/Widget untuk mendesain gambar visual per Satu Kotak kecil di Grid
  Widget _buildCard(_DataPoint item) {
    return Container(
      padding: const EdgeInsets.all(12), // Memberikan batas dalam 12 pixel dari tulisan ke tepi kotak
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A), // Warna dasar abu-abu
        borderRadius: BorderRadius.circular(15), // Membuat keempat sudut kotak sedikit membulat (tumpul)
        // Garis tepi kotak tipis (opacity 0.1 / sangat transparan), dengan warna yang kita tentukan per item
        border: Border.all(color: item.color.withOpacity(0.1)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center, // Centered vertically (teks ditaruh di tengah sumbu y atas-bawah)
        crossAxisAlignment: CrossAxisAlignment.center, // Centered horizontally (teks ditaruh di tengah sumbu x kiri-kanan)
        children: [
          // Nama sensor / judulnya (Misal: "SOC (EKF)")
          Text(
            item.title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white54, // Abu-abu agak keputihan
              fontSize: 12,
              fontWeight: FontWeight.w600, // Semi tebal
            ),
          ),
          const SizedBox(height: 8), // Jarak antara nama dengan nilai
          
          // Angka besar dari sensornya (Misal: "12.3V")
          Text(
            item.value,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: item.color, // Warnanya unik per kotak agar keren dipandang
              fontSize: 22, // Ukuran huruf besar agar jelas
              fontWeight: FontWeight.bold, // Huruf dicetak sangat tebal (Bold)
            ),
          ),
        ],
      ),
    );
  }
}

// Model kelas sederhana ini cuma berguna sebagai "Kantong Plastik" sementara 
// untuk membawa nama judul, isi angkanya, dan warnanya dari kode Array di atas menuju kode penggambaran desain kotaknya (_buildCard).
class _DataPoint {
  final String title;
  final String value;
  final Color color;
  _DataPoint(this.title, this.value, this.color);
}
