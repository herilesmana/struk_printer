# Struktur Firestore Database

## Overview
Database dirancang dengan struktur **store-centric**, dimana semua data transaksi dan counter terikat pada store, bukan user. Hal ini memastikan data store tetap ada meskipun user logout.

## Collections & Documents

### 1. Collection: `lisensi`
Menyimpan daftar email yang memiliki lisensi untuk menggunakan aplikasi.

```
lisensi/
  {documentId}/
    - email: string (email yang memiliki lisensi)
    - createdAt: timestamp
```

**Kegunaan:**
- Validasi saat registrasi
- Hanya email yang terdaftar bisa membuat akun

---

### 2. Collection: `stores`
Menyimpan informasi toko. Setiap store dimiliki oleh satu user (userId).

```
stores/
  {storeId}/
    - userId: string (pemilik store)
    - namaToko: string
    - nomorHp: string
    - alamatToko: string
    - footerMessage: string
    - defaultBiayaTambahan: number
    - createdAt: timestamp
    - updatedAt: timestamp
```

**Kegunaan:**
- Data toko untuk header dan footer struk
- Setting default biaya tambahan
- Tetap tersimpan meskipun user logout

**Index yang diperlukan:**
- Composite index: `userId` (ascending) + `__name__` (ascending)

---

### 3. Subcollection: `stores/{storeId}/transactions`
Menyimpan semua transaksi yang terkait dengan store tersebut.

```
stores/
  {storeId}/
    transactions/
      {transactionId}/
        - namaToko: string (snapshot saat transaksi)
        - nomorHp: string (snapshot saat transaksi)
        - alamatToko: string (snapshot saat transaksi)
        - imageUrl: string? (URL gambar struk di Storage)
        - jumlahTransaksi: number
        - biayaTambahan: number
        - total: number
        - pesanTerimakasih: string
        - createdAt: timestamp
```

**Kegunaan:**
- History transaksi per store
- Query berdasarkan store
- Data terisolasi per store

**Index yang diperlukan:**
- Single field index: `createdAt` (descending)

---

### 4. Subcollection: `stores/{storeId}/transaction_counters`
Menyimpan counter nomor transaksi yang reset setiap hari.

```
stores/
  {storeId}/
    transaction_counters/
      {yyyy-MM-dd}/ (contoh: 2026-01-19)
        - count: number (nomor transaksi terakhir hari ini)
        - date: string (yyyy-MM-dd)
        - lastUpdated: timestamp
```

**Kegunaan:**
- Generate nomor transaksi otomatis (#1, #2, #3, dst)
- Reset otomatis setiap hari (document ID = tanggal)
- Menggunakan Firestore Transaction untuk mencegah duplicate number

**Cara kerja:**
1. Saat create transaksi, baca document dengan ID = tanggal hari ini
2. Increment field `count` dengan Firestore transaction
3. Return count sebagai nomor transaksi
4. Hari baru = document baru = count mulai dari 1 lagi

---

## Flow Data

### 1. Registrasi & Setup Store
```
User Register (email + password)
  ↓
Check email di collection 'lisensi'
  ↓
Buat account Firebase Auth
  ↓
User setup store information
  ↓
Save ke collection 'stores' dengan userId
  ↓
Store ID disimpan di local storage (SharedPreferences)
```

### 2. Login
```
User Login
  ↓
Firebase Auth berhasil
  ↓
Query collection 'stores' WHERE userId = current user
  ↓
Store ID disimpan di local storage
  ↓
Load store settings dari Firestore
```

### 3. Logout
```
User Logout
  ↓
Clear local storage (storeId, registration flag)
  ↓
Firebase Auth sign out
  ↓
Data store di Firestore TETAP ADA
```

### 4. Create Transaction
```
User input data transaksi
  ↓
Get storeId dari local storage
  ↓
Get next transaction number dari subcollection 'transaction_counters'
  ↓
Upload image ke Storage (jika ada)
  ↓
Save transaction ke subcollection 'stores/{storeId}/transactions'
  ↓
Generate PDF dengan nomor transaksi
  ↓
Print/Preview PDF
```

---

## Keuntungan Struktur Ini

### 1. Data Persistence
- Store data tetap ada meskipun user logout
- User bisa login lagi dan data store langsung ke-load

### 2. Data Isolation
- Setiap store punya transactions sendiri
- Tidak ada mixing data antar store
- Query lebih cepat karena scope kecil

### 3. Transaction Numbering
- Nomor transaksi unique per store per hari
- Automatic reset setiap hari
- Thread-safe dengan Firestore transaction

### 4. Scalability
- Bisa extend untuk multi-store per user di masa depan
- Subcollection transactions tidak membebani parent document
- Counter per hari mencegah document terlalu besar

### 5. Security
- Bisa setup security rules berdasarkan userId
- Store owner hanya bisa akses store miliknya
- Transaction hanya bisa diakses oleh store owner

---

## Firestore Security Rules (Contoh)

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    
    // Lisensi hanya bisa dibaca
    match /lisensi/{docId} {
      allow read: if true;
      allow write: if false;
    }
    
    // Store hanya bisa diakses oleh owner
    match /stores/{storeId} {
      allow read, write: if request.auth != null 
        && resource.data.userId == request.auth.uid;
      
      // Transactions subcollection
      match /transactions/{transactionId} {
        allow read, write: if request.auth != null 
          && get(/databases/$(database)/documents/stores/$(storeId)).data.userId == request.auth.uid;
      }
      
      // Transaction counters subcollection
      match /transaction_counters/{date} {
        allow read, write: if request.auth != null 
          && get(/databases/$(database)/documents/stores/$(storeId)).data.userId == request.auth.uid;
      }
    }
  }
}
```

---

## Migration Notes

Jika ada data lama di struktur berbeda:
1. Data transaksi lama di collection `transactions` (global) → Tidak terpakai lagi
2. Data counter lama di `users/{userId}/transaction_counters` → Tidak terpakai lagi
3. Data store baru harus setup ulang atau migrasi manual

**Rekomendasi:** Mulai fresh dengan struktur baru untuk konsistensi data.
