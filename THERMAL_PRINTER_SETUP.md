# Setup Thermal Printer (EPSON/Bluetooth)

## Fitur Baru: Cetak ke Thermal Printer

Aplikasi sekarang mendukung pencetakan langsung ke thermal printer (EPSON atau printer thermal lainnya) melalui Bluetooth.

## Persiapan

### 1. Pairing Bluetooth Printer

Sebelum menggunakan fitur ini, pastikan thermal printer Anda sudah dipasangkan (paired) dengan perangkat Android melalui Settings Bluetooth:

1. Nyalakan thermal printer
2. Buka **Settings** > **Bluetooth** di perangkat Android
3. Scan dan pair dengan printer thermal Anda
4. Tunggu hingga status menjadi "Connected" atau "Paired"

### 2. Permissions

Aplikasi sudah dikonfigurasi dengan permission Bluetooth yang diperlukan di `AndroidManifest.xml`:

- `BLUETOOTH`
- `BLUETOOTH_ADMIN`
- `BLUETOOTH_SCAN`
- `BLUETOOTH_CONNECT`

## Cara Menggunakan

### Membuat Transaksi Baru

1. Buka halaman **Buat Transaksi**
2. Tap icon Bluetooth (🔵) di toolbar untuk memilih printer thermal
3. Pilih printer dari daftar perangkat yang sudah dipasangkan
4. Isi form transaksi (nama toko, jumlah, foto, dll)
5. Tap tombol **Print Struk**
6. Pilih metode cetak:
   - **PDF (Standard)**: Cetak menggunakan sistem print standar Android
   - **Thermal Printer**: Cetak langsung ke thermal printer via Bluetooth

### Cetak Ulang Transaksi

1. Buka halaman **Home**
2. Tap pada transaksi yang ingin dicetak ulang
3. Tap tombol **Cetak Ulang Struk**
4. Pilih metode cetak:
   - **PDF (Standard)**: Cetak menggunakan sistem print standar Android
   - **Thermal Printer**: Cetak langsung ke thermal printer via Bluetooth

## Format Struk Thermal

Struk yang dicetak ke thermal printer memiliki format:

```
================================
         NAMA TOKO
    Alamat Toko Lengkap
       Telp: 08xxx
================================
01/01/2026 10:30        #12345
================================
     [FOTO TRANSAKSI]
Jumlah Transaksi:  Rp 50.000
Biaya Tambahan:    Rp  5.000
--------------------------------
TOTAL:             Rp 55.000
================================
   Terima kasih telah belanja!
   
Terima kasih atas kunjungan Anda


[CUT]
```

## Troubleshooting

### Printer tidak muncul di daftar

**Solusi:**
- Pastikan printer sudah di-pair di Settings > Bluetooth
- Pastikan printer dalam keadaan hidup
- Restart aplikasi dan coba lagi

### Gagal mencetak

**Solusi:**
- Pastikan printer terhubung (cek di Settings > Bluetooth)
- Pastikan kertas printer tersedia
- Pastikan printer mendukung protokol ESC/POS
- Coba disconnect dan reconnect printer dari Settings Bluetooth
- Restart printer dan coba lagi

### Gambar tidak tercetak

**Solusi:**
- Beberapa thermal printer memiliki keterbatasan dalam mencetak gambar
- Pastikan ukuran gambar tidak terlalu besar
- Coba gunakan gambar dengan resolusi lebih rendah

### Koneksi Bluetooth lambat

**Solusi:**
- Pastikan jarak printer dengan HP tidak terlalu jauh
- Matikan perangkat Bluetooth lain yang tidak digunakan
- Restart Bluetooth di Settings

## Kompatibilitas Printer

Aplikasi ini kompatibel dengan thermal printer yang mendukung:

- ESC/POS protocol (standar EPSON)
- Ukuran kertas 80mm (standard)
- Koneksi Bluetooth

**Tested with:**
- EPSON TM-T82
- EPSON TM-M30
- Dan thermal printer lainnya yang kompatibel ESC/POS

## Catatan Penting

1. **Printer harus sudah di-pair** sebelum digunakan dalam aplikasi
2. **Koneksi Bluetooth** harus aktif saat mencetak
3. **Jarak maksimal** Bluetooth umumnya 10 meter (tergantung printer)
4. **Battery printer** pastikan terisi untuk printer portable
5. **Kertas thermal** pastikan tersedia dan terpasang dengan benar

## Dependencies

Aplikasi menggunakan package:
- `blue_thermal_printer: ^1.2.3` - Untuk koneksi dan print ke thermal printer Bluetooth

---

Dibuat dengan ❤️ untuk kemudahan cetak struk transaksi
