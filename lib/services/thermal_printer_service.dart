import 'dart:typed_data';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:intl/intl.dart';
import 'package:image/image.dart' as img;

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
      bytes.addAll([
        10,
      ]); // 1. Samakan top dan bottom spacing - hanya 1 line feed

      // Date and transaction number (left-right)
      bytes.addAll([27, 97, 0]); // Left align
      final dateStr = dateFormat.format(DateTime.now());
      final txnStr = '#$transactionNumber';
      final spacing = 32 - dateStr.length - txnStr.length;
      bytes.addAll(dateStr.codeUnits);
      bytes.addAll(List.filled(spacing, 32)); // Spaces
      bytes.addAll(txnStr.codeUnits);
      bytes.addAll([10]); // 1. Samakan dengan top - hanya 1 line feed

      // Separator
      bytes.addAll('================================'.codeUnits);
      bytes.addAll([10]); // 2. Perkecil top space - hanya 1 line feed

      // Print image if provided
      if (imageBytes != null) {
        try {
          // Decode and resize image for thermal printer
          final image = img.decodeImage(imageBytes);
          if (image != null) {
            // Resize to higher resolution for 58mm thermal printer (448 pixels)
            // Using cubic interpolation for smoother resize
            final resized = img.copyResize(
              image,
              width: 384,
              interpolation: img.Interpolation.cubic,
            );

            // Convert to grayscale first
            final grayscale = img.grayscale(resized);

            // Adjust contrast for better detail (increase by 20%)
            final contrasted = img.adjustColor(grayscale, contrast: 1.2);

            // Apply subtle sharpening for better edge definition
            final sharpened = img.convolution(
              contrasted,
              filter: [0, -1, 0, -1, 5, -1, 0, -1, 0],
            );

            // Apply Floyd-Steinberg dithering for better quality black/white conversion
            final dithered = _applyFloydSteinbergDithering(sharpened);

            // Center align for image
            bytes.addAll([27, 97, 1]); // Center

            // Print image using ESC * command (bit image mode)
            final height = dithered.height;
            final width = dithered.width;

            // Process image in 24-dot rows (3 bytes per column)
            for (int y = 0; y < height; y += 24) {
              bytes.addAll([27, 42, 33]); // ESC * 33 (24-dot double-density)
              bytes.addAll([
                width % 256,
                width ~/ 256,
              ]); // Width in little-endian

              // Process each column in this 24-dot row
              for (int x = 0; x < width; x++) {
                // Each column has 3 bytes (24 dots = 3 x 8)
                for (int k = 0; k < 3; k++) {
                  int slice = 0;
                  // Pack 8 vertical pixels into one byte
                  for (int b = 0; b < 8; b++) {
                    final yy = y + k * 8 + b;
                    if (yy < height) {
                      final pixel = dithered.getPixel(x, yy);
                      final luminance = img.getLuminance(pixel);
                      // Black pixel if luminance < 128
                      if (luminance < 128) {
                        slice |= (1 << (7 - b));
                      }
                    }
                  }
                  bytes.addAll([slice]);
                }
              }
              bytes.addAll([10]); // Line feed after each row
            }

            bytes.addAll([27, 97, 0]); // Back to left align
            bytes.addAll([10]); // Space after image
          }
        } catch (e) {
          print('Error processing image for thermal print: $e');
        }
      }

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

      // Total (normal size, same as above) - 3. Perkecil font size total
      bytes.addAll([27, 33, 0]); // Normal size (bukan double)
      _addLeftRightLine(
        bytes,
        'TOTAL:',
        'Rp ${currencyFormatter.format(total)}',
      );

      bytes.addAll([10]); // 2. Samakan dengan top section
      bytes.addAll('================================'.codeUnits);
      bytes.addAll([10, 10]);

      // Thank you message (centered, extra small font) - 5. Footer hanya satu
      bytes.addAll([27, 97, 1]); // Center
      bytes.addAll([27, 33, 0]); // Extra small font (ESC ! 0 - smallest)
      bytes.addAll(
        pesanTerimakasih.isNotEmpty
            ? pesanTerimakasih.codeUnits
            : 'Terima kasih atas kunjungan Anda'.codeUnits,
      );
      bytes.addAll([27, 33, 0]); // Reset to normal font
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

  /// Apply Floyd-Steinberg dithering for better image quality
  /// Converts grayscale image to black/white with error diffusion
  img.Image _applyFloydSteinbergDithering(img.Image grayscale) {
    final width = grayscale.width;
    final height = grayscale.height;

    // Create a copy to work with
    final result = img.Image.from(grayscale);

    // Floyd-Steinberg dithering algorithm
    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        final pixel = result.getPixel(x, y);
        final oldLuminance = img.getLuminance(pixel);

        // Convert to black or white
        final newLuminance = oldLuminance < 128 ? 0 : 255;
        result.setPixel(
          x,
          y,
          img.ColorRgb8(newLuminance, newLuminance, newLuminance),
        );

        // Calculate quantization error
        final error = oldLuminance - newLuminance;

        // Distribute error to neighboring pixels
        if (x + 1 < width) {
          _addError(result, x + 1, y, error * 7 / 16);
        }
        if (y + 1 < height) {
          if (x > 0) {
            _addError(result, x - 1, y + 1, error * 3 / 16);
          }
          _addError(result, x, y + 1, error * 5 / 16);
          if (x + 1 < width) {
            _addError(result, x + 1, y + 1, error * 1 / 16);
          }
        }
      }
    }

    return result;
  }

  /// Helper method to add error to a pixel
  void _addError(img.Image image, int x, int y, double error) {
    final pixel = image.getPixel(x, y);
    final luminance = img.getLuminance(pixel);
    final newLuminance = (luminance + error).clamp(0, 255).toInt();
    image.setPixel(
      x,
      y,
      img.ColorRgb8(newLuminance, newLuminance, newLuminance),
    );
  }

  /// Dispose resources
  void dispose() {
    disconnect();
  }
}
