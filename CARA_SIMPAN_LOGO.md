# 🎨 Cara Menyimpan Logo Aplikasi

## Logo yang Sudah Di-attach
Anda telah meng-attach logo aplikasi Struk Printer dengan desain:
- Gambar printer thermal
- Background: Oranye (#FF8C42)
- Border: Navy Blue
- Bentuk: Lingkaran

## Langkah Menyimpan Logo (Pilih salah satu cara)

### Cara 1: Drag & Drop (Termudah)
1. Klik kanan pada logo yang sudah di-attach di chat ini
2. Pilih "Save Image As..." atau "Simpan Gambar Sebagai..."
3. Simpan ke lokasi: `/Users/herilesmana/Herd/android/struk_printer/assets/images/`
4. Beri nama file: `app_icon.png`

### Cara 2: Copy dari Download
Jika logo sudah ada di folder Downloads:
```bash
cd /Users/herilesmana/Herd/android/struk_printer
cp ~/Downloads/struk_printer_logo.png assets/images/app_icon.png
# atau
cp ~/Downloads/STRUK\ PRINTER.png assets/images/app_icon.png
```

### Cara 3: Dari Clipboard (macOS)
Jika logo sudah di-copy ke clipboard:
```bash
cd /Users/herilesmana/Herd/android/struk_printer
# Copy image dari clipboard ke file
osascript -e 'set the clipboard to (read (POSIX file "/path/to/image") as JPEG picture)'
```

## Setelah Logo Tersimpan

Jalankan script setup:
```bash
cd /Users/herilesmana/Herd/android/struk_printer
./setup_logo.sh
```

Atau manual:
```bash
cd /Users/herilesmana/Herd/android/struk_printer
flutter pub get
dart run flutter_launcher_icons
```

## Verifikasi
Cek apakah logo sudah tersimpan dengan benar:
```bash
ls -lh assets/images/app_icon.png
# Seharusnya menunjukkan ukuran file > 10KB
```

Preview logo (macOS):
```bash
open assets/images/app_icon.png
```

## Hasil Akhir
Setelah generate icon selesai, logo akan muncul di:
- 📱 **Android**: Icon aplikasi di launcher & settings
- 🍎 **iOS**: Icon aplikasi di home screen
- 💻 **macOS**: Icon aplikasi di dock & Finder

Nama aplikasi "Struk Printer" akan tampil di semua platform! ✨
