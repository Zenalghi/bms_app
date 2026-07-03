import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import '../models/firebase_state.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';

class DbScreen extends StatefulWidget {
  const DbScreen({super.key});

  @override
  State<DbScreen> createState() => _DbScreenState();
}

class _DbScreenState extends State<DbScreen> {
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: const Color(0xFF121212),
        appBar: AppBar(
          backgroundColor: const Color(0xFF1A1A1A),
          title: const Text(
            'Cloud Data',
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
          ),
          bottom: const TabBar(
            indicatorColor: Color(0xFF00BCD4),
            labelColor: Color(0xFF00BCD4),
            unselectedLabelColor: Colors.white54,
            tabs: [
              Tab(text: 'Realtime'),
              Tab(text: 'History'),
            ],
          ),
        ),
        body: const TabBarView(children: [_RealtimeTab(), _HistoryTab()]),
      ),
    );
  }
}

class _RealtimeTab extends StatelessWidget {
  const _RealtimeTab();

  @override
  Widget build(BuildContext context) {
    // Referensi ke path 'bms_realtime' di Firebase Database
    final databaseRef = FirebaseDatabase.instance.ref('bms_realtime');

    // StreamBuilder ini akan otomatis memuat ulang UI di tab Realtime ketika ada
    // perubahan data yang masuk ke node 'bms_realtime' di Firebase.
    return StreamBuilder<DatabaseEvent>(
      stream: databaseRef.onValue,
      builder: (context, snapshot) {
        FirebaseBmsData data = FirebaseBmsData.initial();

        if (snapshot.hasData && snapshot.data!.snapshot.value != null) {
          final rawData = Map<dynamic, dynamic>.from(
            snapshot.data!.snapshot.value as Map,
          );
          data = FirebaseBmsData.fromMap(rawData);
        }

        final items = [
          _DataPoint("SOC", "${data.socEKF.toStringAsFixed(1)}%"),
          _DataPoint("Voltage", "${data.voltage.toStringAsFixed(2)}V"),
          _DataPoint("Current", "${data.current.toStringAsFixed(2)}A"),
          _DataPoint("Power", "${data.power.toStringAsFixed(1)}W"),
        ];

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Realtime Cloud Data',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 16),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 1.4,
                ),
                itemCount: items.length,
                itemBuilder: (context, index) => _buildCard(items[index]),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCard(_DataPoint item) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: const Color(0xFF00BCD4).withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            item.title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            item.value,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF00BCD4),
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _DataPoint {
  final String title;
  final String value;
  _DataPoint(this.title, this.value);
}

class _HistoryTab extends StatefulWidget {
  const _HistoryTab();

  @override
  State<_HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<_HistoryTab> {
  String _selectedPeriod = 'Today';
  bool _isLoading = true;
  List<FlSpot> _socSpots = [];
  List<FlSpot> _voltageSpots = [];
  List<FlSpot> _currentSpots = [];
  List<FlSpot> _powerSpots = [];

  double _minX = 0;
  double _maxX = 0;

  @override
  void initState() {
    super.initState();
    _fetchHistoryData();
  }

  // Fungsi ini mengambil data histori dari Firebase secara asynchronous
  // Data disimpan per-hari dengan format key tanggal (yyyy-MM-dd) di bawah node 'bms_history'
  Future<void> _fetchHistoryData() async {
    setState(() => _isLoading = true); // Tampilkan indikator loading

    // Tentukan berapa hari ke belakang yang akan diambil berdasarkan periode yang dipilih
    int daysToFetch = _selectedPeriod == 'Today'
        ? 1
        : (_selectedPeriod == '7 Days' ? 7 : 30);
    DateTime now = DateTime.now();

    List<Future<DataSnapshot>> futures = [];
    // Looping untuk membuat query pengambilan data masing-masing hari secara bersamaan (parallel)
    for (int i = 0; i < daysToFetch; i++) {
      DateTime date = now.subtract(Duration(days: i));
      String dateStr = DateFormat('yyyy-MM-dd').format(date);
      futures.add(FirebaseDatabase.instance.ref('bms_history/$dateStr').get());
    }

    try {
      final results = await Future.wait(futures);

      List<Map<String, dynamic>> allData = [];

      for (int i = 0; i < results.length; i++) {
        final snapshot = results[i];
        if (snapshot.exists && snapshot.value != null) {
          final dataMap = Map<dynamic, dynamic>.from(snapshot.value as Map);

          dataMap.forEach((key, value) {
            final entry = Map<String, dynamic>.from(value as Map);
            String timeStr = entry['timestamp'] ?? "00:00:00";
            List<String> parts = timeStr.split(':');
            double hours = 0;
            if (parts.length >= 2) {
              hours = int.parse(parts[0]) + (int.parse(parts[1]) / 60.0);
            }

            // Map the day offset
            double absoluteX = (daysToFetch - 1 - i) * 24.0 + hours;

            allData.add({
              'x': absoluteX,
              'soc': (entry['soc_ekf'] ?? 0).toDouble(),
              'voltage': (entry['voltage'] ?? 0).toDouble(),
              'current': (entry['current'] ?? 0).toDouble(),
              'power': (entry['power'] ?? 0).toDouble(),
            });
          });
        }
      }

      // Urutkan data berdasarkan sumbu X (waktu absolut) dari terlama ke terbaru
      allData.sort((a, b) => a['x'].compareTo(b['x']));

      _socSpots = [];
      _voltageSpots = [];
      _currentSpots = [];
      _powerSpots = [];

      // Konversi data mentah menjadi FlSpot (format titik kordinat grafik di pustaka fl_chart)
      for (var d in allData) {
        _socSpots.add(FlSpot(d['x'], d['soc']));
        _voltageSpots.add(FlSpot(d['x'], d['voltage']));
        _currentSpots.add(FlSpot(d['x'], d['current']));
        _powerSpots.add(FlSpot(d['x'], d['power']));
      }

      _minX = 0;
      _maxX = daysToFetch * 24.0;

      if (mounted) {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      print('Error fetching history: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Select Period:',
                style: TextStyle(color: Colors.white70),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A1A1A),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: const Color(0xFF00BCD4).withValues(alpha: 0.3),
                  ),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedPeriod,
                    dropdownColor: const Color(0xFF1A1A1A),
                    icon: const Icon(
                      Icons.arrow_drop_down,
                      color: Color(0xFF00BCD4),
                    ),
                    isDense: true,
                    style: const TextStyle(
                      color: Color(0xFF00BCD4),
                      fontWeight: FontWeight.bold,
                    ),
                    items: ['Today', '7 Days', '30 Days'].map((String value) {
                      return DropdownMenuItem<String>(
                        value: value,
                        child: Text(value),
                      );
                    }).toList(),
                    onChanged: (newValue) {
                      if (newValue != null) {
                        setState(() {
                          _selectedPeriod = newValue;
                        });
                        _fetchHistoryData();
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: Color(0xFF00BCD4)),
                )
              : _socSpots.isEmpty
              ? const Center(
                  child: Text(
                    "No history data found",
                    style: TextStyle(color: Colors.white54),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  children: [
                    _buildChartCard(
                      'SOC %',
                      _socSpots,
                      Colors.tealAccent,
                      0,
                      100,
                    ),
                    const SizedBox(height: 16),
                    _buildChartCard(
                      'Voltage (V)',
                      _voltageSpots,
                      Colors.lightBlueAccent,
                      null,
                      null,
                    ),
                    const SizedBox(height: 16),
                    _buildChartCard(
                      'Current (A)',
                      _currentSpots,
                      Colors.cyanAccent,
                      null,
                      null,
                    ),
                    const SizedBox(height: 16),
                    _buildChartCard(
                      'Power (W)',
                      _powerSpots,
                      const Color(0xFF00BCD4),
                      null,
                      null,
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildChartCard(
    String title,
    List<FlSpot> spots,
    Color color,
    double? minY,
    double? maxY,
  ) {
    return Container(
      height: 250,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white70,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: LineChart(
              LineChartData(
                minX: _minX,
                maxX: _maxX,
                minY: minY,
                maxY: maxY,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (value) =>
                      FlLine(color: Colors.white10, strokeWidth: 1),
                ),
                titlesData: FlTitlesData(
                  show: true,
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 22,
                      getTitlesWidget: (value, meta) {
                        if (value == _minX || value == _maxX)
                          return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 8.0),
                          child: Text(
                            value.toInt().toString() + 'h',
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 10,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 40,
                      getTitlesWidget: (value, meta) {
                        return Text(
                          value.toStringAsFixed(2),
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 10,
                          ),
                        );
                      },
                    ),
                  ),
                ),
                borderData: FlBorderData(show: false),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: true,
                    color: color,
                    barWidth: 2,
                    isStrokeCapRound: true,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      color: color.withValues(alpha: 0.1),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
