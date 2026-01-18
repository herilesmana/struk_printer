import 'dart:typed_data';
import 'package:flutter_image_compress/flutter_image_compress.dart';

class ImageCompressor {
  /// Compress image untuk menghemat storage
  /// Target size: 50-100 KB per image
  static Future<Uint8List?> compressImage(
    Uint8List imageBytes, {
    int quality = 75,
    int maxWidth = 1024,
    int maxHeight = 1024,
  }) async {
    try {
      final result = await FlutterImageCompress.compressWithList(
        imageBytes,
        minWidth: maxWidth,
        minHeight: maxHeight,
        quality: quality,
        format: CompressFormat.jpeg,
      );

      // Log untuk info
      print('Original size: ${imageBytes.length / 1024} KB');
      print('Compressed size: ${result.length / 1024} KB');
      print(
        'Compression ratio: ${((1 - result.length / imageBytes.length) * 100).toStringAsFixed(1)}%',
      );

      return result;
    } catch (e) {
      print('Error compressing image: $e');
      return null;
    }
  }

  /// Compress dengan target size spesifik
  static Future<Uint8List?> compressToTargetSize(
    Uint8List imageBytes, {
    int targetSizeKB = 100,
  }) async {
    // Start dengan quality tinggi, turunkan jika masih terlalu besar
    int quality = 90;
    Uint8List? compressed;

    while (quality > 20) {
      compressed = await compressImage(imageBytes, quality: quality);

      if (compressed == null) return null;

      // Check apakah sudah sesuai target
      if (compressed.length / 1024 <= targetSizeKB) {
        return compressed;
      }

      // Turunkan quality
      quality -= 10;
    }

    return compressed;
  }
}
