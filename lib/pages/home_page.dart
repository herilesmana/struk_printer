import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:http/http.dart' as http;
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import '../models/store_settings_model.dart';
import '../models/transaction_model.dart';
import '../services/store_settings_service.dart';
import '../services/firebase_service.dart';
import '../services/auth_service.dart';
import '../services/thermal_printer_service.dart';
import '../widgets/modern_app_bar.dart';
import 'edit_store_settings_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _settingsService = StoreSettingsService();
  final _firebaseService = FirebaseService();
  final _authService = AuthService();
  final _currencyFormatter = NumberFormat('#,##0', 'id_ID');
  final _thermalPrinterService = ThermalPrinterService();

  StoreSettings? _storeSettings;
  bool _isLoading = true;
  BluetoothDevice? _selectedThermalPrinter;

  // Date filter
  DateTimeRange? _selectedDateRange;
  late DateTime _startDate;
  late DateTime _endDate;

  @override
  void initState() {
    super.initState();
    // Set default to today only
    final now = DateTime.now();
    _startDate = DateTime(now.year, now.month, now.day);
    _endDate = DateTime(now.year, now.month, now.day, 23, 59, 59);
    _loadStoreSettings();
  }

  @override
  void dispose() {
    _thermalPrinterService.dispose();
    super.dispose();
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
        title: 'Dashboard',
        subtitle: _storeSettings?.namaToko ?? 'Memuat...',
        actions: [
          ModernAppBarAction(
            icon: Icons.refresh,
            onPressed: _loadStoreSettings,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _storeSettings == null
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 64, color: Colors.grey),
                  const SizedBox(height: 16),
                  const Text(
                    'Tidak ada data toko',
                    style: TextStyle(fontSize: 18, color: Colors.grey),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: _loadStoreSettings,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Coba Lagi'),
                  ),
                ],
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadStoreSettings,
              child: ListView(
                padding: const EdgeInsets.all(16.0),
                children: [
                  // Store Info Card (Compact)
                  _buildStoreInfoCard(),
                  const SizedBox(height: 16),

                  // Transaction List Card
                  _buildTransactionListCard(),
                ],
              ),
            ),
    );
  }

  // Store Info Card - Compact version with edit button inside
  Widget _buildStoreInfoCard() {
    return Card(
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.store,
                    color: Theme.of(context).colorScheme.primary,
                    size: 32,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _storeSettings!.namaToko,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _authService.getUserEmail() ?? '',
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () async {
                    final result = await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => EditStoreSettingsPage(
                          storeSettings: _storeSettings!,
                        ),
                      ),
                    );
                    if (result == true) {
                      _loadStoreSettings();
                    }
                  },
                  icon: const Icon(Icons.edit),
                  tooltip: 'Edit Informasi Toko',
                  color: Theme.of(context).colorScheme.primary,
                ),
              ],
            ),
            const Divider(height: 24),
            _buildCompactInfoRow(Icons.phone, _storeSettings!.nomorHp),
            const SizedBox(height: 8),
            _buildCompactInfoRow(Icons.location_on, _storeSettings!.alamatToko),
            const SizedBox(height: 8),
            _buildCompactInfoRow(
              Icons.attach_money,
              'Biaya Admin: Rp ${_currencyFormatter.format(_storeSettings!.defaultBiayaTambahan.toInt())}',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactInfoRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey[600]),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 14, color: Colors.grey[800]),
          ),
        ),
      ],
    );
  }

  // Transaction List Card with date filter
  Widget _buildTransactionListCard() {
    return Card(
      elevation: 3,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with date filter
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Riwayat Transaksi',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _showDateRangePicker,
                  icon: const Icon(Icons.calendar_today, size: 16),
                  label: Text(
                    _selectedDateRange == null
                        ? 'Filter Tanggal'
                        : '${DateFormat('dd/MM').format(_startDate)} - ${DateFormat('dd/MM').format(_endDate)}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Transaction list
          _buildTransactionList(),
        ],
      ),
    );
  }

  Widget _buildTransactionList() {
    return StreamBuilder<List<TransactionModel>>(
      stream: _firebaseService.getTransactions(limit: 50),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(32.0),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.all(32.0),
            child: Center(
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
          return Padding(
            padding: const EdgeInsets.all(32.0),
            child: Center(
              child: Column(
                children: [
                  Icon(Icons.receipt_long, size: 64, color: Colors.grey[300]),
                  const SizedBox(height: 16),
                  const Text(
                    'Belum ada transaksi',
                    style: TextStyle(fontSize: 16, color: Colors.grey),
                  ),
                ],
              ),
            ),
          );
        }

        return ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: filteredTransactions.length,
          separatorBuilder: (context, index) => const Divider(height: 1),
          itemBuilder: (context, index) {
            final transaction = filteredTransactions[index];
            return _buildTransactionItem(transaction);
          },
        );
      },
    );
  }

  Widget _buildTransactionItem(TransactionModel transaction) {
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
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 4),
          Text(
            DateFormat('dd MMM yyyy, HH:mm').format(transaction.createdAt),
            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
          ),
          if (transaction.imageUrl != null)
            Row(
              children: [
                Icon(Icons.image, size: 12, color: Colors.grey[600]),
                const SizedBox(width: 4),
                Text(
                  'Dengan gambar',
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
              ],
            ),
        ],
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () {
        _showTransactionDetail(transaction);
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

  void _showTransactionDetail(TransactionModel transaction) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.7,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) {
            return Container(
              padding: const EdgeInsets.all(16.0),
              child: ListView(
                controller: scrollController,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Detail Transaksi',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),

                  // Transaction Image
                  if (transaction.imageUrl != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.network(
                        transaction.imageUrl!,
                        height: 200,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            height: 200,
                            color: Colors.grey[200],
                            child: const Center(
                              child: Icon(
                                Icons.broken_image,
                                size: 64,
                                color: Colors.grey,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],

                  _buildDetailRow(
                    'No. Transaksi',
                    '#${transaction.transactionNumber.toString()}',
                  ),
                  const Divider(),
                  _buildDetailRow(
                    'Tanggal',
                    DateFormat(
                      'dd MMM yyyy, HH:mm',
                    ).format(transaction.createdAt),
                  ),
                  const Divider(),
                  _buildDetailRow(
                    'Jumlah Transaksi',
                    'Rp ${_currencyFormatter.format(transaction.jumlahTransaksi.toInt())}',
                  ),
                  const Divider(),
                  _buildDetailRow(
                    'Biaya Admin',
                    'Rp ${_currencyFormatter.format(transaction.biayaTambahan.toInt())}',
                  ),
                  const Divider(),
                  _buildDetailRow(
                    'Total',
                    'Rp ${_currencyFormatter.format(transaction.total.toInt())}',
                    isTotal: true,
                  ),
                  const Divider(),
                  const SizedBox(height: 16),
                  Text(
                    'Pesan:',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    transaction.pesanTerimakasih,
                    style: const TextStyle(
                      fontSize: 14,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                  const SizedBox(height: 24),
                  // Print Button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _reprintTransaction(transaction);
                      },
                      icon: const Icon(Icons.print),
                      label: const Text('Cetak Ulang Struk'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // Choose reprint method: PDF or Thermal
  Future<void> _reprintTransaction(TransactionModel transaction) async {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Pilih Metode Cetak'),
          content: const Text('Pilih metode pencetakan yang ingin digunakan:'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _reprintTransactionPDF(transaction);
              },
              child: const Text('PDF (Standard)'),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                // If printer not selected, show selection dialog first
                if (_selectedThermalPrinter == null) {
                  final printer = await _selectThermalPrinter();
                  if (printer == null) return; // User cancelled
                }
                // Print with selected printer
                await _reprintTransactionThermal(transaction);
              },
              child: const Text('Thermal Printer'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
          ],
        );
      },
    );
  }

  // Select thermal printer
  Future<BluetoothDevice?> _selectThermalPrinter() async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    final printers = await _thermalPrinterService.getAvailablePrinters();

    if (mounted) Navigator.pop(context);

    if (printers.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Tidak ada printer thermal ditemukan. Pastikan Bluetooth aktif dan printer sudah dipasangkan.',
            ),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 4),
          ),
        );
      }
      return null;
    }

    if (mounted) {
      final selectedPrinter = await showDialog<BluetoothDevice>(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: const Text('Pilih Printer Thermal'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: printers.map((printer) {
                  return ListTile(
                    title: Text(printer.name ?? 'Unknown'),
                    subtitle: Text(printer.address),
                    leading: const Icon(Icons.print),
                    onTap: () {
                      Navigator.pop(context, printer);
                    },
                  );
                }).toList(),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Batal'),
              ),
            ],
          );
        },
      );

      if (selectedPrinter != null) {
        setState(() {
          _selectedThermalPrinter = selectedPrinter;
          _thermalPrinterService.selectPrinter(selectedPrinter);
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Printer dipilih: ${selectedPrinter.name}'),
              backgroundColor: Colors.green,
            ),
          );
        }
        return selectedPrinter;
      }
    }
    return null;
  }

  // Reprint transaction with thermal printer
  Future<void> _reprintTransactionThermal(TransactionModel transaction) async {
    try {
      // Check if printer selected
      if (_selectedThermalPrinter == null) {
        throw Exception('Printer tidak dipilih');
      }

      // Show loading
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      // Download image if available
      Uint8List? imageBytes;
      if (transaction.imageUrl != null) {
        try {
          final response = await http.get(Uri.parse(transaction.imageUrl!));
          if (response.statusCode == 200) {
            imageBytes = response.bodyBytes;
          }
        } catch (e) {
          print('Error downloading image: $e');
        }
      }

      // Print to thermal printer
      final printSuccess = await _thermalPrinterService.printReceipt(
        transactionNumber: transaction.transactionNumber.toString(),
        namaToko: transaction.namaToko,
        nomorHp: transaction.nomorHp,
        alamatToko: transaction.alamatToko,
        jumlahTransaksi: transaction.jumlahTransaksi.toInt(),
        biayaTambahan: transaction.biayaTambahan.toInt(),
        pesanTerimakasih: transaction.pesanTerimakasih,
        imageBytes: imageBytes,
      );

      // Close loading
      if (mounted) Navigator.of(context).pop();

      if (!printSuccess) {
        throw Exception('Gagal mencetak ke thermal printer');
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Struk berhasil dicetak ulang ke thermal printer!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      // Close loading if error
      if (mounted) Navigator.of(context).pop();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mencetak: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // Reprint transaction with PDF (original method)
  Future<void> _reprintTransactionPDF(TransactionModel transaction) async {
    try {
      // Show loading
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      // Generate PDF
      final pdf = await _generatePDFFromTransaction(transaction);

      // Close loading
      if (mounted) Navigator.of(context).pop();

      // Print PDF
      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => pdf.save(),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Struk berhasil dicetak ulang!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      // Close loading if error
      if (mounted) Navigator.of(context).pop();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mencetak: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // Generate PDF from existing transaction
  Future<pw.Document> _generatePDFFromTransaction(
    TransactionModel transaction,
  ) async {
    final pdf = pw.Document();

    // Download image if available
    pw.ImageProvider? imageProvider;
    if (transaction.imageUrl != null) {
      try {
        final response = await http.get(Uri.parse(transaction.imageUrl!));
        if (response.statusCode == 200) {
          imageProvider = pw.MemoryImage(response.bodyBytes);
        }
      } catch (e) {
        print('Error downloading image: $e');
      }
    }

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              // HEADER - Info Toko
              pw.Text(
                (_storeSettings?.namaToko ?? 'NAMA TOKO').toUpperCase(),
                style: pw.TextStyle(
                  fontSize: 20,
                  fontWeight: pw.FontWeight.bold,
                ),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 8),
              pw.Text(
                _storeSettings?.alamatToko ?? 'Alamat Toko',
                style: const pw.TextStyle(fontSize: 10),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                'Telp: ${_storeSettings?.nomorHp ?? '-'}',
                style: const pw.TextStyle(fontSize: 10),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 8),
              pw.Divider(),
              pw.SizedBox(height: 8),

              // DATE/TIME & TRANSACTION NUMBER
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(horizontal: 5),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      DateFormat(
                        'dd/MM/yyyy HH:mm',
                      ).format(transaction.createdAt),
                      style: const pw.TextStyle(fontSize: 10),
                    ),
                    pw.Text(
                      '#${transaction.transactionNumber.toString()}',
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 8),
              pw.Divider(),
              pw.SizedBox(height: 8),

              // FOTO/GAMBAR STRUK
              if (imageProvider != null) ...[
                pw.Image(imageProvider, width: 200),
                pw.SizedBox(height: 12),
              ],

              // Detail Transaksi
              pw.Divider(),
              pw.SizedBox(height: 8),
              _buildPdfRow(
                'Jumlah Transaksi',
                'Rp ${_currencyFormatter.format(transaction.jumlahTransaksi.toInt())}',
              ),
              _buildPdfRow(
                'Biaya Admin',
                'Rp ${_currencyFormatter.format(transaction.biayaTambahan.toInt())}',
              ),
              pw.SizedBox(height: 4),
              pw.Divider(),
              pw.SizedBox(height: 4),
              _buildPdfRow(
                'TOTAL',
                'Rp ${_currencyFormatter.format(transaction.total.toInt())}',
                isBold: true,
              ),
              pw.SizedBox(height: 8),
              pw.Divider(),

              // FOOTER - Pesan Terima Kasih
              pw.SizedBox(height: 12),
              pw.Text(
                transaction.pesanTerimakasih,
                style: pw.TextStyle(
                  fontSize: 12,
                  fontStyle: pw.FontStyle.italic,
                ),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 8),
              pw.Text(
                transaction.createdAt.toString().substring(0, 19),
                style: const pw.TextStyle(fontSize: 8),
                textAlign: pw.TextAlign.center,
              ),
            ],
          );
        },
      ),
    );

    return pdf;
  }

  pw.Widget _buildPdfRow(String label, String value, {bool isBold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2, horizontal: 5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: isBold ? 14 : 12,
              fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: isBold ? 14 : 12,
              fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, {bool isTotal = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: isTotal ? 16 : 14,
              fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
              color: Colors.grey[700],
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: isTotal ? 18 : 14,
              fontWeight: isTotal ? FontWeight.bold : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
