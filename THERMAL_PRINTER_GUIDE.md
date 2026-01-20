# Panduan Thermal Printer EPSON

## Fitur yang Tersedia

Aplikasi ini sekarang mendukung:
1. ✅ **Cetak PDF Standar** - Printer biasa menggunakan package `printing`
2. ✅ **Cetak Thermal Bluetooth** - EPSON thermal printer via Bluetooth menggunakan ESC/POS commands

## Setup Thermal Printer

### 1. Pairing Bluetooth
Sebelum menggunakan thermal printer di aplikasi:
1. Buka **Settings** di HP Android
2. Masuk ke **Bluetooth**
3. Nyalakan Bluetooth printer EPSON
4. Pair dengan printer (biasanya nama "EPSON TM-T82" atau serupa)
5. Masukkan PIN jika diminta (default: 0000 atau 1234)

### 2. Permissions (PENTING!)

**Package yang Digunakan:**
- `flutter_bluetooth_serial` - Bluetooth serial communication
- `permission_handler` - Runtime permission handler untuk Android 12+

**Permissions yang Dibutuhkan:**
- `BLUETOOTH` - Koneksi Bluetooth dasar
- `BLUETOOTH_ADMIN` - Manajemen Bluetooth
- `BLUETOOTH_SCAN` - Scan device (Android 12+)
- `BLUETOOTH_CONNECT` - Koneksi ke device (Android 12+)

**Cara Kerja:**
1. **Otomatis saat app startup** - App akan langsung request permission Bluetooth saat pertama kali dibuka
2. Dialog permission akan muncul dengan pilihan:
   - **Allow** - Izinkan akses Bluetooth
   - **Deny** - Tolak (fitur thermal printer tidak bisa digunakan)

**Jika Permission Ditolak:**
Anda masih bisa mengaktifkan manual:
1. Buka **Settings** → **Apps** → **Struk Printer**
2. Masuk ke **Permissions**
3. Aktifkan **Nearby devices** / **Bluetooth**
4. Restart aplikasi

**Error yang Mungkin Muncul:**
- ✅ **FIXED:** `SecurityException: Need android.permission.BLUETOOTH_CONNECT` - Sudah diatasi dengan permission_handler
- `Bluetooth is not enabled` - **Solusi**: App akan otomatis request untuk menyalakan Bluetooth

## Cara Menggunakan

### Cetak Struk Baru dengan Thermal Printer

1. Buka halaman **Buat Transaksi**
2. Isi form transaksi (jumlah, biaya tambahan, dll)
3. Tekan tombol **Print** di kanan atas (icon printer)
4. Dialog akan muncul dengan 2 pilihan:
   - **PDF (Standard)** - Cetak ke printer biasa
   - **Thermal Printer** - Cetak ke EPSON thermal printer
5. Pilih **Thermal Printer**
6. Dialog kedua muncul menampilkan daftar **Bluetooth devices yang sudah paired**
7. Pilih printer EPSON Anda dari list
8. Tunggu proses:
   - Connecting ke printer...
   - Sending data...
   - Printing...
   - Paper cutting...
9. Struk akan keluar dari thermal printer!

### Reprint Transaksi Lama

1. Buka **Home Page**
2. Cari transaksi yang ingin dicetak ulang
3. Tekan tombol **Reprint** (icon refresh) pada card transaksi
4. Pilih **Thermal Printer**
5. Pilih printer EPSON dari list
6. Struk akan dicetak ulang

## Format Struk Thermal

Struk yang dicetak menggunakan format ESC/POS standar:

```
================================
        NAMA TOKO
================================
Alamat Toko
Telp: 0812-3456-7890
================================
15/01/2025 14:30    #TXN001234
================================

Jumlah Transaksi:  Rp 150.000
Biaya Tambahan:    Rp  10.000
--------------------------------
     TOTAL:        Rp 160.000
================================

Terima kasih atas kunjungan Anda

[Paper Cut]
```

**Fitur format:**
- Header toko (double size, centered)
- Alamat & telepon
- Tanggal/waktu & nomor transaksi
- Detail transaksi dengan alignment kanan-kiri
- Total (bold, double size)
- Pesan terima kasih
- Auto paper cut setelah cetak

## Technical Details

### Package yang Digunakan
- **flutter_bluetooth_serial** (^0.4.0) - Bluetooth serial communication
- Manual ESC/POS command implementation

### ESC/POS Commands yang Diimplementasikan
```dart
// Initialize printer
[27, 64]                    // ESC @

// Text alignment
[27, 97, 0]                 // Left align
[27, 97, 1]                 // Center align
[27, 97, 2]                 // Right align

// Text size
[27, 33, 0]                 // Normal size
[27, 33, 48]                // Double size + bold

// Line feed
[10]                        // New line

// Paper cut
[29, 86, 0]                 // Full cut
```

### Thermal Printer Service
Location: `lib/services/thermal_printer_service.dart`

**Main Methods:**
- `getAvailablePrinters()` - Get list of paired Bluetooth devices
- `selectPrinter(device)` - Select which printer to use
- `connect()` - Establish Bluetooth connection
- `printReceipt()` - Send ESC/POS formatted receipt to printer
- `disconnect()` - Close Bluetooth connection

## Troubleshooting

### Printer Tidak Muncul di List
**Solusi:**
1. Pastikan printer sudah dipair di Settings → Bluetooth
2. Pastikan printer dalam jarak Bluetooth (< 10 meter)
3. Restart printer dan coba lagi
4. Cek battery printer

### Gagal Connect ke Printer
**Solusi:**
1. Pastikan printer dalam keadaan ON
2. Pastikan tidak ada app lain yang sedang connect ke printer
3. Unpair dan pair ulang dari Settings
4. Restart aplikasi

### Struk Tidak Keluar / Blank
**Solusi:**
1. Cek kertas thermal - apakah masih ada dan terpasang dengan benar
2. Pastikan kertas thermal tidak terbalik (sisi mengkilap ke atas)
3. Cek apakah head printer bersih
4. Test print dari menu printer (tombol feed di printer)

### Format Struk Berantakan
**Solusi:**
- Thermal printer memiliki lebar karakter tertentu (biasanya 32 atau 48 karakter)
- Service sudah disesuaikan untuk lebar 32 karakter
- Jika printer Anda berbeda, edit `_addLeftRightLine()` di `thermal_printer_service.dart`:
  ```dart
  final maxWidth = 48;  // Ubah ke 48 jika printer Anda lebar 48 char
  ```

### Permission Denied (Android 12+)
**Solusi:**
1. Buka Settings → Apps → Struk Printer
2. Masuk ke Permissions
3. Pastikan Bluetooth permissions diizinkan
4. Restart aplikasi

## Printer yang Kompatibel

Aplikasi ini menggunakan ESC/POS commands standar, jadi kompatibel dengan:
- ✅ EPSON TM-T82
- ✅ EPSON TM-T88
- ✅ EPSON TM-M30
- ✅ Printer thermal lain yang support ESC/POS commands via Bluetooth

## Compatibility Issue Fix

**Problem:** Flutter package `flutter_bluetooth_serial` versi 0.4.0 tidak memiliki namespace di build.gradle, menyebabkan error saat build dengan Android Gradle Plugin (AGP) versi baru.

**Solution:** File `~/.pub-cache/hosted/pub.dev/flutter_bluetooth_serial-0.4.0/android/build.gradle` sudah dipatch dengan menambahkan:
```gradle
android {
    namespace = "io.github.edufolly.flutterbluetoothserial"
    ...
}
```

⚠️ **Note:** Jika Anda menghapus pub cache atau update package, patch ini akan hilang dan perlu dilakukan lagi:
```bash
sed -i.bak '20a\
    namespace = "io.github.edufolly.flutterbluetoothserial"' \
    ~/.pub-cache/hosted/pub.dev/flutter_bluetooth_serial-0.4.0/android/build.gradle
```

## Development Notes

### Kenapa Tidak Pakai Package Thermal Printer?
Packages seperti `blue_thermal_printer` dan `thermal_printer` sudah outdated dan tidak compatible dengan:
- Android Gradle Plugin (AGP) 8.x
- Modern Android build system
- Namespace requirement

**Solusi:** Menggunakan `flutter_bluetooth_serial` yang lebih generic + implementasi manual ESC/POS commands. Lebih fleksibel dan maintainable.

### Future Improvements
- [ ] Support untuk cetak logo/gambar di thermal printer
- [ ] Configurable paper width (32/48 char)
- [ ] Template struk yang bisa dikustomisasi
- [ ] Support USB thermal printer
- [ ] Barcode/QR code printing

## Support
Jika ada masalah atau pertanyaan, silakan:
1. Cek dokumentasi EPSON printer Anda
2. Test menggunakan app lain (e.g. Bluetooth Printer app dari Play Store) untuk memastikan printer bekerja
3. Cek log di Android Studio/VSCode untuk error details

---
**Last Updated:** 15 Januari 2025
**App Version:** 1.0.0
**Flutter Version:** 3.10.7
