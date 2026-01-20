# Setup Logo Aplikasi Struk Printer

## Langkah-langkah Setup Logo

### 1. Simpan File Logo
Simpan file logo yang sudah Anda attach dengan detail berikut:
- **Lokasi**: `assets/images/app_icon.png`
- **Format**: PNG
- **Ukuran Minimal**: 1024x1024px (untuk hasil terbaik)

File logo sudah berupa gambar printer dengan latar belakang oranye dan border biru navy yang sesuai dengan branding aplikasi.

### 2. Generate Icon untuk Semua Platform
Setelah menyimpan file logo, jalankan perintah berikut di terminal:

```bash
cd /Users/herilesmana/Herd/android/struk_printer
dart run flutter_launcher_icons
```

Perintah ini akan secara otomatis:
- Generate icon untuk Android dalam berbagai ukuran (mipmap)
- Generate adaptive icon untuk Android dengan background warna #FF8C42 (oranye)
- Generate icon untuk iOS dalam berbagai ukuran
- Update semua file konfigurasi yang diperlukan

### 3. Verifikasi Hasil
Setelah generate icon, Anda dapat:
- Build aplikasi untuk Android: `flutter build apk`
- Build aplikasi untuk iOS: `flutter build ios`
- Test di emulator/device untuk melihat icon aplikasi

## Konfigurasi yang Sudah Disiapkan

### Nama Aplikasi
Nama "Struk Printer" sudah dikonfigurasi di:
- ✅ Android: `AndroidManifest.xml` → `android:label="Struk Printer"`
- ✅ iOS: `Info.plist` → `CFBundleName` dan `CFBundleDisplayName`
- ✅ macOS: `Info.plist` → `CFBundleName`

### Konfigurasi Icon (pubspec.yaml)
```yaml
flutter_launcher_icons:
  android: true
  ios: true
  image_path: "assets/images/app_icon.png"
  adaptive_icon_background: "#FF8C42"  # Warna oranye dari logo
  adaptive_icon_foreground: "assets/images/app_icon.png"
```

## File yang Perlu Disiapkan
- [ ] `assets/images/app_icon.png` - Logo utama (1024x1024px)

## Catatan
- Logo menggunakan skema warna yang konsisten: Oranye (#FF8C42) dan Navy Blue
- Adaptive icon untuk Android akan menggunakan background oranye dengan foreground logo printer
- Semua platform (Android, iOS, macOS) akan menggunakan nama "Struk Printer"
