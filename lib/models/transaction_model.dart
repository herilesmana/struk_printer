import 'package:cloud_firestore/cloud_firestore.dart';

class TransactionModel {
  final String id;
  final int transactionNumber;
  final String namaToko;
  final String nomorHp;
  final String alamatToko;
  final String? imageUrl; // URL gambar di Firebase Storage
  final double jumlahTransaksi;
  final double biayaTambahan;
  final double total;
  final String pesanTerimakasih;
  final DateTime createdAt;

  TransactionModel({
    required this.id,
    required this.transactionNumber,
    required this.namaToko,
    required this.nomorHp,
    required this.alamatToko,
    this.imageUrl,
    required this.jumlahTransaksi,
    required this.biayaTambahan,
    required this.total,
    required this.pesanTerimakasih,
    required this.createdAt,
  });

  // Convert to Map for Firestore
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'transactionNumber': transactionNumber,
      'namaToko': namaToko,
      'nomorHp': nomorHp,
      'alamatToko': alamatToko,
      'imageUrl': imageUrl,
      'jumlahTransaksi': jumlahTransaksi,
      'biayaTambahan': biayaTambahan,
      'total': total,
      'pesanTerimakasih': pesanTerimakasih,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  // Create from Firestore Document
  factory TransactionModel.fromMap(Map<String, dynamic> map) {
    return TransactionModel(
      id: map['id'] ?? '',
      transactionNumber: map['transactionNumber'] ?? 0,
      namaToko: map['namaToko'] ?? '',
      nomorHp: map['nomorHp'] ?? '',
      alamatToko: map['alamatToko'] ?? '',
      imageUrl: map['imageUrl'],
      jumlahTransaksi: (map['jumlahTransaksi'] ?? 0).toDouble(),
      biayaTambahan: (map['biayaTambahan'] ?? 0).toDouble(),
      total: (map['total'] ?? 0).toDouble(),
      pesanTerimakasih: map['pesanTerimakasih'] ?? '',
      createdAt: (map['createdAt'] as Timestamp).toDate(),
    );
  }

  // Create from Firestore DocumentSnapshot
  factory TransactionModel.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return TransactionModel.fromMap(data);
  }
}
