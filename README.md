# SMART BMS IoT - Dokumentasi Aplikasi

Selamat datang di kode sumber aplikasi SMART BMS IoT (Battery Management System). 
Aplikasi ini dibuat menggunakan framework **Flutter** dan berfungsi sebagai pusat kontrol jarak jauh untuk memantau serta mengatur sistem baterai secara real-time via internet.

---

## Alur Kerja (Flow) Aplikasi secara High-Level

Secara garis besar, beginilah cara aplikasi ini bekerja dari awal dibuka hingga menampilkan dan mengirim data:

1. **Aplikasi Mulai (Startup & Inisialisasi)**
   Saat aplikasi dibuka, file utama akan menyiapkan mesin Flutter dan terhubung ke layanan *Google Firebase* (sebagai database cloud utama).

2. **Manajemen State (Pusat Memori)**
   Aplikasi membuat sebuah memori pusat bernama `BmsState`. Semua data sensor terbaru (Voltase, Suhu, Status Relay) akan disimpan di sini. Agar semua layar UI bisa tahu jika ada data baru, aplikasi menggunakan "Pipa Penyiaran" yang disebut `StreamController`.

3. **Menerima Data (Download / Subscribe)**
   Aplikasi mendapatkan data dari DUA sumber yang berjalan secara paralel:
   - **MQTT Broker:** Melalui `MqttService`, aplikasi berlangganan (subscribe) ke topik-topik pesan dari alat ESP32. Ini memberikan data berkecepatan tinggi yang instan (seperti voltase tiap sel baterai atau status saklar).
   - **Firebase Realtime Database:** Aplikasi mendengarkan "node" `bms_realtime`. Jika ada data masuk ke server cloud, aplikasi akan menggabungkannya ke memori utama (`BmsState`).

4. **Menampilkan ke Layar (Render UI)**
   Layar-layar antarmuka (UI) dibangun dengan widget khusus bernama `StreamBuilder`. Widget ini selalu menempel telinganya ke `StreamController`. Setiap kali alat ESP32 mengirim data baru, UI otomatis menggambar ulang angkanya di layar tanpa perlu kita tekan tombol refresh.

5. **Mengirim Perintah (Control / Publish)**
   Jika pengguna menekan tombol saklar (misal menyalakan Relay 1) di layar HP:
   - UI pura-pura menyalakan tombol secara instan agar terasa responsif (Optimistic Update).
   - Lalu aplikasi menyuruh `MqttService` mengirim pesan komando (publish "ON") ke alamat topik MQTT milik Relay 1.
   - Alat ESP32 membaca pesan itu, menyalakan fisiknya, dan membalas dengan status aktualnya ke HP. Aplikasi kemudian mengukur seberapa lama jeda waktunya (Stopwatch/Response Time).

6. **Melihat Riwayat (History Charts)**
   Di layar *Cloud Data*, aplikasi bisa menarik data historis per-tanggal (yang sebelumnya sudah disimpan oleh alat ke Firebase), lalu mengubah titik-titik data tersebut menjadi grafik garis yang cantik menggunakan pustaka `fl_chart`.

---

## Struktur Folder dan File (Isi Logika)

Semua kode logika buatan kita berada di dalam folder utama `lib/`. Berikut adalah penjelasan detail dari tiap folder dan file:

### 1. File Utama (Root `lib/`)
* **`main.dart`**
  Ini adalah jantung aplikasi. Berisi titik masuk (`main()`), pengaturan Firebase awal, dan pengaturan tema visual (warna, font). Di sinilah `StreamController` berada, tempat berkumpulnya fungsi utama seperti koneksi MQTT dan pendengar Firebase. Semua fungsi klik dari tombol-tombol di UI bermuara ke sini untuk dihubungkan ke MQTT.
* **`firebase_options.dart`**
  File ini dibuat *otomatis* oleh sistem Firebase. Isinya adalah kode rahasia dan kunci API untuk menyambungkan aplikasi Flutter kita dengan server Firebase milik Anda. JANGAN ubah isinya secara manual.

### 2. Folder `lib/models/`
Folder ini berisi "cetakan" atau format kerangka data.
* **`bms_state.dart`**
  Berisi kerangka kelas `BmsState` yang mendaftar apa saja yang harus diingat oleh aplikasi (seperti: voltase, arus, suhu, daftar status relay). File ini juga punya fungsi `copyWith()` yang berguna untuk memperbarui satu data saja tanpa merusak data lainnya.
* **`firebase_state.dart`**
  Berisi format `FirebaseBmsData`. Tugas utamanya adalah menerjemahkan data mentah (format Map/JSON berantakan) yang datang dari Firebase menjadi objek rapi yang mudah dibaca oleh Flutter.

### 3. Folder `lib/services/`
Folder ini berisi mesin-mesin pekerja yang berjalan di belakang layar (tidak terlihat pengguna).
* **`mqtt_service.dart`**
  Pekerja khusus pengantar pesan MQTT. Logika di dalamnya meliputi: cara terhubung ke server `broker.emqx.io`, cara membaca (*subscribe*) dan memotong-motong data JSON dari ESP32, logika pengukur waktu (*stopwatch*) kecepatan respon relay, dan cara mengirim balik perintah (*publish*) ke BMS atau alat kontrol hardware.

### 4. Folder `lib/screens/`
Folder ini berisi tampilan "Layar" utuh (UI) yang bisa dilihat langsung oleh pengguna di HP.
* **`main_navigation.dart`**
  Ini adalah kerangka dasar aplikasi (seperti bingkai). File ini menyediakan navigasi tab menu di bawah layar (menggunakan `NavigationBar` dan `PageView`). File ini juga memiliki logika *Pop-Up* untuk remote TV OLED (layar virtual yang muncul dari bawah).
* **`metrics_screen.dart`**
  Layar Dashboard/Metrik. Bertugas menyusun tampilan visual yang indah berupa lingkaran (Gauge) voltase, arus, daya, suhu, dan bar nilai voltase untuk masing-masing sel baterai.
* **`bms_control_screen.dart`**
  Layar Kontrol BMS. Berisi saklar (Switch) khusus untuk menghidupkan fungsi Charge, Discharge, dan Balance BMS. Terdapat juga input form jika pengguna ingin mengetik kapasitas baterai atau target cell baru secara manual.
* **`control_screen.dart`**
  Layar Kontrol Hardware Eksternal. Hanya berisi deretan tombol saklar untuk mengendalikan Relay (seperti Relay Kipas, Lampu, dll). Di sini juga didefinisikan fitur ditarik untuk memuat ulang (*Pull to refresh*).
* **`DB_screen.dart`**
  Layar Data Cloud. Layar ini memiliki tab sendiri (Realtime & History). Layar ini langsung mengambil data dari Firebase Database (tanpa lewat memori pusat) untuk menyajikan angka seketika dan grafik garis (Charts) histori voltase, arus, dan SoC dari waktu ke waktu.
* **`analytics_screen.dart`**
  *(Layar Tambahan)* Berisi antarmuka opsional untuk melihat data analitik statistik lanjutan jika fitur ini diaktifkan.

### 5. Folder `lib/widgets/`
*(Jika ada)* Folder ini digunakan untuk memecah UI yang rumit menjadi bagian "Komponen" kecil agar bisa dipakai berulang kali (misalnya, desain kotak/card tombol relay, desain jarum speedometer, dll). Bentuknya biasanya dipanggil ke dalam file `screens/`.

---
*Dokumentasi ini ditulis untuk memandu pemula agar mudah memahami alur dari ujung ke ujung pada sistem SMART BMS IoT.*
