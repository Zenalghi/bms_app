// Mengimpor library 'dart:async' untuk mengaktifkan fitur asynchronous, 
// seperti StreamController dan StreamSubscription untuk aliran data real-time.
import 'dart:async';
// Mengimpor material design dari Flutter, yang berisi komponen-komponen UI (tombol, teks, layar).
import 'package:flutter/material.dart';
// Mengimpor paket Firebase Realtime Database untuk membaca data secara langsung dari cloud.
import 'package:firebase_database/firebase_database.dart';

// Mengimpor file-file model dan layar (UI) buatan sendiri dari folder aplikasi ini.
import 'models/bms_state.dart'; // Tempat kita mendefinisikan bentuk data BmsState
import 'models/firebase_state.dart'; // Tempat kita mendefinisikan bentuk data yang didapat dari Firebase
import 'screens/main_navigation.dart'; // Layar navigasi utama (menu bawah)
import 'services/mqtt_service.dart'; // File yang berisi logika untuk koneksi ke MQTT broker

// Mengimpor Firebase inti untuk inisialisasi aplikasi Firebase.
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart'; // File konfigurasi otomatis dari Firebase

// Fungsi utama (entry point) tempat aplikasi Flutter mulai berjalan.
// 'async' berarti fungsi ini bisa melakukan proses tunggu (menunggu proses yang tidak langsung selesai)
void main() async {
  // Wajib dipanggil jika kita ingin menggunakan plugin (seperti Firebase) sebelum runApp dipanggil.
  // Ini memastikan sistem dasar Flutter sudah aktif sepenuhnya.
  WidgetsFlutterBinding.ensureInitialized();
  
  // Memulai/menginisialisasi Firebase. 
  // 'await' berarti aplikasi akan berhenti sejenak di baris ini sampai Firebase siap digunakan.
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  
  // Memulai aplikasi dengan memanggil widget MyApp (didefinisikan di bawah).
  runApp(const MyApp());
}

// StatefulWidget berarti UI ini punya "State" (kondisi data) yang bisa berubah-ubah,
// dan jika berubah, layar akan digambar ulang.
class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  // StreamController adalah seperti "pipa air". Kita bisa memasukkan data (BmsState) di satu ujung,
  // dan komponen UI akan "mendengarkan" keluaran dari pipa ini di ujung lainnya.
  // Digunakan untuk menyebarkan perubahan data BmsState ke seluruh layar.
  late final StreamController<BmsState> _controller;
  
  // Variabel untuk menyimpan object MqttService (yang menangani kirim/terima pesan ke ESP32).
  late MqttService _mqttService;
  
  // _state adalah memori utama yang menyimpan seluruh data aplikasi saat ini 
  // (voltase, suhu, status saklar). Awalnya diisi dengan data kosong/nol (initial).
  BmsState _state = BmsState.initial();
  
  // Subscription ini bertugas sebagai "pendengar" ke Firebase.
  // Kalau kita menutup aplikasi, kita butuh ini untuk mematikan pendengaran agar tidak boros kuota/memori.
  StreamSubscription<DatabaseEvent>? _firebaseSubscription;

  // initState adalah fungsi yang *hanya dipanggil satu kali* saat aplikasi pertama kali dibuka.
  // Tempat yang tepat untuk melakukan persiapan awal.
  @override
  void initState() {
    super.initState();
    
    // Kita membuat "pipa" StreamController bertipe broadcast, 
    // artinya pipa ini bisa didengarkan oleh *banyak* layar sekaligus.
    _controller = StreamController<BmsState>.broadcast();
    
    // Memasukkan data awal (BmsState.initial()) ke dalam pipa agar UI punya data pertama untuk ditampilkan.
    _controller.add(_state); 

    // Membuat objek MqttService. Kita memberikan currentState (_state) kepadanya,
    // dan juga memberitahu apa yang harus dilakukan (onStateUpdated) jika ada data MQTT masuk.
    _mqttService = MqttService(
      currentState: _state,
      onStateUpdated: (newState) {
        // Blok ini dipanggil setiap kali MqttService berhasil memproses data baru dari ESP32.
        // 1. Simpan data baru itu ke memori _state kita.
        _state = newState;
        // 2. Masukkan data baru ke "pipa" agar UI langsung menggambar ulang dengan angka terbaru.
        _controller.add(_state);
      },
    );
    // Setelah objek dibuat, perintahkan MqttService untuk mulai menyambung ke broker (internet).
    _mqttService.connect();

    // Sekarang kita menyuruh aplikasi mendengarkan 'bms_realtime' di Firebase Realtime Database.
    // 'onValue.listen' berarti "Beri tahu aku setiap kali ada angka yang berubah di database Firebase!".
    _firebaseSubscription = FirebaseDatabase.instance.ref('bms_realtime').onValue.listen((event) {
      // Jika data dari Firebase tidak kosong (ada isinya)
      if (event.snapshot.value != null) {
        // Ambil data mentah dari Firebase dan ubah formatnya menjadi Map (pasangan Kunci dan Nilai)
        final rawData = Map<dynamic, dynamic>.from(event.snapshot.value as Map);
        
        // Terjemahkan data mentah Map tadi ke dalam model FirebaseBmsData yang kita buat
        final firebaseData = FirebaseBmsData.fromMap(rawData);
        
        // setState menyuruh Flutter untuk menggambar ulang UI jika diperlukan,
        // meskipun sebenarnya StreamController kita sudah melakukan tugas itu untuk layar lain.
        setState(() {
          // Kita *gabungkan* data lama kita dengan data baru dari Firebase.
          // copyWith artinya "salin data _state yang lama, tapi timpa variabel-variabel di bawah ini dengan nilai baru"
          _state = _state.copyWith(
            socEKF: firebaseData.socEKF, // Update persentase baterai (SOC)
            socCC: firebaseData.socCC,   // Update persentase baterai hitungan Coulomb Counting
            totalVoltage: firebaseData.voltage, // Update tegangan total
            current: firebaseData.current, // Update arus
            power: firebaseData.power,     // Update daya (Watt)
            tempMos: firebaseData.mosTemp, // Update suhu MOSFET
            batTemp1: firebaseData.batTemp1, // Update suhu baterai 1
            batTemp2: firebaseData.batTemp2, // Update suhu baterai 2
          );
        });
        
        // Kita juga harus memberi tahu MqttService bahwa _state sudah berubah karena Firebase,
        // supaya MqttService selalu punya data paling update.
        _mqttService.currentState = _state;
        
        // Masukkan data terbaru ini ke "pipa" agar seluruh layar langsung terupdate secara real-time.
        _controller.add(_state);
      }
    });
  }

  // dispose dipanggil ketika aplikasi ditutup atau widget dihapus secara permanen.
  @override
  void dispose() {
    // Membatalkan (cancel) langganan Firebase agar aplikasi tidak terus mendengarkan saat tertutup.
    _firebaseSubscription?.cancel();
    // Memutuskan koneksi MQTT agar tidak meninggalkan koneksi "nyangkut" di server broker.
    _mqttService.client.disconnect();
    // Menutup "pipa" pengalir data
    _controller.close();
    super.dispose();
  }

  // === FUNGSI REFRESH ===
  // Fungsi ini dipanggil secara otomatis saat pengguna menarik (swipe ke bawah) 
  // di layar untuk menyegarkan data.
  Future<void> _handleRefresh() async {
    // Menyuruh MqttService untuk putus dan nyambung kembali ke internet (broker)
    await _mqttService.reconnect();
  }

  // ===========================
  // Fungsi untuk mengirim pesan ke ESP32 agar memindahkan layar OLED
  void _handleOledPageChange(String pagePayload) {
    // Memanggil fungsi publish di mqtt_service
    _mqttService.publishOledPageCommand(pagePayload);
  }

  // Fungsi saat tombol/saklar Relay (saklar fisik) di UI ditekan (nyala/mati)
  // Menerima 'index' (nomor relay 0, 1, 2, atau 3) dan 'value' (true/false)
  void _handleRelayToggle(int index, bool value) {
    // 1. (Optimistic Update) Kita buat seolah-olah relay sudah berhasil ditekan
    // agar animasi tombol di layar HP langsung berubah instan tanpa perlu menunggu balasan alat.
    _state = _state.copyWith(
      relayStates: List<bool>.generate(
        _state.relayStates.length, // Menghasilkan ulang daftar status ke-4 relay
        (itemIndex) =>
            itemIndex == index ? value : _state.relayStates[itemIndex],
      ),
    );
    // Sinkronisasi data sementara ini ke service dan "pipa" UI
    _mqttService.currentState = _state;
    _controller.add(_state);
    
    // 2. Sekarang baru kita kirim perintah *asli*-nya lewat internet ke alat ESP32
    _mqttService.publishRelayCommand(index, value);
  }

  // Fungsi saat tombol/saklar internal BMS (Charge/Discharge/Balance) ditekan
  void _handleBmsSwitchToggle(String switchName, bool value) {
    // Mengubah state lokal (optimistic update) sesuai tombol mana yang ditekan
    if (switchName == 'charge') _state = _state.copyWith(isCharging: value);
    if (switchName == 'discharge')
      _state = _state.copyWith(isDischarging: value);
    if (switchName == 'balance') _state = _state.copyWith(isBalancing: value);

    // Sebarkan perubahan sementara ini ke UI
    _mqttService.currentState = _state;
    _controller.add(_state);
    
    // Kirim perintah aslinya lewat MQTT ke alat BMS
    _mqttService.publishBmsSwitchCommand(switchName, value);
  }

  // Fungsi saat pengguna menginput angka setting baru (misal ganti Kapasitas Baterai)
  void _handleBmsNumberSubmit(String settingName, String value) {
    // Langsung kirim perintah angka (String) tersebut ke MQTT broker
    _mqttService.publishBmsNumberCommand(settingName, value);
  }

  // Bagian "build" adalah tempat kita menggambar/menyusun tampilan aplikasi
  @override
  Widget build(BuildContext context) {
    // MaterialApp adalah struktur dasar aplikasi bergaya Android (Material)
    return MaterialApp(
      debugShowCheckedModeBanner: false, // Menghilangkan pita merah "DEBUG" di kanan atas
      title: 'SMART BMS IoT', // Judul aplikasi (biasanya terlihat di menu "Recent Apps" HP)
      
      // scrollBehavior mengatur perilaku saat kita melakukan gulir (scroll)
      // BouncingScrollPhysics memberi efek pantulan khas iOS saat scroll mencapai ujung layar
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        physics: const BouncingScrollPhysics(),
      ),
      
      // ThemeData mengatur tampilan warna (tema) utama aplikasi kita
      theme: ThemeData(
        useMaterial3: true, // Menggunakan bahasa desain Google yang terbaru (Material 3)
        brightness: Brightness.dark, // Aplikasi diset paksa ke Mode Gelap (Dark Mode)
        fontFamily: 'Poppins', // Jenis tulisan (font) menggunakan Poppins
        scaffoldBackgroundColor: const Color(0xFF121212), // Warna latar belakang abu-abu sangat gelap
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF00BCD4), // Warna biru Cyan sebagai warna aksen utama
          brightness: Brightness.dark,
          surface: const Color(0xFF1A1A1A), // Warna permukaan kotak (Card) di dalam layar
        ),
        // Mengatur tampilan navigasi/judul bar di atas layar
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF121212),
          foregroundColor: Colors.white, // Tulisan di AppBar berwarna putih
          elevation: 0, // Tanpa bayangan
        ),
      ),
      
      // 'home' adalah layar yang pertama kali ditampilkan saat aplikasi jalan.
      // Kita memanggil widget 'MainNavigation' dan melemparkan/memberikan ("passing")
      // seluruh fungsi-fungsi kontrol (refresh, oled, relay) sebagai parameter agar 
      // MainNavigation bisa memanggilnya nanti.
      home: MainNavigation(
        stateStream: _controller.stream, // Berikan selang keluaran dari "pipa" (stream)
        onRelayToggle: _handleRelayToggle,
        onBmsSwitchToggle: _handleBmsSwitchToggle,
        onBmsNumberSubmit: _handleBmsNumberSubmit,
        onRefresh: _handleRefresh,
        onOledPageChange: _handleOledPageChange,
      ),
    );
  }
}
