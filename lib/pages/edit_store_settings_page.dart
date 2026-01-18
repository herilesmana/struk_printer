import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/store_settings_model.dart';
import '../services/store_settings_service.dart';

class EditStoreSettingsPage extends StatefulWidget {
  final StoreSettings storeSettings;

  const EditStoreSettingsPage({super.key, required this.storeSettings});

  @override
  State<EditStoreSettingsPage> createState() => _EditStoreSettingsPageState();
}

class _EditStoreSettingsPageState extends State<EditStoreSettingsPage> {
  final _formKey = GlobalKey<FormState>();
  final _settingsService = StoreSettingsService();
  final _currencyFormatter = NumberFormat('#,##0', 'id_ID');

  // Controllers untuk Store
  final _namaTokoController = TextEditingController();
  final _nomorHpController = TextEditingController();
  final _alamatTokoController = TextEditingController();
  final _footerMessageController = TextEditingController();
  final _biayaTambahanController = TextEditingController();

  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    // Load data existing
    _namaTokoController.text = widget.storeSettings.namaToko;
    _nomorHpController.text = widget.storeSettings.nomorHp;
    _alamatTokoController.text = widget.storeSettings.alamatToko;
    _footerMessageController.text = widget.storeSettings.footerMessage;
    _biayaTambahanController.text = _currencyFormatter.format(
      widget.storeSettings.defaultBiayaTambahan.toInt(),
    );
  }

  @override
  void dispose() {
    _namaTokoController.dispose();
    _nomorHpController.dispose();
    _alamatTokoController.dispose();
    _footerMessageController.dispose();
    _biayaTambahanController.dispose();
    super.dispose();
  }

  Future<void> _saveSettings() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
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
            content: Text('Pengaturan toko berhasil diupdate!'),
            backgroundColor: Colors.green,
          ),
        );

        // Navigate back dengan result success
        Navigator.of(context).pop(true);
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Informasi Toko'),
        centerTitle: true,
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Info card
              Card(
                color: Colors.blue.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Edit informasi toko, header, dan footer struk',
                          style: TextStyle(fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Detail Toko Section
              const Text(
                'Informasi Toko',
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
              const SizedBox(height: 24),

              // Footer & Settings Section
              const Text(
                'Footer & Pengaturan',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),

              // Footer Message
              TextFormField(
                controller: _footerMessageController,
                decoration: const InputDecoration(
                  labelText: 'Pesan Footer Struk *',
                  hintText: 'Pesan di bagian bawah struk',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.message),
                ),
                maxLines: 2,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Pesan footer harus diisi';
                  }
                  return null;
                },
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
                  helperText:
                      'Akan otomatis muncul di transaksi (dapat diubah)',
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
              const SizedBox(height: 32),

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
                    : const Text(
                        'Simpan Perubahan',
                        style: TextStyle(fontSize: 16),
                      ),
              ),
              const SizedBox(height: 16),

              // Cancel Button
              OutlinedButton(
                onPressed: _isSaving
                    ? null
                    : () {
                        Navigator.of(context).pop();
                      },
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: const Text('Batal', style: TextStyle(fontSize: 16)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
