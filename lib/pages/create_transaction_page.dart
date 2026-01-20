import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:crop_your_image/crop_your_image.dart';
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import '../services/firebase_service.dart';
import '../services/store_settings_service.dart';
import '../services/thermal_printer_service.dart';
import '../widgets/modern_app_bar.dart';

class CreateTransactionPage extends StatefulWidget {
  final String? initialImagePath;

  const CreateTransactionPage({super.key, this.initialImagePath});

  @override
  State<CreateTransactionPage> createState() => _CreateTransactionPageState();
}

class _CreateTransactionPageState extends State<CreateTransactionPage> {
  final _formKey = GlobalKey<FormState>();
  final _currencyFormatter = NumberFormat('#,##0', 'id_ID');
  final _firebaseService = FirebaseService();
  final _settingsService = StoreSettingsService();
  final _thermalPrinterService = ThermalPrinterService();

  // Transaction number
  int _currentTransactionNumber = 0;

  // Header - Detail Toko
  final _namaTokoController = TextEditingController();
  final _nomorHpController = TextEditingController();
  final _alamatTokoController = TextEditingController();

  // Select Image
  File? _selectedImage;
  XFile? _selectedImageXFile; // Untuk web
  Uint8List? _selectedImageBytes; // Untuk web - menyimpan bytes
  final ImagePicker _picker = ImagePicker();

  // Detail Transaksi
  final _jumlahTransaksiController = TextEditingController();
  final _biayaTransaksiController = TextEditingController();

  // Footer
  final _pesanTerimakasihController = TextEditingController();

  // Loading state
  bool _isSaving = false;

  // Thermal Printer
  BluetoothDevice? _selectedThermalPrinter;

  @override
  void initState() {
    super.initState();
    _loadStoreSettings();

    // Load shared image if provided
    if (widget.initialImagePath != null) {
      _loadSharedImage(widget.initialImagePath!);
    }
  }

  @override
  void dispose() {
    _namaTokoController.dispose();
    _nomorHpController.dispose();
    _alamatTokoController.dispose();
    _jumlahTransaksiController.dispose();
    _biayaTransaksiController.dispose();
    _pesanTerimakasihController.dispose();
    _thermalPrinterService.dispose();
    super.dispose();
  }

  // Load store settings dan auto-fill
  Future<void> _loadStoreSettings() async {
    final settings = await _settingsService.getSettings();
    if (settings != null) {
      setState(() {
        // Auto-fill detail toko
        _namaTokoController.text = settings.namaToko;
        _nomorHpController.text = settings.nomorHp;
        _alamatTokoController.text = settings.alamatToko;
        _pesanTerimakasihController.text = settings.footerMessage;
        // Auto-fill biaya tambahan default
        if (settings.defaultBiayaTambahan > 0) {
          _biayaTransaksiController.text = _currencyFormatter.format(
            settings.defaultBiayaTambahan.toInt(),
          );
        }
      });
    }
  }

  // Load shared image dari external share
  Future<void> _loadSharedImage(String imagePath) async {
    try {
      Uint8List? imageBytes;

      // Check if it's a content URI (Android)
      if (imagePath.startsWith('content://')) {
        // Use platform channel to read content URI bytes
        imageBytes = await _readContentUri(imagePath);
      } else if (imagePath.startsWith('file://')) {
        // Remove file:// prefix and read as regular file
        final filePath = imagePath.replaceFirst('file://', '');
        final imageFile = File(filePath);
        if (await imageFile.exists()) {
          imageBytes = await imageFile.readAsBytes();
        }
      } else {
        // It's a regular file path
        final imageFile = File(imagePath);
        if (await imageFile.exists()) {
          imageBytes = await imageFile.readAsBytes();
        }
      }

      if (imageBytes != null && mounted) {
        // Show crop dialog for shared image
        final croppedBytes = await _showCropDialog(imageBytes);

        if (croppedBytes != null) {
          setState(() {
            if (kIsWeb) {
              _selectedImageBytes = croppedBytes;
            } else {
              _saveCroppedImageNative(croppedBytes);
            }
          });
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal membaca gambar yang dibagikan')),
        );
      }
    } catch (e) {
      print('Error loading shared image: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat gambar yang dibagikan: $e')),
        );
      }
    }
  }

  // Read content URI bytes via platform channel
  Future<Uint8List?> _readContentUri(String uri) async {
    try {
      const platform = MethodChannel('com.akademicoding.struk_printer/share');
      final result = await platform.invokeMethod('readContentUri', {
        'uri': uri,
      });
      if (result is Uint8List) {
        return result;
      } else if (result is List) {
        return Uint8List.fromList(List<int>.from(result));
      }
      return null;
    } catch (e) {
      print('Error reading content URI via platform channel: $e');
      return null;
    }
  }

  double get _totalTransaksi {
    final jumlah = _parseAmount(_jumlahTransaksiController.text);
    final biaya = _parseAmount(_biayaTransaksiController.text);
    return jumlah + biaya;
  }

  double _parseAmount(String text) {
    if (text.isEmpty) return 0;
    // Remove dots (thousand separator) and parse
    final cleaned = text.replaceAll('.', '');
    return double.tryParse(cleaned) ?? 0;
  }

  Future<int> _getNextTransactionNumber() async {
    final storeId = await _settingsService.getLocalStoreId();
    if (storeId == null) return 0;

    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final docRef = FirebaseFirestore.instance
        .collection('stores')
        .doc(storeId)
        .collection('transaction_counters')
        .doc(today);

    try {
      return await FirebaseFirestore.instance.runTransaction<int>((
        transaction,
      ) async {
        final snapshot = await transaction.get(docRef);
        final newCount =
            (snapshot.exists ? (snapshot.data()?['count'] ?? 0) : 0) + 1;

        transaction.set(docRef, {
          'count': newCount,
          'date': today,
          'lastUpdated': FieldValue.serverTimestamp(),
        });

        return newCount;
      });
    } catch (e) {
      print('Error getting transaction number: $e');
      return 0;
    }
  }

  String _formatCurrency(double amount) {
    return _currencyFormatter.format(amount);
  }

  Future<void> _pilihGambar(ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(source: source);
      if (image != null) {
        // Show crop dialog
        final imageBytes = await image.readAsBytes();
        if (mounted) {
          final croppedBytes = await _showCropDialog(imageBytes);

          if (croppedBytes != null) {
            setState(() {
              if (kIsWeb) {
                // For web, store bytes directly
                _selectedImageBytes = croppedBytes;
                _selectedImageXFile = image;
                _selectedImage = null;
              } else {
                // For native, save to temp file
                _saveCroppedImageNative(croppedBytes);
              }
            });
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal memilih gambar: $e')));
      }
    }
  }

  Future<void> _saveCroppedImageNative(Uint8List croppedBytes) async {
    try {
      final tempDir = Directory.systemTemp;
      final tempFile = File(
        '${tempDir.path}/cropped_${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      await tempFile.writeAsBytes(croppedBytes);
      setState(() {
        _selectedImage = tempFile;
        _selectedImageXFile = null;
        _selectedImageBytes = null;
      });
    } catch (e) {
      print('Error saving cropped image: $e');
    }
  }

  Future<Uint8List?> _showCropDialog(Uint8List imageBytes) async {
    return await showDialog<Uint8List>(
      context: context,
      builder: (context) => _CropImageDialog(imageBytes: imageBytes),
    );
  }

  Future<void> _recropImage() async {
    try {
      Uint8List? imageBytes;

      if (kIsWeb && _selectedImageBytes != null) {
        imageBytes = _selectedImageBytes;
      } else if (_selectedImage != null) {
        imageBytes = await _selectedImage!.readAsBytes();
      }

      if (imageBytes != null && mounted) {
        final croppedBytes = await _showCropDialog(imageBytes);

        if (croppedBytes != null) {
          setState(() {
            if (kIsWeb) {
              _selectedImageBytes = croppedBytes;
            } else {
              _saveCroppedImageNative(croppedBytes);
            }
          });
        }
      }
    } catch (e) {
      print('Error recropping image: $e');
    }
  }

  void _tampilkanPilihanGambar() {
    // Di web, langsung buka file picker
    if (kIsWeb) {
      _pilihGambar(ImageSource.gallery);
      return;
    }

    // Di mobile, tampilkan pilihan
    showModalBottomSheet(
      context: context,
      builder: (BuildContext context) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.photo_camera),
                title: const Text('Kamera'),
                onTap: () {
                  Navigator.pop(context);
                  _pilihGambar(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library),
                title: const Text('Galeri'),
                onTap: () {
                  Navigator.pop(context);
                  _pilihGambar(ImageSource.gallery);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  // Show thermal printer selection dialog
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

  // Choose print method: PDF or Thermal
  Future<void> _choosePrintMethod() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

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
                _printStrukPDF();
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
                await _printStrukThermal();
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

  // Print using thermal printer
  Future<void> _printStrukThermal() async {
    setState(() {
      _isSaving = true;
    });

    try {
      // Check if printer selected
      if (_selectedThermalPrinter == null) {
        throw Exception('Printer tidak dipilih');
      }

      // Get transaction number
      _currentTransactionNumber = await _getNextTransactionNumber();

      // Parse amounts
      final jumlahTransaksi = _parseAmount(
        _jumlahTransaksiController.text,
      ).toInt();
      final biayaTambahan = _parseAmount(
        _biayaTransaksiController.text,
      ).toInt();

      // Get image bytes
      Uint8List? imageBytes;
      if (_selectedImageBytes != null) {
        imageBytes = _selectedImageBytes;
      } else if (_selectedImage != null) {
        imageBytes = await _selectedImage!.readAsBytes();
      }

      // Save to Firebase
      final transactionId = await _firebaseService.saveTransaction(
        transactionNumber: _currentTransactionNumber,
        namaToko: _namaTokoController.text,
        nomorHp: _nomorHpController.text,
        alamatToko: _alamatTokoController.text,
        jumlahTransaksi: jumlahTransaksi.toDouble(),
        biayaTambahan: biayaTambahan.toDouble(),
        pesanTerimakasih: _pesanTerimakasihController.text,
        imageBytes: imageBytes,
      );

      if (transactionId == null) {
        throw Exception('Gagal menyimpan transaksi');
      }

      // Print to thermal printer
      final printSuccess = await _thermalPrinterService.printReceipt(
        transactionNumber: _currentTransactionNumber.toString(),
        namaToko: _namaTokoController.text,
        nomorHp: _nomorHpController.text,
        alamatToko: _alamatTokoController.text,
        jumlahTransaksi: jumlahTransaksi,
        biayaTambahan: biayaTambahan,
        pesanTerimakasih: _pesanTerimakasihController.text,
        imageBytes: imageBytes,
      );

      if (!printSuccess) {
        throw Exception('Gagal mencetak ke thermal printer');
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Transaksi berhasil disimpan dan dicetak ke thermal printer!',
            ),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );

        if (widget.initialImagePath != null) {
          await Future.delayed(const Duration(seconds: 1));
          if (mounted) {
            Navigator.of(context).pop();
          }
        } else {
          _resetForm();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  // Original PDF print function (renamed)
  Future<void> _printStrukPDF() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      // Get transaction number
      _currentTransactionNumber = await _getNextTransactionNumber();
      print(
        'Transaction number for new transaction: $_currentTransactionNumber',
      );

      // Parse amounts
      final jumlahTransaksi = _parseAmount(
        _jumlahTransaksiController.text,
      ).toDouble();
      final biayaTambahan = _parseAmount(
        _biayaTransaksiController.text,
      ).toDouble();

      // Get image bytes untuk upload ke Firebase
      Uint8List? imageBytes;
      if (_selectedImageBytes != null) {
        imageBytes = _selectedImageBytes;
        print('Using _selectedImageBytes: ${imageBytes!.length} bytes');
      } else if (_selectedImage != null) {
        imageBytes = await _selectedImage!.readAsBytes();
        print('Read from _selectedImage file: ${imageBytes.length} bytes');
      } else {
        print('No image selected');
      }

      // Save ke Firebase dulu
      final transactionId = await _firebaseService.saveTransaction(
        transactionNumber: _currentTransactionNumber,
        namaToko: _namaTokoController.text,
        nomorHp: _nomorHpController.text,
        alamatToko: _alamatTokoController.text,
        jumlahTransaksi: jumlahTransaksi,
        biayaTambahan: biayaTambahan,
        pesanTerimakasih: _pesanTerimakasihController.text,
        imageBytes: imageBytes,
      );

      if (transactionId == null) {
        throw Exception('Gagal menyimpan transaksi');
      }

      print(
        'Generating PDF with transaction number: $_currentTransactionNumber',
      );

      // Generate PDF setelah berhasil save
      final pdf = await _generatePDF();

      // Print atau preview PDF
      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => pdf.save(),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Transaksi berhasil disimpan dan struk dicetak!'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );

        // Jika dibuka dari shared image (initialImagePath ada), pop kembali
        if (widget.initialImagePath != null) {
          // Tunggu sebentar agar snackbar terlihat
          await Future.delayed(const Duration(seconds: 1));
          if (mounted) {
            Navigator.of(context).pop();
          }
        } else {
          // Reset form setelah berhasil jika bukan dari shared image
          _resetForm();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  // Reset form setelah submit
  void _resetForm() {
    // Hanya reset jumlah transaksi dan gambar
    _jumlahTransaksiController.clear();
    setState(() {
      _selectedImage = null;
      _selectedImageXFile = null;
      _selectedImageBytes = null;
    });

    // Reload store settings untuk data toko dan biaya tambahan
    _loadStoreSettings();
  }

  Future<pw.Document> _generatePDF() async {
    final pdf = pw.Document();

    // Load image jika ada
    pw.ImageProvider? pdfImage;
    if (_selectedImage != null ||
        _selectedImageXFile != null ||
        _selectedImageBytes != null) {
      try {
        Uint8List imageBytes;
        if (kIsWeb && _selectedImageBytes != null) {
          imageBytes = _selectedImageBytes!;
        } else if (_selectedImage != null) {
          imageBytes = await _selectedImage!.readAsBytes();
        } else {
          imageBytes = Uint8List(0);
        }

        if (imageBytes.isNotEmpty) {
          pdfImage = pw.MemoryImage(imageBytes);
        }
      } catch (e) {
        print('Error loading image: $e');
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
                _namaTokoController.text.isEmpty
                    ? 'NAMA TOKO'
                    : _namaTokoController.text.toUpperCase(),
                style: pw.TextStyle(
                  fontSize: 20,
                  fontWeight: pw.FontWeight.bold,
                ),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 8),
              pw.Text(
                _alamatTokoController.text.isEmpty
                    ? 'Alamat Toko'
                    : _alamatTokoController.text,
                style: const pw.TextStyle(fontSize: 10),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                _nomorHpController.text.isEmpty
                    ? 'Telp: -'
                    : 'Telp: ${_nomorHpController.text}',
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
                      DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now()),
                      style: const pw.TextStyle(fontSize: 10),
                    ),
                    pw.Text(
                      '#$_currentTransactionNumber',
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
              if (pdfImage != null) ...[
                pw.Image(pdfImage, width: 200),
                pw.SizedBox(height: 12),
              ],

              // Detail Transaksi
              if (_jumlahTransaksiController.text.isNotEmpty ||
                  _biayaTransaksiController.text.isNotEmpty) ...[
                pw.Divider(),
                pw.SizedBox(height: 8),
                if (_jumlahTransaksiController.text.isNotEmpty)
                  _buildPDFRow(
                    'Jumlah Transaksi',
                    'Rp ${_jumlahTransaksiController.text}',
                  ),
                if (_biayaTransaksiController.text.isNotEmpty)
                  _buildPDFRow(
                    'Biaya Admin',
                    'Rp ${_biayaTransaksiController.text}',
                  ),
                if (_totalTransaksi > 0) ...[
                  pw.SizedBox(height: 4),
                  pw.Divider(),
                  pw.SizedBox(height: 4),
                  _buildPDFRow(
                    'TOTAL',
                    'Rp ${_formatCurrency(_totalTransaksi)}',
                    isBold: true,
                  ),
                ],
                pw.SizedBox(height: 8),
                pw.Divider(),
              ],

              // FOOTER - Pesan Terima Kasih
              pw.SizedBox(height: 12),
              pw.Text(
                _pesanTerimakasihController.text.isEmpty
                    ? 'Terima kasih atas kunjungan Anda!'
                    : _pesanTerimakasihController.text,
                style: pw.TextStyle(
                  fontSize: 12,
                  fontStyle: pw.FontStyle.italic,
                ),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 8),
              pw.Text(
                DateTime.now().toString().substring(0, 19),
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

  pw.Widget _buildPDFRow(String label, String value, {bool isBold = false}) {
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

  // Build Preview Struk
  Widget _buildStrukPreview() {
    return Container(
      constraints: const BoxConstraints(maxWidth: 400),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.grey[300]!),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.3),
            spreadRadius: 2,
            blurRadius: 5,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          // HEADER - Info Toko
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16.0),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              border: Border(bottom: BorderSide(color: Colors.grey[300]!)),
            ),
            child: Column(
              children: [
                Text(
                  _namaTokoController.text.isEmpty
                      ? 'NAMA TOKO'
                      : _namaTokoController.text.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  _alamatTokoController.text.isEmpty
                      ? 'Alamat Toko'
                      : _alamatTokoController.text,
                  style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Text(
                  _nomorHpController.text.isEmpty
                      ? 'Telp: -'
                      : 'Telp: ${_nomorHpController.text}',
                  style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Container(height: 2, width: 100, color: Colors.grey[400]),
              ],
            ),
          ),

          // FOTO/GAMBAR STRUK - Di Tengah
          if (_selectedImage != null ||
              _selectedImageXFile != null ||
              _selectedImageBytes != null)
            Container(
              padding: const EdgeInsets.all(16.0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: kIsWeb && _selectedImageBytes != null
                    ? Image.memory(
                        _selectedImageBytes!,
                        width: double.infinity,
                        fit: BoxFit.contain,
                      )
                    : _selectedImage != null
                    ? Image.file(
                        _selectedImage!,
                        width: double.infinity,
                        fit: BoxFit.contain,
                      )
                    : const SizedBox(
                        height: 200,
                        child: Center(child: CircularProgressIndicator()),
                      ),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(16.0),
              child: Container(
                height: 150,
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.image_not_supported,
                        size: 48,
                        color: Colors.grey[400],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Tidak ada gambar',
                        style: TextStyle(color: Colors.grey[600]),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // Detail Transaksi
          if (_jumlahTransaksiController.text.isNotEmpty ||
              _biayaTransaksiController.text.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Column(
                children: [
                  const Divider(),
                  if (_jumlahTransaksiController.text.isNotEmpty)
                    _buildStrukRow(
                      'Jumlah Transaksi',
                      'Rp ${_jumlahTransaksiController.text}',
                    ),
                  if (_biayaTransaksiController.text.isNotEmpty)
                    _buildStrukRow(
                      'Biaya Admin',
                      'Rp ${_biayaTransaksiController.text}',
                    ),
                  if (_totalTransaksi > 0) ...[
                    const Divider(),
                    _buildStrukRow(
                      'TOTAL',
                      'Rp ${_formatCurrency(_totalTransaksi)}',
                      isBold: true,
                    ),
                  ],
                  const Divider(),
                ],
              ),
            ),

          // FOOTER - Pesan Terima Kasih
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16.0),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              border: Border(top: BorderSide(color: Colors.grey[300]!)),
            ),
            child: Column(
              children: [
                Container(height: 2, width: 100, color: Colors.grey[400]),
                const SizedBox(height: 12),
                Text(
                  _pesanTerimakasihController.text.isEmpty
                      ? 'Terima kasih atas kunjungan Anda!'
                      : _pesanTerimakasihController.text,
                  style: const TextStyle(
                    fontSize: 14,
                    fontStyle: FontStyle.italic,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  DateTime.now().toString().substring(0, 19),
                  style: TextStyle(fontSize: 10, color: Colors.grey[600]),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStrukRow(String label, String value, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: isBold ? 16 : 14,
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: isBold ? 16 : 14,
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: ModernAppBar(
        title: 'Buat Transaksi',
        subtitle: 'Buat struk transaksi baru',
        actions: [
          IconButton(
            icon: const Icon(Icons.bluetooth),
            tooltip: 'Pilih Printer Thermal',
            onPressed: _selectThermalPrinter,
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Form Input Section
            Container(
              color: Colors.grey[100],
              padding: const EdgeInsets.all(16.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // SECTION 1: Select Image (Receipt/Struk)
                    _buildImageSection(),
                    const SizedBox(height: 16),

                    // SECTION 2: Detail Transaksi
                    _buildDetailTransaksiSection(),
                  ],
                ),
              ),
            ),

            // Preview Struk Section
            Container(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  const Text(
                    'Preview Struk',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  _buildStrukPreview(),
                  const SizedBox(height: 24),

                  // Tombol Print
                  ElevatedButton.icon(
                    onPressed: _isSaving ? null : _choosePrintMethod,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(double.infinity, 50),
                    ),
                    icon: const Icon(Icons.print),
                    label: _isSaving
                        ? const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    Colors.white,
                                  ),
                                ),
                              ),
                              SizedBox(width: 12),
                              Text(
                                'Menyimpan...',
                                style: TextStyle(fontSize: 18),
                              ),
                            ],
                          )
                        : const Text(
                            'Print Struk',
                            style: TextStyle(fontSize: 18),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // SECTION 1: Select Image
  Widget _buildImageSection() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.image, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 8),
                const Text(
                  '1. Gambar Struk/Receipt',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const Divider(height: 24),
            if (_selectedImage != null ||
                _selectedImageXFile != null ||
                _selectedImageBytes != null)
              Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: kIsWeb && _selectedImageBytes != null
                        ? Image.memory(
                            _selectedImageBytes!,
                            height: 200,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          )
                        : _selectedImage != null
                        ? Image.file(
                            _selectedImage!,
                            height: 200,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          )
                        : const SizedBox(
                            height: 200,
                            child: Center(child: CircularProgressIndicator()),
                          ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            // Re-crop the image
                            await _recropImage();
                          },
                          icon: const Icon(Icons.crop),
                          label: const Text('Crop Ulang'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            setState(() {
                              _selectedImage = null;
                              _selectedImageXFile = null;
                              _selectedImageBytes = null;
                            });
                          },
                          icon: const Icon(Icons.delete),
                          label: const Text('Hapus'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              )
            else
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _tampilkanPilihanGambar,
                  icon: const Icon(Icons.add_photo_alternate),
                  label: const Text('Pilih Gambar Struk'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // SECTION 2: Detail Transaksi
  Widget _buildDetailTransaksiSection() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.receipt_long,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                const Text(
                  '2. Detail Transaksi',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const Divider(height: 24),
            TextFormField(
              controller: _jumlahTransaksiController,
              decoration: const InputDecoration(
                labelText: 'Jumlah Transaksi',
                hintText: 'Contoh: 100.000',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.payments),
                prefixText: 'Rp ',
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [ThousandsSeparatorInputFormatter()],
              onChanged: (value) {
                setState(() {}); // Update total
              },
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Jumlah transaksi harus diisi';
                }
                final amount = _parseAmount(value);
                if (amount <= 0) {
                  return 'Jumlah harus lebih dari 0';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _biayaTransaksiController,
              decoration: const InputDecoration(
                labelText: 'Biaya Admin',
                hintText: 'Contoh: 5.000 (opsional)',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.add_circle_outline),
                prefixText: 'Rp ',
                helperText: 'Biaya admin, ongkir, dll',
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [ThousandsSeparatorInputFormatter()],
              onChanged: (value) {
                setState(() {}); // Update total
              },
            ),
            const Divider(height: 24),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Total:',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    'Rp ${_formatCurrency(_totalTransaksi)}',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Custom Input Formatter untuk Thousand Separator
class ThousandsSeparatorInputFormatter extends TextInputFormatter {
  final NumberFormat _formatter = NumberFormat('#,##0', 'id_ID');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) {
      return newValue;
    }

    // Remove all non-digit characters
    String newText = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');

    if (newText.isEmpty) {
      return const TextEditingValue();
    }

    // Parse and format
    final number = int.tryParse(newText);
    if (number == null) {
      return oldValue;
    }

    final formatted = _formatter.format(number);

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

// Custom Crop Dialog Widget
class _CropImageDialog extends StatefulWidget {
  final Uint8List imageBytes;

  const _CropImageDialog({required this.imageBytes});

  @override
  State<_CropImageDialog> createState() => _CropImageDialogState();
}

class _CropImageDialogState extends State<_CropImageDialog> {
  final _cropController = CropController();
  bool _isCropping = false;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 600, maxHeight: 700),
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Crop Gambar Struk',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // Crop Area
            Expanded(
              child: Container(
                color: Colors.black,
                child: Crop(
                  image: widget.imageBytes,
                  controller: _cropController,
                  onCropped: (croppedData) {
                    setState(() {
                      _isCropping = false;
                    });
                    Navigator.pop(context, croppedData);
                  },
                  aspectRatio: null, // Free aspect ratio
                  initialSize: 1.0,
                  maskColor: Colors.white.withOpacity(0.3),
                  cornerDotBuilder: (size, edgeAlignment) =>
                      const DotControl(color: Colors.blue),
                  interactive: true,
                ),
              ),
            ),

            // Actions
            Container(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  OutlinedButton.icon(
                    onPressed: _isCropping
                        ? null
                        : () => Navigator.pop(context),
                    icon: const Icon(Icons.cancel),
                    label: const Text('Batal'),
                  ),
                  const SizedBox(width: 16),
                  ElevatedButton.icon(
                    onPressed: _isCropping
                        ? null
                        : () {
                            setState(() {
                              _isCropping = true;
                            });
                            _cropController.crop();
                          },
                    icon: _isCropping
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check),
                    label: Text(_isCropping ? 'Cropping...' : 'Crop'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
