import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import '../models/transaction_model.dart';
import '../models/store_settings_model.dart';
import '../services/firebase_service.dart';
import '../services/store_settings_service.dart';
import '../widgets/modern_app_bar.dart';

class ReportPage extends StatefulWidget {
  const ReportPage({super.key});

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  final _firebaseService = FirebaseService();
  final _settingsService = StoreSettingsService();
  final _currencyFormatter = NumberFormat('#,##0', 'id_ID');

  // Date filter - default 1 minggu dari hari ini
  late DateTime _startDate;
  late DateTime _endDate;
  DateTimeRange? _selectedDateRange;

  StoreSettings? _storeSettings;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    // Set default to 1 minggu dari hari ini
    final now = DateTime.now();
    _endDate = DateTime(now.year, now.month, now.day, 23, 59, 59);
    _startDate = _endDate.subtract(const Duration(days: 6));
    _loadStoreSettings();
  }

  Future<void> _loadStoreSettings() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final settings = await _settingsService.getSettings();
      if (mounted) {
        setState(() {
          _storeSettings = settings;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading data: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: ModernAppBar(
        title: 'Laporan',
        subtitle: _storeSettings?.namaToko ?? 'Memuat...',
        actions: [
          ModernAppBarAction(
            icon: Icons.refresh,
            onPressed: () => setState(() {}),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () async {
                setState(() {});
              },
              child: ListView(
                padding: const EdgeInsets.all(16.0),
                children: [
                  // Date Range Filter
                  _buildDateRangeFilter(),
                  const SizedBox(height: 16),

                  // Summary Cards
                  _buildSummaryCards(),
                  const SizedBox(height: 16),

                  // Daily Revenue Chart
                  _buildDailyRevenueChart(),
                  const SizedBox(height: 16),

                  // Transaction List
                  _buildTransactionList(),
                ],
              ),
            ),
    );
  }

  Widget _buildDateRangeFilter() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Periode Laporan',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${DateFormat('dd MMM yyyy').format(_startDate)} - ${DateFormat('dd MMM yyyy').format(_endDate)}',
                    style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
            OutlinedButton.icon(
              onPressed: _showDateRangePicker,
              icon: const Icon(Icons.calendar_today, size: 18),
              label: const Text('Ubah'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCards() {
    return StreamBuilder<List<TransactionModel>>(
      stream: _firebaseService.getTransactions(limit: 1000),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Text(
                'Error: ${snapshot.error}',
                style: const TextStyle(color: Colors.red),
              ),
            ),
          );
        }

        final transactions = snapshot.data ?? [];

        // Filter by date range
        final filteredTransactions = transactions.where((transaction) {
          final transactionDate = transaction.createdAt;
          return transactionDate.isAfter(
                _startDate.subtract(const Duration(seconds: 1)),
              ) &&
              transactionDate.isBefore(
                _endDate.add(const Duration(seconds: 1)),
              );
        }).toList();

        // Calculate totals
        final totalTransactions = filteredTransactions.length;
        final totalRevenue = filteredTransactions.fold<double>(
          0,
          (sum, transaction) => sum + transaction.total,
        );
        final totalAdminFee = filteredTransactions.fold<double>(
          0,
          (sum, transaction) => sum + transaction.biayaTambahan,
        );

        return Row(
          children: [
            const SizedBox(width: 12),
            Expanded(
              child: _buildSummaryCard(
                icon: Icons.attach_money,
                title: 'Total Transaksi : $totalTransactions',
                value: 'Rp ${_currencyFormatter.format(totalRevenue.toInt())}',
                subtitle:
                    'Pendapatan: Rp ${_currencyFormatter.format(totalAdminFee.toInt())}',
                color: Colors.green,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSummaryCard({
    required IconData icon,
    required String title,
    required String value,
    String? subtitle,
    required Color color,
  }) {
    return Card(
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(fontSize: 10, color: Colors.grey[600]),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDailyRevenueChart() {
    return StreamBuilder<List<TransactionModel>>(
      stream: _firebaseService.getTransactions(limit: 1000),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(16.0),
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }

        if (snapshot.hasError) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Text(
                'Error: ${snapshot.error}',
                style: const TextStyle(color: Colors.red),
              ),
            ),
          );
        }

        final transactions = snapshot.data ?? [];

        // Filter by date range
        final filteredTransactions = transactions.where((transaction) {
          final transactionDate = transaction.createdAt;
          return transactionDate.isAfter(
                _startDate.subtract(const Duration(seconds: 1)),
              ) &&
              transactionDate.isBefore(
                _endDate.add(const Duration(seconds: 1)),
              );
        }).toList();

        // Group by date and calculate daily revenue & admin fee
        final Map<String, double> dailyRevenue = {};
        final Map<String, double> dailyAdminFee = {};
        for (final transaction in filteredTransactions) {
          final dateKey = DateFormat(
            'yyyy-MM-dd',
          ).format(transaction.createdAt);
          dailyRevenue[dateKey] =
              (dailyRevenue[dateKey] ?? 0) + transaction.total;
          dailyAdminFee[dateKey] =
              (dailyAdminFee[dateKey] ?? 0) + transaction.biayaTambahan;
        }

        // Prepare chart data
        final List<FlSpot> revenueSpots = [];
        final List<FlSpot> adminFeeSpots = [];
        final List<String> dates = [];

        DateTime currentDate = _startDate;
        int index = 0;
        while (currentDate.isBefore(_endDate.add(const Duration(days: 1)))) {
          final dateKey = DateFormat('yyyy-MM-dd').format(currentDate);
          final revenue = dailyRevenue[dateKey] ?? 0;
          final adminFee = dailyAdminFee[dateKey] ?? 0;
          revenueSpots.add(FlSpot(index.toDouble(), revenue));
          adminFeeSpots.add(FlSpot(index.toDouble(), adminFee));
          dates.add(DateFormat('dd/MM').format(currentDate));
          currentDate = currentDate.add(const Duration(days: 1));
          index++;
        }

        // Find max value for Y-axis (from both datasets)
        final maxRevenue = revenueSpots.isNotEmpty
            ? revenueSpots.map((spot) => spot.y).reduce((a, b) => a > b ? a : b)
            : 0;
        final maxAdminFee = adminFeeSpots.isNotEmpty
            ? adminFeeSpots
                  .map((spot) => spot.y)
                  .reduce((a, b) => a > b ? a : b)
            : 0;
        final maxValue = maxRevenue > maxAdminFee ? maxRevenue : maxAdminFee;

        return Card(
          elevation: 3,
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Grafik Pendapatan Harian',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                // Legend
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 16,
                          height: 3,
                          decoration: BoxDecoration(
                            color: Colors.green,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Text(
                          'Total Transaksi',
                          style: TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                    const SizedBox(width: 16),
                    Row(
                      children: [
                        Container(
                          width: 16,
                          height: 3,
                          decoration: BoxDecoration(
                            color: Colors.blue,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Text(
                          'Pendapatan',
                          style: TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 200,
                  child: revenueSpots.isEmpty
                      ? Center(
                          child: Text(
                            'Belum ada data transaksi',
                            style: TextStyle(color: Colors.grey[600]),
                          ),
                        )
                      : LineChart(
                          LineChartData(
                            gridData: FlGridData(
                              show: true,
                              drawVerticalLine: false,
                              horizontalInterval: maxRevenue > 0
                                  ? maxRevenue / 4
                                  : 1000,
                              getDrawingHorizontalLine: (value) {
                                return FlLine(
                                  color: Colors.grey[300]!,
                                  strokeWidth: 1,
                                );
                              },
                            ),
                            titlesData: FlTitlesData(
                              show: true,
                              bottomTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: 30,
                                  interval: 1,
                                  getTitlesWidget: (value, meta) {
                                    if (value.toInt() >= 0 &&
                                        value.toInt() < dates.length) {
                                      return Padding(
                                        padding: const EdgeInsets.only(
                                          top: 8.0,
                                        ),
                                        child: Text(
                                          dates[value.toInt()],
                                          style: TextStyle(
                                            color: Colors.grey[600],
                                            fontSize: 10,
                                          ),
                                        ),
                                      );
                                    }
                                    return const Text('');
                                  },
                                ),
                              ),
                              leftTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: 50,
                                  interval: maxValue > 0 ? maxValue / 4 : 1000,
                                  getTitlesWidget: (value, meta) {
                                    return Text(
                                      '${(value / 1000).toStringAsFixed(0)}k',
                                      style: TextStyle(
                                        color: Colors.grey[600],
                                        fontSize: 10,
                                      ),
                                    );
                                  },
                                ),
                              ),
                              topTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              rightTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                            ),
                            borderData: FlBorderData(
                              show: true,
                              border: Border(
                                bottom: BorderSide(
                                  color: Colors.grey[300]!,
                                  width: 1,
                                ),
                                left: BorderSide(
                                  color: Colors.grey[300]!,
                                  width: 1,
                                ),
                              ),
                            ),
                            minX: 0,
                            maxX: (revenueSpots.length - 1).toDouble(),
                            minY: 0,
                            maxY: maxValue > 0 ? maxValue * 1.1 : 100,
                            lineBarsData: [
                              // Total Transaksi Line
                              LineChartBarData(
                                spots: revenueSpots,
                                isCurved: true,
                                color: Colors.green,
                                barWidth: 3,
                                isStrokeCapRound: true,
                                dotData: FlDotData(
                                  show: true,
                                  getDotPainter:
                                      (spot, percent, barData, index) {
                                        return FlDotCirclePainter(
                                          radius: 4,
                                          color: Colors.green,
                                          strokeWidth: 2,
                                          strokeColor: Colors.white,
                                        );
                                      },
                                ),
                                belowBarData: BarAreaData(
                                  show: true,
                                  color: Colors.green.withOpacity(0.1),
                                ),
                              ),
                              // Pendapatan (Biaya Admin) Line
                              LineChartBarData(
                                spots: adminFeeSpots,
                                isCurved: true,
                                color: Colors.blue,
                                barWidth: 3,
                                isStrokeCapRound: true,
                                dotData: FlDotData(
                                  show: true,
                                  getDotPainter:
                                      (spot, percent, barData, index) {
                                        return FlDotCirclePainter(
                                          radius: 4,
                                          color: Colors.blue,
                                          strokeWidth: 2,
                                          strokeColor: Colors.white,
                                        );
                                      },
                                ),
                                belowBarData: BarAreaData(
                                  show: true,
                                  color: Colors.blue.withOpacity(0.1),
                                ),
                              ),
                            ],
                            lineTouchData: LineTouchData(
                              touchTooltipData: LineTouchTooltipData(
                                getTooltipItems: (touchedSpots) {
                                  return touchedSpots.map((spot) {
                                    final dateStr = dates[spot.x.toInt()];
                                    final value = spot.y;
                                    final label = spot.barIndex == 0
                                        ? 'Total'
                                        : 'Pendapatan';
                                    return LineTooltipItem(
                                      '$label\n$dateStr\nRp ${_currencyFormatter.format(value.toInt())}',
                                      const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    );
                                  }).toList();
                                },
                              ),
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTransactionList() {
    return StreamBuilder<List<TransactionModel>>(
      stream: _firebaseService.getTransactions(limit: 1000),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(32.0),
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }

        if (snapshot.hasError) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Text(
                'Error: ${snapshot.error}',
                style: const TextStyle(color: Colors.red),
              ),
            ),
          );
        }

        final transactions = snapshot.data ?? [];

        // Filter by date range
        final filteredTransactions = transactions.where((transaction) {
          final transactionDate = transaction.createdAt;
          return transactionDate.isAfter(
                _startDate.subtract(const Duration(seconds: 1)),
              ) &&
              transactionDate.isBefore(
                _endDate.add(const Duration(seconds: 1)),
              );
        }).toList();

        if (filteredTransactions.isEmpty) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(32.0),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.receipt_long, size: 64, color: Colors.grey[300]),
                    const SizedBox(height: 16),
                    const Text(
                      'Belum ada transaksi pada periode ini',
                      style: TextStyle(fontSize: 16, color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return Card(
          elevation: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Text(
                  'Detail Transaksi (${filteredTransactions.length})',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const Divider(height: 1),
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: filteredTransactions.length,
                separatorBuilder: (context, index) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final transaction = filteredTransactions[index];
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16.0,
                      vertical: 8.0,
                    ),
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.green.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.receipt, color: Colors.green),
                    ),
                    title: Text(
                      'Rp ${_currencyFormatter.format(transaction.total.toInt())}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 4),
                        Text(
                          DateFormat(
                            'dd MMM yyyy, HH:mm',
                          ).format(transaction.createdAt),
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                        if (transaction.biayaTambahan > 0)
                          Text(
                            'Biaya Admin: Rp ${_currencyFormatter.format(transaction.biayaTambahan.toInt())}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                      ],
                    ),
                    trailing: transaction.imageUrl != null
                        ? const Icon(Icons.image, color: Colors.blue)
                        : null,
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showDateRangePicker() async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange:
          _selectedDateRange ?? DateTimeRange(start: _startDate, end: _endDate),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: Theme.of(context).colorScheme.primary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedDateRange = picked;
        _startDate = DateTime(
          picked.start.year,
          picked.start.month,
          picked.start.day,
        );
        _endDate = DateTime(
          picked.end.year,
          picked.end.month,
          picked.end.day,
          23,
          59,
          59,
        );
      });
    }
  }
}
