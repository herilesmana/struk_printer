import 'package:cloud_firestore/cloud_firestore.dart';

class StoreSettings {
  final String? id; // Document ID dari Firestore
  final String? userId; // User ID dari Firebase Auth
  final String namaToko;
  final String nomorHp;
  final String alamatToko;
  final String footerMessage;
  final double defaultBiayaTambahan;
  final DateTime createdAt;
  final DateTime updatedAt;

  StoreSettings({
    this.id,
    this.userId,
    required this.namaToko,
    required this.nomorHp,
    required this.alamatToko,
    required this.footerMessage,
    required this.defaultBiayaTambahan,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) : createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();

  // Convert to Map for Firestore
  Map<String, dynamic> toMap() {
    return {
      if (userId != null) 'userId': userId,
      'namaToko': namaToko,
      'nomorHp': nomorHp,
      'alamatToko': alamatToko,
      'footerMessage': footerMessage,
      'defaultBiayaTambahan': defaultBiayaTambahan,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  // Create from Map
  factory StoreSettings.fromMap(Map<String, dynamic> map, {String? id}) {
    return StoreSettings(
      id: id,
      userId: map['userId'],
      namaToko: map['namaToko'] ?? '',
      nomorHp: map['nomorHp'] ?? '',
      alamatToko: map['alamatToko'] ?? '',
      footerMessage:
          map['footerMessage'] ?? 'Terima kasih atas kunjungan Anda!',
      defaultBiayaTambahan: (map['defaultBiayaTambahan'] ?? 0).toDouble(),
      createdAt: map['createdAt'] is Timestamp
          ? (map['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      updatedAt: map['updatedAt'] is Timestamp
          ? (map['updatedAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }

  // Create from Firestore DocumentSnapshot
  factory StoreSettings.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return StoreSettings.fromMap(data, id: doc.id);
  }

  // Create empty settings
  factory StoreSettings.empty() {
    return StoreSettings(
      namaToko: '',
      nomorHp: '',
      alamatToko: '',
      footerMessage: 'Terima kasih atas kunjungan Anda!',
      defaultBiayaTambahan: 0,
    );
  }

  // CopyWith for updates
  StoreSettings copyWith({
    String? id,
    String? userId,
    String? namaToko,
    String? nomorHp,
    String? alamatToko,
    String? footerMessage,
    double? defaultBiayaTambahan,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return StoreSettings(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      namaToko: namaToko ?? this.namaToko,
      nomorHp: nomorHp ?? this.nomorHp,
      alamatToko: alamatToko ?? this.alamatToko,
      footerMessage: footerMessage ?? this.footerMessage,
      defaultBiayaTambahan: defaultBiayaTambahan ?? this.defaultBiayaTambahan,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
