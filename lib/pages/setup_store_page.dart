import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/store_settings_model.dart';
import '../services/store_settings_service.dart';
import '../services/auth_service.dart';
import 'login_page.dart';
import 'main_navigation_page.dart';
import 'license_not_found_page.dart';

class SetupStorePage extends StatefulWidget {
  const SetupStorePage({super.key});

  @override
  State<SetupStorePage> createState() => _SetupStorePageState();
}

class _SetupStorePageState extends State<SetupStorePage> {
  final _formKey = GlobalKey<FormState>();
  final _settingsService = StoreSettingsService();
  final _authService = AuthService();
  final _currencyFormatter = NumberFormat('#,##0', 'id_ID');

  // Controllers untuk Store
  final _namaTokoController = TextEditingController();
  final _nomorHpController = TextEditingController();
  final _alamatTokoController = TextEditingController();
  final _footerMessageController = TextEditingController(
    text: 'Terima kasih atas kunjungan Anda!',
  );
  final _biayaTambahanController = TextEditingController(text: '0');

  bool _isSaving = false;

  @override
  void dispose() {
    _namaTokoController.dispose();
    _nomorHpController.dispose();
    _alamatTokoController.dispose();
    _footerMessageController.dispose();
    _biayaTambahanController.dispose();
    super.dispose();
  }

  Future<bool> _checkLicense(String email) async {
    try {
      final querySnapshot = await FirebaseFirestore.instance
          .collection('lisensi')
          .where('email', isEqualTo: email.toLowerCase().trim())
          .limit(1)
          .get();

      return querySnapshot.docs.isNotEmpty;
    } catch (e) {
      debugPrint('Error checking license: $e');
      return false;
    }
  }

  Future<void> _saveSettings() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      // Get email from current user
      final email = _authService.currentUser?.email ?? '';

      if (email.isEmpty) {
        throw 'Email tidak ditemukan. Silakan login ulang.';
      }

      // Cek lisensi di Firestore
      final hasLicense = await _checkLicense(email);

      if (!hasLicense) {
        if (mounted) {
          setState(() {
            _isSaving = false;
          });
          // Navigate to license not found page
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (context) => const LicenseNotFoundPage(),
            ),
          );
        }
        return;
      }

      // Save store settings ke Firestore
      final biayaTambahan = _parseAmount(_biayaTambahanController.text);

      final settings = StoreSettings(
        namaToko: _namaTokoController.text,
        nomorHp: _nomorHpController.text,
        alamatToko: _alamatTokoController.text,
        footerMessage: _footerMessageController.text,
        defaultBiayaTambahan: biayaTambahan.toDouble(),
      );

      final success = await _settingsService.saveSettings(settings);

      if (!success) {
        throw 'Gagal menyimpan pengaturan toko';
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Setup toko berhasil!'),
            backgroundColor: Colors.green,
          ),
        );

        // Navigate to main navigation page
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (context) => const MainNavigationPage()),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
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

  int _parseAmount(String text) {
    if (text.isEmpty) return 0;
    return int.parse(text.replaceAll('.', ''));
  }

  String _formatCurrency(String value) {
    if (value.isEmpty) return '';
    final number = int.tryParse(value.replaceAll('.', ''));
    if (number == null) return value;
    return _currencyFormatter.format(number);
  }

  Future<void> _handleLogout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Apakah Anda yakin ingin keluar?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Logout', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      await _authService.signOut();
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (context) => const LoginPage()),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Setup Toko'),
        centerTitle: true,
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: _handleLogout,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header Info
              Card(
                color: Colors.blue.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      Icon(
                        Icons.store,
                        size: 64,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Setup Toko Anda',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Lengkapi informasi toko untuk memulai',
                        style: TextStyle(fontSize: 14, color: Colors.grey),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Detail Toko Section
              const Text(
                'Detail Toko',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),

              // Nama Toko
              TextFormField(
                controller: _namaTokoController,
                decoration: const InputDecoration(
                  labelText: 'Nama Toko *',
                  hintText: 'Contoh: Toko Serbaguna Makmur',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.store_mall_directory),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Nama toko harus diisi';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Nomor HP
              TextFormField(
                controller: _nomorHpController,
                decoration: const InputDecoration(
                  labelText: 'Nomor HP *',
                  hintText: '08123456789',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.phone),
                ),
                keyboardType: TextInputType.phone,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Nomor HP harus diisi';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Alamat Toko
              TextFormField(
                controller: _alamatTokoController,
                decoration: const InputDecoration(
                  labelText: 'Alamat Toko *',
                  hintText: 'Jl. Contoh No. 123',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.location_on),
                ),
                maxLines: 2,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Alamat toko harus diisi';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Footer Message
              TextFormField(
                controller: _footerMessageController,
                decoration: const InputDecoration(
                  labelText: 'Pesan Footer Struk',
                  hintText: 'Pesan di bagian bawah struk',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.message),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 16),

              // Biaya Tambahan Default
              TextFormField(
                controller: _biayaTambahanController,
                decoration: const InputDecoration(
                  labelText: 'Biaya Tambahan Default',
                  hintText: '0',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.attach_money),
                  helperText: 'Misal: biaya parkir, service, dll',
                ),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (value) {
                  final formatted = _formatCurrency(value);
                  if (formatted != value) {
                    _biayaTambahanController.value = TextEditingValue(
                      text: formatted,
                      selection: TextSelection.collapsed(
                        offset: formatted.length,
                      ),
                    );
                  }
                },
              ),
              const SizedBox(height: 24),

              // Save Button
              ElevatedButton(
                onPressed: _isSaving ? null : _saveSettings,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Colors.white,
                ),
                child: _isSaving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Simpan', style: TextStyle(fontSize: 16)),
              ),
              const SizedBox(height: 16),

              // Info text
              const Text(
                'Catatan: Anda dapat mengubah pengaturan ini kapan saja dari menu pengaturan.',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey,
                  fontStyle: FontStyle.italic,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
