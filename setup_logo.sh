#!/bin/bash

# Script untuk setup logo aplikasi Struk Printer
# Pastikan Anda sudah menyimpan logo di assets/images/app_icon.png

cd "$(dirname "$0")"

echo "======================================"
echo "Setup Logo Aplikasi Struk Printer"
echo "======================================"
echo ""

# Cek apakah file logo ada
if [ ! -f "assets/images/app_icon.png" ]; then
    echo "❌ File logo tidak ditemukan!"
    echo ""
    echo "Silakan simpan file logo dengan langkah berikut:"
    echo "1. Buka file logo yang sudah Anda download/attach"
    echo "2. Copy file tersebut ke: $(pwd)/assets/images/app_icon.png"
    echo "3. Pastikan format PNG dengan ukuran minimal 1024x1024px"
    echo ""
    echo "Alternatif: Drag & drop file logo ke folder assets/images/ dan rename menjadi 'app_icon.png'"
    echo ""
    exit 1
fi

# Cek ukuran file
FILE_SIZE=$(stat -f%z "assets/images/app_icon.png" 2>/dev/null || stat -c%s "assets/images/app_icon.png" 2>/dev/null)
if [ "$FILE_SIZE" -lt 1000 ]; then
    echo "⚠️  File logo terlalu kecil atau kosong ($FILE_SIZE bytes)"
    echo "Pastikan file logo valid dengan ukuran minimal 1024x1024px"
    exit 1
fi

echo "✅ File logo ditemukan ($FILE_SIZE bytes)"
echo ""

# Jalankan flutter pub get
echo "📦 Menginstall dependencies..."
flutter pub get

echo ""
echo "🎨 Generate app icons untuk semua platform..."
dart run flutter_launcher_icons

echo ""
echo "======================================"
echo "✅ Setup logo selesai!"
echo "======================================"
echo ""
echo "Logo aplikasi telah di-generate untuk:"
echo "  - Android (semua ukuran mipmap)"
echo "  - iOS (semua ukuran icon)"
echo ""
echo "Anda sekarang dapat:"
echo "  - Build aplikasi: flutter build apk"
echo "  - Test di device: flutter run"
echo ""
