# Seruma

Seruma membantu keluarga dan pekerja rumah tangga mengatur tugas, meninjau kesepakatan, mencatat pembayaran, dan membahas perbedaan nominal. Mode demo memakai data simulasi lokal. Menu di pojok kanan atas bisa berpindah peran sambil mempertahankan perubahan demo dalam sesi yang sama.

## Jalankan aplikasi

Pasang Flutter dan Android SDK, lalu jalankan:

```powershell
flutter pub get
flutter run
```

Mode demo bisa dibuka langsung tanpa server. Akun nyata memakai Supabase milik tim. Terapkan semua migration dalam [supabase/migrations](supabase/migrations) sesuai urutan nama file melalui SQL Editor atau pipeline migrations di proyek Supabase pengujian. Aktifkan Auth email dan atur pengiriman email konfirmasi serta pemulihan. Tambahkan `id.seruma.app://auth/recovery` ke daftar redirect URL Supabase. Gunakan URL proyek dan **publishable key** dari dashboard.

```powershell
flutter run --dart-define=SUPABASE_URL=https://PROJECT.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=PUBLISHABLE_KEY
```

Biarkan schema `private` di luar daftar schema yang diekspos. Klien hanya memanggil fungsi yang memeriksa sesi, keanggotaan, peran dan status. Simpan secret key dan kunci penandatanganan di luar repo. Gunakan akun percobaan pada lingkungan pengujian.

## Uji perubahan

```powershell
flutter analyze
flutter test
npm.cmd --prefix tools/db-check ci
npm.cmd --prefix tools/db-check test
flutter build apk --debug
```

Uji database menjalankan migration di PostgreSQL lokal dengan simulasi identitas Supabase. Sebelum pilot, jalankan ulang alur dua perangkat dengan Auth dan API Supabase pengujian. Satu akun membuat rumah tangga, akun kedua menukar undangan, lalu keduanya menuntaskan tugas, kesepakatan, dan transaksi percobaan. Pastikan akun ketiga tidak bisa melihat data keduanya.

## APK pilot

Simpan keystore di luar repo. Buat `android/key.properties` dari [contoh konfigurasi](android/key.properties.example) dan isi nilai lokal. Gunakan konfigurasi Supabase pengujian pada build pilot.

```powershell
flutter build apk --release --split-per-abi --dart-define=SUPABASE_URL=https://PROJECT.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=PUBLISHABLE_KEY
```

Periksa tanda tangan APK dengan `apksigner verify --print-certs`, lalu uji instalasi dan pembaruan di perangkat. Build debug digunakan untuk demo internal.

## Status pilot

Implementasi awal mencakup akun email, pairing, paket awal dan tugas per tanggal, izin, kesepakatan dengan versi dan Kartu Kuning untuk jadwal, catatan upah, diskusi dua pihak, ekspor PDF lokal dan SHA-256 berkas, Catatanku lokal ber-PIN, TTS, teks besar, dan cache luring untuk tugas dan kesepakatan aktif pekerja. Teks luring menandai data terakhir yang diterima. Muat ulang setelah koneksi pulih untuk mengirim centang tugas yang tertunda. Beberapa integrasi masih memerlukan verifikasi perangkat dan konfigurasi server.

Pekerjaan sebelum pilot mencakup verifikasi di dua perangkat, backup dan pemulihan database, retensi dan penghapusan data, audit aksesibilitas, serta APK yang ditandatangani dengan kunci tim. Lingkup PRD yang perlu dilanjutkan mencakup pengulangan tugas, unggahan bukti dengan retensi, kalkulator hak dan tambahan peringatan hak, dokumen dengan QR dan validasi server, serta notifikasi. Versi ini membatasi satu hubungan kerja per akun, termasuk arsip setelah hubungan berakhir.
