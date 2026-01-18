# Firebase Setup Instructions

## 1. Create Firebase Project

1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Click "Add project"
3. Name: `struk-printer` (atau nama lain yang Anda inginkan)
4. Disable Google Analytics (optional, bisa di-enable nanti)
5. Click "Create project"

## 2. Setup Android App

### 2.1 Register Android App
1. Di Firebase Console, click Android icon
2. Android package name: `com.example.struk_printer`
   - **IMPORTANT**: Package name harus sama dengan yang ada di `android/app/build.gradle.kts`
3. App nickname (optional): `Struk Printer Android`
4. SHA-1 (optional untuk sekarang): skip
5. Click "Register app"

### 2.2 Download google-services.json
1. Download file `google-services.json`
2. Copy file ke: `android/app/google-services.json`
3. Click "Next" dan "Continue to console"

### 2.3 Verify Android Configuration
File `android/build.gradle.kts` sudah include:
```kotlin
dependencies {
    classpath("com.google.gms:google-services:4.4.0")
}
```

File `android/app/build.gradle.kts` sudah include:
```kotlin
plugins {
    id("com.google.gms.google-services")
}
```

**Jika belum ada, tambahkan manual!**

## 3. Setup iOS App (Optional - jika ingin support iOS)

### 3.1 Register iOS App
1. Di Firebase Console, click iOS icon
2. iOS bundle ID: `com.example.strukPrinter`
   - **IMPORTANT**: Bundle ID harus sama dengan yang ada di Xcode
3. App nickname (optional): `Struk Printer iOS`
4. Click "Register app"

### 3.2 Download GoogleService-Info.plist
1. Download file `GoogleService-Info.plist`
2. Open Xcode project: `open ios/Runner.xcworkspace`
3. Drag `GoogleService-Info.plist` ke Xcode project (Runner folder)
4. ✅ Ensure "Copy items if needed" is checked
5. ✅ Ensure "Runner" target is selected

## 4. Setup Web App (Optional - jika ingin support Web)

### 4.1 Register Web App
1. Di Firebase Console, click Web icon (</>)
2. App nickname: `Struk Printer Web`
3. ✅ Check "Also setup Firebase Hosting" (optional)
4. Click "Register app"

### 4.2 Add Firebase Config to Web
1. Copy Firebase config yang diberikan
2. Open file: `web/index.html`
3. Add Firebase SDK sebelum `</body>`:

```html
<script src="https://www.gstatic.com/firebasejs/10.7.0/firebase-app-compat.js"></script>
<script src="https://www.gstatic.com/firebasejs/10.7.0/firebase-firestore-compat.js"></script>
<script src="https://www.gstatic.com/firebasejs/10.7.0/firebase-storage-compat.js"></script>
<script>
  const firebaseConfig = {
    apiKey: "YOUR_API_KEY",
    authDomain: "YOUR_PROJECT.firebaseapp.com",
    projectId: "YOUR_PROJECT_ID",
    storageBucket: "YOUR_PROJECT.appspot.com",
    messagingSenderId: "YOUR_SENDER_ID",
    appId: "YOUR_APP_ID"
  };
  firebase.initializeApp(firebaseConfig);
</script>
```

**Replace dengan config Anda sendiri!**

## 5. Enable Firestore Database

1. Di Firebase Console, go to **Firestore Database**
2. Click "Create database"
3. Choose **Production mode** (untuk security)
4. Select location: `asia-southeast1` (Singapore) atau terdekat
5. Click "Enable"

### 5.1 Setup Security Rules
Go to "Rules" tab, paste ini:

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // Allow read/write access to transactions collection
    match /transactions/{transactionId} {
      allow read, write: if true; // Ubah ini nanti dengan auth rules
    }
  }
}
```

**IMPORTANT**: Rules di atas allow public access. Untuk production, tambahkan authentication!

## 6. Enable Firebase Storage

1. Di Firebase Console, go to **Storage**
2. Click "Get started"
3. Choose **Production mode**
4. Same location dengan Firestore
5. Click "Done"

### 6.1 Setup Storage Rules
Go to "Rules" tab, paste ini:

```javascript
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    match /transaction_images/{imageId} {
      allow read: if true; // Public read
      allow write: if true; // Ubah ini nanti dengan auth rules
    }
  }
}
```

**IMPORTANT**: Rules di atas allow public access. Untuk production, tambahkan authentication!

## 7. Initialize Firebase in Flutter

Update `lib/main.dart`:

```dart
import 'package:firebase_core/firebase_core.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  
  runApp(const MyApp());
}
```

## 8. Generate Firebase Options (Recommended)

Jalankan FlutterFire CLI untuk auto-generate config:

```bash
# Install FlutterFire CLI (sekali saja)
dart pub global activate flutterfire_cli

# Generate Firebase config
flutterfire configure
```

Ini akan membuat file `lib/firebase_options.dart` otomatis.

## 9. Test Connection

Run app dan test:

```bash
flutter run
```

Check logs untuk confirm Firebase initialized successfully:
```
[firebase_core] Successfully initialized Firebase
```

## 10. Verify Setup

1. Buat transaksi baru di app
2. Check Firebase Console:
   - **Firestore**: Lihat collection `transactions` dan document baru
   - **Storage**: Lihat folder `transaction_images` dan file image

## Troubleshooting

### Android - google-services.json not found
- Pastikan file ada di `android/app/google-services.json`
- Run `flutter clean` dan `flutter pub get`

### iOS - GoogleService-Info.plist not found
- Pastikan file ada di Xcode project (check di Runner folder)
- Clean build: `flutter clean`, `cd ios && pod install`

### Web - Firebase not initialized
- Pastikan Firebase SDK scripts ada di `web/index.html`
- Check browser console untuk errors

### Permission Denied di Firestore/Storage
- Update security rules di Firebase Console
- Untuk testing, bisa set `allow read, write: if true;`

## Security Notes

⚠️ **IMPORTANT**: Rules yang di-provide di atas allow public access untuk testing.

Untuk production app:
1. Implement Firebase Authentication
2. Update Firestore rules: `allow write: if request.auth != null;`
3. Update Storage rules: `allow write: if request.auth != null;`
4. Add user-based access control

## Storage Estimates

- Text-only transaction: ~340 bytes
- Transaction with image: ~100 KB (compressed)
- Firebase Spark (Free): 1 GB storage, 10 GB/month transfer
- Estimate: ~10,000 transactions dengan foto dalam free tier

## Next Steps

After Firebase is working:
1. [ ] Add transaction list page (read dari Firestore)
2. [ ] Add transaction detail page
3. [ ] Add delete transaction feature
4. [ ] Add search/filter transactions
5. [ ] Add Firebase Authentication
6. [ ] Add offline support (Firestore cache)

## Useful Links

- [Firebase Console](https://console.firebase.google.com/)
- [FlutterFire Docs](https://firebase.flutter.dev/)
- [Firestore Security Rules](https://firebase.google.com/docs/firestore/security/get-started)
- [Storage Security Rules](https://firebase.google.com/docs/storage/security/start)
