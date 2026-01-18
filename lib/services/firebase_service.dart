import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:uuid/uuid.dart';
import '../models/transaction_model.dart';
import '../utils/image_compressor.dart';

class FirebaseService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final Uuid _uuid = const Uuid();

  /// Collection reference untuk transactions
  CollectionReference get _transactionsCollection =>
      _firestore.collection('transactions');

  /// Simpan transaction ke Firestore dan upload image ke Storage
  Future<String?> saveTransaction({
    required String namaToko,
    required String nomorHp,
    required String alamatToko,
    required double jumlahTransaksi,
    required double biayaTambahan,
    required String pesanTerimakasih,
    Uint8List? imageBytes,
  }) async {
    try {
      // Generate ID unik
      final String transactionId = _uuid.v4();

      String? imageUrl;

      // Upload image jika ada
      if (imageBytes != null) {
        imageUrl = await _uploadImage(transactionId, imageBytes);
        if (imageUrl == null) {
          print('Failed to upload image');
          // Tetap lanjut save tanpa image
        }
      }

      // Calculate total
      final double total = jumlahTransaksi + biayaTambahan;

      // Create transaction model
      final transaction = TransactionModel(
        id: transactionId,
        namaToko: namaToko,
        nomorHp: nomorHp,
        alamatToko: alamatToko,
        imageUrl: imageUrl,
        jumlahTransaksi: jumlahTransaksi,
        biayaTambahan: biayaTambahan,
        total: total,
        pesanTerimakasih: pesanTerimakasih,
        createdAt: DateTime.now(),
      );

      // Save ke Firestore
      await _transactionsCollection.doc(transactionId).set(transaction.toMap());

      print('Transaction saved successfully: $transactionId');
      return transactionId;
    } catch (e) {
      print('Error saving transaction: $e');
      return null;
    }
  }

  /// Upload image ke Firebase Storage dengan compression
  Future<String?> _uploadImage(
    String transactionId,
    Uint8List imageBytes,
  ) async {
    try {
      // Compress image dulu
      print('Compressing image...');
      final compressedBytes = await ImageCompressor.compressToTargetSize(
        imageBytes,
        targetSizeKB: 100, // Target 100 KB
      );

      if (compressedBytes == null) {
        print('Image compression failed');
        return null;
      }

      // Upload ke Storage
      print('Uploading image to Firebase Storage...');
      final String path = 'transaction_images/$transactionId.jpg';
      final Reference ref = _storage.ref().child(path);

      final UploadTask uploadTask = ref.putData(
        compressedBytes,
        SettableMetadata(contentType: 'image/jpeg'),
      );

      // Wait untuk upload selesai
      final TaskSnapshot snapshot = await uploadTask;

      // Get download URL
      final String downloadUrl = await snapshot.ref.getDownloadURL();

      print('Image uploaded successfully: $downloadUrl');
      return downloadUrl;
    } catch (e) {
      print('Error uploading image: $e');
      return null;
    }
  }

  /// Get semua transactions (sorted by date, newest first)
  Stream<List<TransactionModel>> getTransactions({int? limit}) {
    Query query = _transactionsCollection.orderBy(
      'createdAt',
      descending: true,
    );

    if (limit != null) {
      query = query.limit(limit);
    }

    return query.snapshots().map((snapshot) {
      return snapshot.docs
          .map((doc) => TransactionModel.fromFirestore(doc))
          .toList();
    });
  }

  /// Get single transaction by ID
  Future<TransactionModel?> getTransaction(String id) async {
    try {
      final doc = await _transactionsCollection.doc(id).get();
      if (doc.exists) {
        return TransactionModel.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      print('Error getting transaction: $e');
      return null;
    }
  }

  /// Delete transaction (dengan image nya juga)
  Future<bool> deleteTransaction(String id) async {
    try {
      // Get transaction dulu untuk dapat imageUrl
      final transaction = await getTransaction(id);

      // Delete image dari Storage jika ada
      if (transaction?.imageUrl != null) {
        try {
          final ref = _storage.refFromURL(transaction!.imageUrl!);
          await ref.delete();
          print('Image deleted from Storage');
        } catch (e) {
          print('Error deleting image: $e');
          // Lanjut delete document walau image gagal dihapus
        }
      }

      // Delete document dari Firestore
      await _transactionsCollection.doc(id).delete();
      print('Transaction deleted: $id');
      return true;
    } catch (e) {
      print('Error deleting transaction: $e');
      return false;
    }
  }

  /// Update transaction (optional)
  Future<bool> updateTransaction(TransactionModel transaction) async {
    try {
      await _transactionsCollection
          .doc(transaction.id)
          .update(transaction.toMap());
      print('Transaction updated: ${transaction.id}');
      return true;
    } catch (e) {
      print('Error updating transaction: $e');
      return false;
    }
  }

  /// Get statistics (optional - untuk dashboard)
  Future<Map<String, dynamic>> getStatistics() async {
    try {
      final snapshot = await _transactionsCollection.get();
      final transactions = snapshot.docs
          .map((doc) => TransactionModel.fromFirestore(doc))
          .toList();

      int totalTransactions = transactions.length;
      double totalAmount = 0;
      int totalWithImage = 0;

      for (var transaction in transactions) {
        totalAmount += transaction.total;
        if (transaction.imageUrl != null) {
          totalWithImage++;
        }
      }

      return {
        'totalTransactions': totalTransactions,
        'totalAmount': totalAmount,
        'totalWithImage': totalWithImage,
        'totalWithoutImage': totalTransactions - totalWithImage,
      };
    } catch (e) {
      print('Error getting statistics: $e');
      return {};
    }
  }
}
