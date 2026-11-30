# Seruma

Seruma membantu keluarga dan pekerja rumah tangga mengatur tugas, meninjau kesepakatan, mencatat pembayaran, dan membahas perbedaan nominal. Aplikasi ini dikembangkan untuk kategori Software Development Mobile di SEVENT X.

## Coba Seruma

- **Android.** Instal APK rilis yang disertakan pada pengumpulan karya. Build pengumpulan ditujukan untuk Android 7.0 (API 24) ke atas pada perangkat ARM64.
- **Preview web.** Buka [Seruma Staging](https://seruma-staging.vercel.app/) untuk melihat tampilan aplikasi dalam ukuran ponsel.
- **Tutorial 25 detik.** Ketuk **Tonton tutorial** di halaman depan untuk melihat cara pekerja mengajukan izin dan keluarga membaca bukti transfer.
- **Demo tanpa akun.** Ketuk **Coba Mode Demo**, lalu pilih peran. Untuk berpindah peran, buka menu demo di pojok kanan atas. Perubahan data contoh tetap tersedia selama sesi demo yang sama.

### Alur yang bisa dicoba

| Peran | Alur | Hasil |
| --- | --- | --- |
| Pekerja | Hari Ini → Bicara ke Uma | Tinjau tanggal dan alasan sebelum mengirim izin, lalu pindah ke peran keluarga untuk menanggapinya. |
| Keluarga | Upah → Baca bukti transfer | Tinjau nominal dan tanggal, simpan pembayaran, lalu pindah ke peran pekerja untuk mengonfirmasi penerimaan. |
| Keluarga | Tugas → Tempel chat jadi jadwal | Pilih dan edit kartu tugas sebelum menambahkannya ke jadwal. |
| Keluarga dan pekerja | Perjanjian → Lihat perubahan | Bandingkan isi perjanjian, lihat sorotan Uma, dan dengarkan ringkasannya. |

Mode demo memakai data sintetis agar alur bisa dijajal tanpa login. Akun staging yang terhubung ke rumah tangga dapat memakai AI langsung. Pengguna memilih input, meninjau hasil, dan menyimpan dengan persetujuan sendiri. Flutter menyediakan antarmuka Android dan web. Supabase menangani akun, data, dan izin akses. Edge Function `uma-draft` meneruskan permintaan AI yang disetujui ke Gemini.

## Pengumpulan SEVENT X

Kategori Software Development Mobile meminta APK, tautan repositori GitHub publik, proposal, surat pernyataan orisinalitas, dan tautan video demonstrasi YouTube. IPA bersifat opsional. Proposal dan surat mengikuti template panitia. Proposal maksimal 25 halaman di luar sampul, daftar pustaka, dan lampiran. Video demonstrasi maksimal 5 menit dan memakai judul `Nama Tim | SoftDev - SEVENT X National Competition`. Tutorial 25 detik tersedia di aplikasi sebagai panduan singkat. [Portal resmi SEVENT X](https://sevent.zetech.id/)

## Jalankan aplikasi

Pasang Flutter dan Android SDK, lalu jalankan:

```powershell
flutter pub get
flutter run
```

Untuk preview Chrome gunakan `flutter run -d chrome`. Di jendela desktop, aplikasi tampil dalam area selebar 390 px dengan tinggi maksimum 844 px. Di browser sempit, aplikasi mengikuti lebar layar.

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

## Staging

Gunakan proyek Supabase yang dikhususkan untuk staging dan akun dengan data sintetis. Jalankan pemeriksaan migration sebelum menerapkannya ke project ref yang sudah diperiksa.

```powershell
npx supabase@3.4.0 db push --remote=PROJECT_REF_STAGING --dry-run
npx supabase@3.4.0 db push --remote=PROJECT_REF_STAGING
```

Di konfigurasi Auth, tambahkan alamat HTTPS preview web sampai path dasar aplikasi dan `id.seruma.app://auth/recovery` ke daftar redirect. Layar masuk memakai callback sesuai platform untuk konfirmasi email dan pemulihan kata sandi.

```powershell
flutter build web --no-web-resources-cdn --dart-define=SUPABASE_URL=https://PROJECT.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=PUBLISHABLE_KEY
```

Sajikan isi `build/web` melalui HTTPS. Uji pendaftaran, pemulihan kata sandi, pairing dan transaksi dua peran lewat URL staging. Paket APK untuk pengujian Android memakai URL Supabase staging yang sama.

## APK pilot

Simpan keystore di luar repo. Buat `android/key.properties` dari [contoh konfigurasi](android/key.properties.example) dan isi nilai lokal. Gunakan konfigurasi Supabase pengujian pada build pilot.

```powershell
flutter build apk --release --split-per-abi --target-platform android-arm64 --dart-define=SUPABASE_URL=https://PROJECT.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=PUBLISHABLE_KEY
```

Periksa tanda tangan APK dengan `apksigner verify --print-certs`, lalu uji instalasi dan pembaruan di perangkat. Build debug digunakan untuk demo internal.

## Status fitur

Satu akun dapat memiliki satu hubungan kerja aktif dan membaca arsip hubungan sebelumnya. Keluarga membuat undangan enam karakter, memilih paket tugas, menjadwalkan tugas berulang, dan menyusun kesepakatan empat langkah. Pekerja dapat menyelesaikan tugas, menyertakan foto, dan menanggapi usulan perubahan tanggal izin.

Kasbon memerlukan persetujuan pekerja sebelum dipotong dari pembayaran. Riwayat mencatat gaji kotor, potongan dan gaji bersih. Kedua pihak dapat memeriksa estimasi THR dan iuran BPU serta membahas perbedaan pembayaran.

PDF akun nyata memuat QR dan kode SHA-256 rekaman server. Pilih **Cocokkan dokumen** di Profil atau Bantuan untuk membandingkan isinya. Sidik jari berkas PDF ditampilkan secara terpisah. Pesan pengantar RT/RW dan lampiran PDF dibagikan melalui dua tindakan. Catatanku memakai PIN enam angka dan penyimpanan lokal terenkripsi.

Foto tugas tidak dapat diakses setelah tujuh hari. Jika pg_cron tersedia, migration menjadwalkan penghapusan setiap lima menit. Pada instalasi tanpa pg_cron, jalankan fungsi pemeliharaan `private.purge_expired_proofs()` secara berkala.

## Fitur Uma

Mode demo menyediakan contoh sintetis untuk draf izin, pembacaan bukti transfer, perbandingan perjanjian, dan pembuatan jadwal. Akun nyata memproses input yang ditinjau pengguna melalui Edge Function `uma-draft`. Draf disimpan ke alur Seruma hanya setelah pengguna mengonfirmasi. [PRD fitur AI](docs/prd-fitur-ai-seruma.md)

Terapkan migrasi sebelum menerbitkan fungsi ke proyek staging.

```powershell
npx supabase@3.4.0 db push --remote=PROJECT_REF_STAGING --dry-run
npx supabase@3.4.0 db push --remote=PROJECT_REF_STAGING
npx supabase@3.4.0 functions deploy uma-draft --remote=PROJECT_REF_STAGING --use-api
node tools/db-check/uma-edge.mjs
```

Tambahkan `GEMINI_API_KEY` melalui **Edge Functions → Secrets** di dashboard proyek. Set `GEMINI_MODEL` bila perlu memakai model yang sudah dievaluasi untuk proyek tersebut. Tanpa key, pengguna tetap bisa memakai input manual dan perbandingan perjanjian dari data asli. Tes Edge Function memakai penyedia simulasi dan data sintetis.
