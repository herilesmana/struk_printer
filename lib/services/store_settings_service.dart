import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/store_settings_model.dart';
import 'auth_service.dart';

class StoreSettingsService {
  static const String _keyIsRegistered = 'is_registered';
  static const String _keyStoreId = 'store_id'; // Simpan store ID di local
  static const String _keySharedImagePath =
      'shared_image_path'; // Untuk shared image
  static const String _collectionName =
      'stores'; // Collection name di Firestore

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final AuthService _authService = AuthService();

  /// Check apakah user sudah register (cek local cache)
  Future<bool> isRegistered() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyIsRegistered) ?? false;
  }

  /// Get store ID dari local storage (public untuk diakses service lain)
  Future<String?> getLocalStoreId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyStoreId);
  }

  /// Save store ID ke local storage
  Future<void> _saveLocalStoreId(String storeId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyStoreId, storeId);
    await prefs.setBool(_keyIsRegistered, true);
  }

  /// Save local registration flag
  Future<void> saveLocalRegistrationFlag(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyIsRegistered, value);
  }

  /// Save store settings ke Firestore dengan user ID
  Future<bool> saveSettings(StoreSettings settings) async {
    try {
      final userId = _authService.currentUserId;

      if (userId == null) {
        print('No user logged in. Cannot save store settings.');
        return false;
      }

      // Tambahkan userId ke settings
      final settingsWithUser = settings.toMap()..['userId'] = userId;

      // Tambahkan data ke Firestore
      final docRef = await _firestore
          .collection(_collectionName)
          .add(settingsWithUser);

      // Simpan store ID ke local storage
      await _saveLocalStoreId(docRef.id);

      print('Store settings saved to Firestore with ID: ${docRef.id}');
      return true;
    } catch (e) {
      print('Error saving store settings to Firestore: $e');
      return false;
    }
  }

  /// Get store settings dari Firestore
  Future<StoreSettings?> getSettings() async {
    try {
      final userId = _authService.currentUserId;

      if (userId == null) {
        print('No user logged in. Cannot get store settings.');
        return null;
      }

      // Get store ID dari local storage
      String? storeId = await getLocalStoreId();

      // Jika tidak ada store ID di local, cari berdasarkan userId
      if (storeId == null) {
        print('No store ID in local storage, searching by userId...');

        final querySnapshot = await _firestore
            .collection(_collectionName)
            .where('userId', isEqualTo: userId)
            .limit(1)
            .get();

        if (querySnapshot.docs.isEmpty) {
          print('No store settings found for this user');
          return null;
        }

        // Simpan store ID ke local untuk next time
        storeId = querySnapshot.docs.first.id;
        await _saveLocalStoreId(storeId);

        return StoreSettings.fromFirestore(querySnapshot.docs.first);
      }

      // Get data dari Firestore menggunakan store ID
      final doc = await _firestore
          .collection(_collectionName)
          .doc(storeId)
          .get();

      if (!doc.exists) {
        print('Store document not found in Firestore');
        return null;
      }

      return StoreSettings.fromFirestore(doc);
    } catch (e) {
      print('Error loading store settings from Firestore: $e');
      return null;
    }
  }

  /// Update store settings di Firestore
  Future<bool> updateSettings(StoreSettings settings) async {
    try {
      final storeId = await getLocalStoreId();

      if (storeId == null) {
        print('No store ID found. Cannot update.');
        return false;
      }

      // Update dengan timestamp baru
      final updatedSettings = settings.copyWith(updatedAt: DateTime.now());

      await _firestore
          .collection(_collectionName)
          .doc(storeId)
          .update(updatedSettings.toMap());

      print('Store settings updated in Firestore');
      return true;
    } catch (e) {
      print('Error updating store settings: $e');
      return false;
    }
  }

  /// Clear all settings (HANYA clear local storage, TIDAK hapus dari Firestore)
  Future<bool> clearSettings() async {
    try {
      // HANYA clear local storage, data di Firestore tetap ada
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyStoreId);
      await prefs.setBool(_keyIsRegistered, false);

      print('Store settings cleared from local storage (Firestore data kept)');
      return true;
    } catch (e) {
      print('Error clearing settings: $e');
      return false;
    }
  }

  /// Save shared image path to local storage
  Future<void> saveSharedImagePath(String imagePath) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keySharedImagePath, imagePath);
      print('Shared image path saved: $imagePath');
    } catch (e) {
      print('Error saving shared image path: $e');
    }
  }

  /// Get shared image path from local storage
  Future<String?> getSharedImagePath() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_keySharedImagePath);
    } catch (e) {
      print('Error getting shared image path: $e');
      return null;
    }
  }

  /// Clear shared image path from local storage
  Future<void> clearSharedImagePath() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keySharedImagePath);
      print('Shared image path cleared');
    } catch (e) {
      print('Error clearing shared image path: $e');
    }
  }
}
