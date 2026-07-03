import 'dart:convert';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import '../models/bms_state.dart';

class MqttService {
  // === KONFIGURASI SERVER (BROKER) MQTT ===
  // Broker MQTT adalah "kantor pos" perantara di internet. 
  // Alat ESP32 dan Aplikasi HP ini sama-sama terhubung ke broker ini.
  final String broker = 'broker.emqx.io'; // Kita pakai server gratisan dari EMQX
  final int port = 1883; // Port standar untuk protokol MQTT tanpa SSL

  // === PREFIX TOPIC (KATA SANDI RUANG SIKRET) ===
  // Prefix ini harus sama persis dengan yang diprogram pada alat ESP32/BMS.
  // MQTT bekerja berdasarkan "Topic" (seperti grup chat). 
  // Jika topic di HP berbeda dengan di alat, mereka tidak akan saling mendengar.
  final String mqttPrefix = 'bms_panel/2602165';
  // ============================================================

  late MqttServerClient client; // Objek client MQTT
  
  // Callback (fungsi yang dipanggil) saat state berhasil diperbarui oleh data MQTT baru
  final void Function(BmsState) onStateUpdated;
  
  // Menyimpan state/kondisi terakhir dari aplikasi
  BmsState currentState;

  MqttService({required this.currentState, required this.onStateUpdated}) {
    client = MqttServerClient(
      broker,
      'flutter_bms_${DateTime.now().millisecondsSinceEpoch}',
    );
    client.port = port;
    client.logging(on: false);
    client.keepAlivePeriod = 60;
  }

  // Fungsi ini untuk memulai koneksi ke kantor pos (Broker MQTT)
  Future<void> connect() async {
    try {
      print('Menghubungkan ke MQTT Broker...'); // Pesan log di konsol programmer
      await client.connect(); // Mencoba terhubung. Proses ini butuh internet.
      print('MQTT Terhubung!');
      
      // Jika berhasil nyambung, langsung jalankan fungsi "berlangganan grup/topik"
      _subscribeToTopics();
    } catch (e) {
      // Jika error (misal no internet), masuk kesini
      print('Gagal terhubung: $e');
      client.disconnect(); // Putuskan total agar bisa diulang nantinya
    }
  }

  // === FUNGSI RECONNECT (Dipanggil saat layar ditarik kebawah - Pull-to-Refresh) ===
  // Bertugas memutus dan menyambung ulang koneksi MQTT secara paksa
  Future<void> reconnect() async {
    print('Mencoba menyambungkan ulang MQTT...');
    
    // Jika kondisinya sedang nyambung, putuskan terlebih dahulu
    if (client.connectionStatus?.state == MqttConnectionState.connected) {
      client.disconnect();
    }

    // Ubah status ke offline sementara agar UI tahu kita sedang proses reconnect (bisa memutar animasi loading)
    currentState = currentState.copyWith(bmsStatus: 'offline');
    onStateUpdated(currentState); // Lapor ke UI (main.dart) kalau kita sedang offline

    await connect(); // Coba nyambung lagi pakai fungsi connect() di atas
  }

  final Map<int, Map<String, dynamic>> _pendingRelayCommands = {};

  void _subscribeToTopics() {
    // Menggunakan variabel mqttPrefix agar dinamis dan tidak ada typo
    // Berlangganan ke topik-topik MQTT untuk menerima data real-time dari alat
    client.subscribe('$mqttPrefix/data/main', MqttQos.atMostOnce);
    client.subscribe('$mqttPrefix/data/soc_bawaan', MqttQos.atMostOnce);
    client.subscribe('$mqttPrefix/state/switches', MqttQos.atMostOnce);
    client.subscribe('$mqttPrefix/state/settings', MqttQos.atMostOnce);
    client.subscribe('$mqttPrefix/status', MqttQos.atMostOnce);
    client.subscribe('$mqttPrefix/state/relays', MqttQos.atMostOnce);

    // Mendengarkan setiap ada pesan baru yang masuk dari topik yang kita subscribe
    client.updates!.listen((c) {
      final recMess = c[0].payload as MqttPublishMessage;
      final payload = MqttPublishPayload.bytesToStringAsString(
        recMess.payload.message,
      );
      // Memparsing/memproses pesan yang masuk berdasarkan topiknya
      _handleMessage(c[0].topic, payload);
    });
  }

  void _handleMessage(String topic, String payload) {
    try {
      if (topic.endsWith('/status')) {
        currentState = currentState.copyWith(bmsStatus: payload);
        onStateUpdated(currentState);
        return;
      }

      final data = jsonDecode(payload);

      // LOGIKA STOPWATCH WAKTU RESPON RELAY (PENGUJIAN ALAT)
      // Ini adalah sistem canggih untuk mengukur seberapa "Cepat" alat ESP32 kita memproses 
      // ketikan saklar di HP, meresponnya dengan aksi nyata, dan mengirim balasan ke HP lagi.
      if (topic.contains('state/relays')) {
        // Ambil data-data log stopwatch sebelumnya dari currentState agar tidak hilang
        List<int?> newOnMs = List.from(currentState.latestOnMs);
        List<int?> newOffMs = List.from(currentState.latestOffMs);
        List<RelayTestLog> newLogs = List.from(currentState.relayLogs);

        bool isUpdated = false; // Penanda apakah ada perubahan data

        // Karena kita punya 4 relay, kita loop dari 0 sampai 3
        for (int i = 0; i < 4; i++) {
          String key = 'relay_${i + 1}'; // Bikin string contohnya: "relay_1", "relay_2", dll.
          
          // Mengecek, apakah balasan ESP32 yang baru masuk ini mengandung status relay nomor (i+1)?
          if (data.containsKey(key)) {
            String actualState = data[key]; // Ambil isinya, (contoh bernilai "ON" atau "OFF")

            // Apakah aplikasi sedang "menunggu" balasan perintah relay ke-(i)?
            if (_pendingRelayCommands.containsKey(i)) {
              // Apakah balasan asli dari ESP32 ("actualState") 
              // SAMA persis dengan yang kita perintahkan ke dia ("expectedState")?
              if (_pendingRelayCommands[i]!['expectedState'] == actualState) {
                
                // Jika BENAR SAMA, mari kita matikan "Stopwatch" nya
                // Waktu mulai adalah saat perintah pertama ditekan dari tombol HP
                DateTime startTime = _pendingRelayCommands[i]!['startTime'];
                
                // Waktu saat ini dikurangi Waktu mulai (dalam satuan Milidetik / Milliseconds)
                int responseTimeMs = DateTime.now()
                    .difference(startTime)
                    .inMilliseconds;

                // Karena balasan sudah diterima, hapus memori status menunggunya
                _pendingRelayCommands.remove(i);

                // Simpan metrik waktu response ke tabel atau grafik, dipisah antara perintah ON dan OFF
                if (actualState == 'ON') {
                  newOnMs[i] = responseTimeMs;
                } else {
                  newOffMs[i] = responseTimeMs;
                }

                // Masukkan ke log riwayat untuk ditampilkan di menu tabel "Test Logs"
                newLogs.add(RelayTestLog(i, actualState, responseTimeMs));
                isUpdated = true;
              }
            }
          }
        }

        // Jika data logs atau metric waktu berubah, perbarui currentState dan kabari UI
        if (isUpdated) {
          currentState = currentState.copyWith(
            latestOnMs: newOnMs,
            latestOffMs: newOffMs,
            relayLogs: newLogs,
          );
        }
      }
      
      // LOGIKA PARSING DATA SENSOR (Tegangan, Arus, Suhu)
      // MQTT topic 'data/main' dikirim alat secara terus-menerus berisi data sensor
      else if (topic.contains('data/main')) {
        // Kita timpa/update "currentState" aplikasi dengan angka sensor mentah (JSON)
        // yang baru diterima dari alat BMS via MQTT.
        currentState = currentState.copyWith(
          socEKF: currentState.socEKF, // Tetap gunakan socEKF dari Firebase, JANGAN TIMPA pakai MQTT
          
          // Angka-angka di MQTT datang dalam string/number bebas, kita ubah paksa ke format Desimal (Double)
          totalVoltage: (data['voltage'] ?? 0).toDouble(), // ?? 0 berarti "jika null/error, isi 0"
          current: (data['current'] ?? 0).toDouble(),
          power: (data['power'] ?? 0).toDouble(),
          tempMos: (data['mos_temp'] ?? 0).toDouble(),
          batTemp1: (data['bat_temp1'] ?? 0).toDouble(),
          batTemp2: (data['bat_temp2'] ?? 0).toDouble(),
          
          // Data ini berupa list array panjang (misal [3.2, 3.3, 3.2]),
          // Map bertugas berkeliling me-looping isi list dan menjadikannya Double 
          cellVoltages: List<double>.from(
            (data['cells_v'] ?? []).map((x) => (x as num).toDouble()),
          ),
          // Mengambil array resistansi/hambatan kabel (jika fitur alat mendukungnya)
          wireRes: List<double>.from(
            (data['wire_res'] ?? []).map((x) => (x as num).toDouble()),
          ),
        );
      }
      // Parsing Data SOC Bawaan
      else if (topic.contains('data/soc_bawaan')) {
        currentState = currentState.copyWith(
          socCC: (data['soc_jk'] ?? 0).toDouble(),
          capacityRemain: (data['capacity_remain'] ?? 0).toDouble(),
        );
      }
      // Parsing Status Switch BMS
      else if (topic.contains('state/switches')) {
        currentState = currentState.copyWith(
          isCharging: data['charge_switch'] == 'ON',
          isDischarging: data['discharge_switch'] == 'ON',
          isBalancing: data['balance_switch'] == 'ON',
        );
      }
      // Parsing Setting BMS
      else if (topic.contains('state/settings')) {
        currentState = currentState.copyWith(
          cellCountSetting: data['cell_count_setting'] ?? 8,
          capacitySetting: (data['capacity_setting'] ?? 0).toDouble(),
          balanceTrigV: (data['balance_trig_v'] ?? 0).toDouble(),
        );
      }

      onStateUpdated(currentState);
    } catch (e) {
      print('Error parsing JSON dari $topic: $e');
    }
  }

  // Kontrol Relay Eksternal
  void publishRelayCommand(int index, bool uiIsOn) {
    final command = uiIsOn ? 'ON' : 'OFF';
    final List<String> relayTopics = [
      '$mqttPrefix/switch/relay_1/command',
      '$mqttPrefix/switch/relay_2/command',
      '$mqttPrefix/switch/relay_3/command',
      '$mqttPrefix/switch/relay_4/command',
    ];

    // MULAI STOPWATCH
    _pendingRelayCommands[index] = {
      'startTime': DateTime.now(),
      'expectedState': command,
    };

    _publishString(relayTopics[index], command);
  }

  // Kontrol Switch Internal BMS (Charge/Discharge/Balance)
  void publishBmsSwitchCommand(String switchName, bool isOn) {
    final command = isOn ? 'ON' : 'OFF';
    final topic = '$mqttPrefix/switch/${switchName}_switch/command';
    _publishString(topic, command);
  }

  // Kontrol Setting Angka BMS (Cell Count/Capacity/Balance Trig)
  void publishBmsNumberCommand(String settingName, String value) {
    final topic = '$mqttPrefix/number/$settingName/command';
    _publishString(topic, value);
  }

  void _publishString(String topic, String payload) {
    final builder = MqttClientPayloadBuilder();
    builder.addString(payload);
    client.publishMessage(topic, MqttQos.atMostOnce, builder.payload!);
    print('Command sent -> Topic: $topic | Payload: $payload');
  }

  // --- FUNGSI BARU UNTUK KONTROL OLED ---
  void publishOledPageCommand(String pagePayload) {
    // pagePayload bisa berisi "NEXT" atau angka "1" sampai "7"
    final topic = '$mqttPrefix/display/page/command';
    _publishString(topic, pagePayload);
  }
}
