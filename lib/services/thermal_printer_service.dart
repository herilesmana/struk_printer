import 'dart:typed_data';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:intl/intl.dart';

class ThermalPrinterService {
  final FlutterBluetoothSerial _bluetooth = FlutterBluetoothSerial.instance;

  // Selected printer
  BluetoothDevice? _selectedDevice;
  BluetoothConnection? _connection;

  /// Check if Bluetooth is enabled
  Future<bool?> isBluetoothEnabled() async {
    try {
      return await _bluetooth.isEnabled;
    } catch (e) {
      print('Error checking Bluetooth status: $e');
      return null;
    }
  }

  /// Request to enable Bluetooth
  Future<bool?> requestBluetoothEnable() async {
    try {
      return await _bluetooth.requestEnable();
    } catch (e) {
      print('Error requesting Bluetooth enable: $e');
      return null;
    }
  }

  /// Request Bluetooth permissions (Android 12+)
  /// This method should be called on app startup to request necessary permissions
  Future<bool> requestBluetoothPermissions() async {
    try {
      // Request Bluetooth permissions based on Android version
      final status = await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
      ].request();

      // Check if all permissions granted
      final allGranted =
          status[Permission.bluetoothScan]?.isGranted == true &&
          status[Permission.bluetoothConnect]?.isGranted == true;

      if (!allGranted) {
        print('Bluetooth permissions not granted');
        return false;
      }

      print('Bluetooth permissions granted successfully');

      // Check if Bluetooth is available
      final isAvailable = await _bluetooth.isAvailable;
      if (isAvailable == null || !isAvailable) {
        print('Bluetooth is not available on this device');
        return false;
      }

      // Check if enabled
      final isEnabled = await isBluetoothEnabled();
      if (isEnabled == false) {
        print('Bluetooth not enabled, requesting...');
        final enableResult = await requestBluetoothEnable();
        if (enableResult != true) {
          print('User declined to enable Bluetooth');
          return false;
        }
      }

      return true;
    } catch (e) {
      print('Error requesting Bluetooth permissions: $e');
      return false;
    }
  }

  /// Get list of paired bluetooth devices
  Future<List<BluetoothDevice>> getAvailablePrinters() async {
    try {
      // Check if Bluetooth is enabled first
      final isEnabled = await isBluetoothEnabled();
      if (isEnabled == false) {
        print('Bluetooth is not enabled');
        // Try to request enable
        await requestBluetoothEnable();
        return [];
      }

      final devices = await _bluetooth.getBondedDevices();
      return devices;
    } catch (e) {
      print('Error getting printers: $e');
      return [];
    }
  }

  /// Select printer for printing
  void selectPrinter(BluetoothDevice device) {
    _selectedDevice = device;
  }

  /// Get currently selected printer
  BluetoothDevice? get selectedPrinter => _selectedDevice;

  /// Connect to printer
  Future<bool> connect() async {
    if (_selectedDevice == null) {
      print('No printer selected');
      return false;
    }

    try {
      if (_connection != null && _connection!.isConnected) {
        return true;
      }

      _connection = await BluetoothConnection.toAddress(
        _selectedDevice!.address,
      );
      return _connection!.isConnected;
    } catch (e) {
      print('Error connecting to printer: $e');
      return false;
    }
  }

  /// Disconnect from printer
  Future<void> disconnect() async {
    try {
      await _connection?.close();
      _connection = null;
    } catch (e) {
      print('Error disconnecting: $e');
    }
  }

  /// Print receipt to thermal printer using ESC/POS commands
  Future<bool> printReceipt({
    required String transactionNumber,
    required String namaToko,
    required String nomorHp,
    required String alamatToko,
    required int jumlahTransaksi,
    required int biayaTambahan,
    required String pesanTerimakasih,
    Uint8List? imageBytes,
  }) async {
    try {
      // Connect to printer
      final connected = await connect();
      if (!connected) {
        print('Failed to connect to printer');
        return false;
      }

      final currencyFormatter = NumberFormat('#,##0', 'id_ID');
      final dateFormat = DateFormat('dd/MM/yyyy HH:mm');
      final total = jumlahTransaksi + biayaTambahan;

      List<int> bytes = [];

      // ESC/POS Commands
      // Initialize printer
      bytes.addAll([27, 64]); // ESC @

      // Print header - Store name (centered, double size)
      bytes.addAll([27, 97, 1]); // Center align
      bytes.addAll([27, 33, 48]); // Double size
      bytes.addAll(namaToko.toUpperCase().codeUnits);
      bytes.addAll([10]); // Line feed

      // Normal size
      bytes.addAll([27, 33, 0]);

      // Address
      bytes.addAll(alamatToko.codeUnits);
      bytes.addAll([10]);

      // Phone
      bytes.addAll('Telp: $nomorHp'.codeUnits);
      bytes.addAll([10, 10]);

      // Separator
      bytes.addAll('================================'.codeUnits);
      bytes.addAll([10]);

      // Date and transaction number (left-right)
      bytes.addAll([27, 97, 0]); // Left align
      final dateStr = dateFormat.format(DateTime.now());
      final txnStr = '#$transactionNumber';
      final spacing = 32 - dateStr.length - txnStr.length;
      bytes.addAll(dateStr.codeUnits);
      bytes.addAll(List.filled(spacing, 32)); // Spaces
      bytes.addAll(txnStr.codeUnits);
      bytes.addAll([10, 10]);

      // Separator
      bytes.addAll('================================'.codeUnits);
      bytes.addAll([10, 10]);

      // Transaction details
      _addLeftRightLine(
        bytes,
        'Jumlah Transaksi:',
        'Rp ${currencyFormatter.format(jumlahTransaksi)}',
      );

      if (biayaTambahan > 0) {
        _addLeftRightLine(
          bytes,
          'Biaya Tambahan:',
          'Rp ${currencyFormatter.format(biayaTambahan)}',
        );
      }

      bytes.addAll('--------------------------------'.codeUnits);
      bytes.addAll([10]);

      // Total (bold, double size)
      bytes.addAll([27, 33, 48]); // Double size + bold
      _addLeftRightLine(
        bytes,
        'TOTAL:',
        'Rp ${currencyFormatter.format(total)}',
      );
      bytes.addAll([27, 33, 0]); // Normal

      bytes.addAll([10]);
      bytes.addAll('================================'.codeUnits);
      bytes.addAll([10, 10]);

      // Thank you message (centered)
      bytes.addAll([27, 97, 1]); // Center
      if (pesanTerimakasih.isNotEmpty) {
        bytes.addAll(pesanTerimakasih.codeUnits);
        bytes.addAll([10]);
      }
      bytes.addAll('Terima kasih atas kunjungan Anda'.codeUnits);
      bytes.addAll([10, 10, 10]);

      // Paper cut
      bytes.addAll([29, 86, 0]); // Full cut

      // Send to printer
      _connection!.output.add(Uint8List.fromList(bytes));
      await _connection!.output.allSent;

      return true;
    } catch (e) {
      print('Error printing: $e');
      return false;
    }
  }

  void _addLeftRightLine(List<int> bytes, String left, String right) {
    final maxWidth = 32;
    final spacing = maxWidth - left.length - right.length;
    bytes.addAll(left.codeUnits);
    if (spacing > 0) {
      bytes.addAll(List.filled(spacing, 32)); // Spaces
    }
    bytes.addAll(right.codeUnits);
    bytes.addAll([10]);
  }

  /// Dispose resources
  void dispose() {
    disconnect();
  }
}
