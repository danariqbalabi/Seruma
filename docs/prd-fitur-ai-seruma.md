# PRD Fitur AI Seruma

| | |
| --- | --- |
| Status | Usulan untuk implementasi dan uji staging |
| Versi | 1.0 · 30 November 2026 |
| Pengguna | Keluarga pemberi kerja dan pekerja rumah tangga |
| Platform | Android dan web mobile |

Seruma membantu pekerja mengajukan izin, keluarga mencatat upah dan menjadwalkan tugas, serta kedua pihak meninjau perjanjian. Empat fitur ini memakai Uma untuk mengubah ucapan, bukti transfer, dan pesan menjadi isian yang mudah ditinjau, serta menjelaskan perubahan pada perjanjian. Pengguna melihat dan mengoreksi hasil sebelum mengambil tindakan. Seruma menyimpan perubahan melalui aturan peran, validasi, dan alur persetujuan yang berlaku.

## Sasaran dan prioritas

| Prioritas | Fitur | Pengguna utama | Hasil yang diharapkan |
| --- | --- | --- | --- |
| P0 | Bicara ke Uma | Pekerja | Ucapan sehari-hari menjadi draf pengajuan izin yang siap ditinjau. |
| P0 | Baca bukti transfer | Keluarga | Foto bukti mengisi nominal dan tanggal pembayaran serta bisa ikut dilampirkan. |
| P1 | Jelaskan perubahan | Pekerja dan keluarga | Kedua pihak melihat apa yang berubah sebelum meninjau perjanjian baru. |
| P1 | Tempel chat jadi jadwal | Keluarga | Satu potongan percakapan menjadi beberapa draf tugas yang bisa disimpan bersama. |

P0 membentuk demo dua peran. P1 melengkapi rilis empat fitur. Setiap fitur punya jalur manual atau tampilan data asli yang bisa langsung dipakai.

## Bicara ke Uma

**Masuk dari** Hari Ini → Ajukan izin → **Bicara ke Uma**. Pekerja mengetuk untuk mulai dan berhenti merekam. Tampilkan indikator rekaman, durasi, dan tombol **Batal**. Batasi satu rekaman hingga 30 detik dan sediakan **Ketik saja** pada layar yang sama.

Uma mengisi formulir dengan tanggal izin, alasan, dan tanggal pengganti opsional. Pengguna bisa mengedit setiap isian dan memilih **Dengarkan draf**. Waktu seperti “pagi” masuk ke keterangan karena pengajuan izin saat ini bekerja pada tingkat tanggal. Ketika tanggal punya lebih dari satu tafsir, tampilkan pilihan tanggal. Ketika alasan kosong, minta pengguna mengisi atau menjelaskan ulang. Sediakan pilihan memakai alasan umum seperti “Keperluan pribadi”.

**Kriteria penerimaan**

- “Besok pagi saya izin. Kalau boleh saya ganti Sabtu” menghasilkan tanggal izin berdasarkan tanggal lokal pengguna, keterangan “pagi”, dan usulan Sabtu jika tanggalnya jelas. Alasan tetap perlu diisi.
- **Kirim pengajuan** baru aktif ketika tanggal dan alasan valid. Izin tersimpan sebagai pengajuan yang menunggu jawaban dan muncul pada akun keluarga setelah data dimuat ulang.
- Jika pekerja mengisi tanggal pengganti, simpan sebagai usulan terpisah dari tanggal izin. Keluarga bisa memilih **Tawarkan tanggal ini**. Pekerja tetap menerima atau menolak tawaran melalui alur izin yang ada. Backend memvalidasi bahwa usulan berbeda dari tanggal izin.
- Izin mikrofon ditolak, rekaman kosong, atau pemrosesan gagal mengarahkan ke input manual. Jika draf sudah terbuka, koreksi pengguna tetap tersimpan di layar saat coba ulang atau beralih ke input manual.

## Baca bukti transfer

**Masuk dari** Upah → Catat pembayaran → **Baca bukti transfer**. Keluarga memilih satu foto dari kamera atau galeri. Sebelum diproses, tampilkan pratinjau dan opsi pangkas supaya pengguna bisa membuang nomor rekening, saldo, atau bagian foto yang tidak diperlukan. Uma membaca nominal transfer dalam rupiah dan tanggal transaksi dari gambar pilihan. Pengguna memilih jenis pembayaran dan mengisi keterangan di formulir Seruma.

**Kriteria penerimaan**

- Jika foto memuat nominal transfer Rp1.700.000 dan biaya admin Rp2.500, draf mengusulkan Rp1.700.000. Jika dua angka sama-sama mungkin merupakan nominal transfer, pengguna diminta memilih atau mengisi manual. Foto buram, mata uang lain, atau tanggal yang tidak terbaca juga bisa dilanjutkan secara manual.
- Jika riwayat rumah tangga memuat pembayaran pada tanggal dan nominal yang sama, tampilkan peringatan beserta tautan ke catatan terkait. Keluarga bisa melanjutkan setelah memeriksa karena transaksi yang sah dapat memiliki nilai yang sama.
- Foto hasil pangkas dapat dilampirkan atau dilepas saat meninjau draf. Saat disimpan dengan lampiran, pembayaran dan foto mengikuti mekanisme simpan satu transaksi yang sudah ada. Jika simpan gagal, draf tetap tersedia dan coba ulang memakai ID permintaan yang sama.
- Catatan baru berstatus **Menunggu konfirmasi**. Hasil pembacaan foto membantu mengisi formulir. Status **Sudah diterima** tetap berasal dari konfirmasi pekerja.

## Jelaskan perubahan

**Masuk dari** Perjanjian → versi yang dikirim untuk ditinjau → **Lihat perubahan**. Seruma membandingkan versi aktif dengan versi baru yang dapat dilihat pengguna. Tampilkan nilai lama dan baru per klausul yang berubah, termasuk upah, lingkup pekerjaan, jam kerja, istirahat, dan hari libur sesuai data yang tersedia. Jika ini perjanjian pertama, tampilkan ringkasan nilai versi pertama.

**Kriteria penerimaan**

- Backend menghitung perubahan terlebih dahulu dan memberi setiap perubahan rujukan klausul. Uma hanya menerima nilai yang diperlukan untuk menjelaskannya dan mengembalikan ringkasan per rujukan. Nominal, tanggal, dan status ditampilkan dari data asli. Jika rujukan atau fakta keluaran tidak dapat divalidasi, tampilkan perubahan dari data asli dengan templat Seruma.
- Jika `rest_days` berubah dari satu ke dua hari per minggu, tampilkan perubahan jumlah tersebut. Nama hari hanya ditampilkan jika tercatat pada klausul yang dirujuk. Kolom yang belum ada di versi lama ditampilkan sebagai “Belum tercatat”.
- Pengguna bisa memilih **Dengarkan ringkasan** atau **Lihat isi perjanjian**. Perjanjian asli dan perbandingan berbasis data tetap bisa dibuka saat AI gagal. Pekerja tetap memilih sendiri **Minta revisi** atau **Setujui isi** melalui alur yang ada.

## Tempel chat jadi jadwal

**Masuk dari** Tugas → Tambah tugas → **Tempel chat**. Keluarga menempelkan kutipan yang dipilih secara manual. Uma mengusulkan hingga 10 kartu tugas dengan nama tugas, tanggal, dan slot **Pagi**, **Siang**, atau **Sore**. Pengguna bisa memilih kartu yang akan disimpan, mengeditnya, dan menghapus kartu yang tidak relevan.

**Kriteria penerimaan**

- “Besok pagi cuci baju, sorenya angkat jemuran” menghasilkan dua draf bertanggal sama dengan slot berbeda. “Kalau sempat minggu depan beresin gudang” ditandai untuk ditinjau, dan tanggal serta slot yang belum jelas wajib dipilih sebelum tugas disimpan.
- Model mengambil instruksi pekerjaan yang disebut dalam kutipan. Sapaan, percakapan pribadi, dan perintah yang tidak berhubungan dengan jadwal tetap berada di luar kartu. Jika kutipan berisi jadwal berulang, pengguna meninjaunya melalui formulir tugas berulang yang sudah tersedia.
- Draf yang sama ditandai jika judul, tanggal, dan slot sama dengan tugas aktif. Pengguna bisa melewatinya atau secara eksplisit menyimpan duplikat.
- **Simpan tugas terpilih** menyimpan daftar dalam satu transaksi berbasis satu ID permintaan. Satu kartu invalid membatalkan penyimpanan daftar dan menunjukkan kartu yang perlu diperbaiki. Jika respons putus setelah simpan, percobaan ulang dengan ID yang sama mengembalikan hasil awal tanpa menggandakan tugas.

## Arsitektur dan batas akses

| Lapisan | Keputusan implementasi |
| --- | --- |
| Flutter | Sediakan komponen pratinjau yang mengisi formulir izin, pembayaran, dan tugas. Pakai ulang pemilih foto, navigasi Seruma, dan TTS Bahasa Indonesia. Kontrol rekaman memiliki label yang terbaca pembaca layar dan indikator status berbentuk teks. |
| Supabase Edge Functions | Gunakan TypeScript di Deno dengan satu endpoint draf yang menerima operasi yang diizinkan. Verifikasi JWT, peran, dan keanggotaan dari server. Terapkan batas ukuran, durasi, frekuensi, dan waktu tunggu. Simpan kunci provider di Edge Function Secrets. |
| Model | Gunakan Gemini API untuk audio, gambar, dan teks melalui adaptor server. Kunci versi model setelah evaluasi. Validasi keluaran dengan skema per operasi, nilai yang diperbolehkan, serta pengecekan makna untuk tanggal dan nominal. Kolom ambigu dikembalikan sebagai isian kosong atau pilihan. |
| Postgres | Pakai ulang [RPC Seruma](../supabase/migrations/202611300001_workflow_integrity.sql) untuk pengajuan izin, pembayaran, dan pembacaan data sesuai akses pengguna. Tambahkan kolom usulan pengganti dalam data izin dan RPC batch tugas dengan otorisasi keluarga dan perlindungan terhadap pengulangan. Alur penawaran dan penerimaan mengikuti [aturan izin yang ada](../supabase/migrations/202611270003_advances_leave.sql). |

Edge Function mengembalikan draf atau penjelasan. Tombol kirim atau simpan di Flutter memanggil RPC transaksi secara terpisah. Jika pemanggilan AI gagal, tampilkan **Coba lagi** dan **Isi manual** dengan isian yang sudah ada. Tampilkan tanggal kalender hasil konversi dari tanggal relatif sebelum pengguna menyimpan.

Untuk rekaman, foto, dan kutipan chat, tampilkan penjelasan singkat tentang pengiriman data sebelum pengguna memilih **Proses dengan Uma**. Kirim hanya data yang dipilih atau hasil pangkas. Jangan mengirim Catatanku, seluruh riwayat percakapan, atau data identitas rumah tangga ke model. Seruma hanya memasukkan isi yang disetujui pengguna ke catatan kerja dan tidak menyimpan audio mentah, kutipan chat lengkap, atau gambar untuk analisis sebagai salinan tambahan. Lampiran bukti yang dipilih pengguna mengikuti akses dan penyimpanan bukti pembayaran Seruma. Log operasional berisi jenis operasi, durasi, ukuran, dan status tanpa isi input atau keluaran.

Gunakan data sintetis di staging dan demo penyedia AI. Sebelum pilot dengan data rumah tangga, tinjau konfigurasi dan ketentuan pemrosesan penyedia, termasuk retensi. Keputusan produk berisiko tinggi seperti penilaian kinerja pekerja, keabsahan perjanjian, dan verifikasi bahwa dana sudah diterima berada di luar cakupan empat fitur ini.

## Pengukuran dan kriteria rilis

Target awal di bawah ini adalah kriteria uji, dengan pembanding dari alur manual Seruma pada perangkat yang sama.

| Ukuran | Cara uji dan target awal |
| --- | --- |
| Waktu menyelesaikan formulir | Median waktu dari membuka input sampai simpan sukses turun minimal 25% untuk input izin dan pembayaran. Laporkan hasil keduanya secara terpisah. |
| Ketepatan isian | Minimal 90% contoh izin, foto, dan chat yang jelas memiliki seluruh kolom wajib yang ditemukan dengan benar. Laporkan per fitur. Siapkan minimal 25 contoh sintetis per fitur, termasuk contoh jelas, ambigu, dan tidak terbaca. |
| Penjelasan perjanjian | Pada set QA, setiap poin yang tampil merujuk ke perubahan yang benar dan seluruh nilai faktual cocok dengan perjanjian. Uji versi pertama, perubahan angka, dan arsip dengan klausul yang belum terstruktur. |
| Peran dan integritas | Semua skenario wajib lulus untuk akses akun luar, batas peran, draf yang dibatalkan, retry, dan dua perangkat. Tidak ada catatan yang tersimpan hanya karena tombol AI ditekan. |
| Perangkat | Uji demo di Chrome pada 390 × 844 dan minimal satu Android fisik. Cakup mikrofon, kamera, audio, teks besar, koneksi putus, dan mode manual. |

## Tahapan implementasi dan demo

1. Bangun kontrak API draf, validasi, dan komponen tinjau. Selesaikan **Bicara ke Uma** dari rekaman sampai pengajuan terlihat pada akun keluarga.
2. Tambahkan **Baca bukti transfer**. Uji satu foto jelas dan satu foto dengan nominal ambigu, lalu simpan catatan dan konfirmasi dari akun pekerja.
3. Tambahkan **Jelaskan perubahan** dengan perbandingan deterministik dan teks yang dibacakan. Uji satu perubahan jam kerja dan satu perubahan upah.
4. Tambahkan **Tempel chat jadi jadwal** dengan penyimpanan batch. Uji beberapa tugas lintas slot, jadwal yang perlu klarifikasi, serta retry setelah koneksi putus.

Untuk demo utama, pekerja mengucapkan izin, meninjau draf, dan mengirimnya. Di akun keluarga, buka izin yang sama dan tanggapi. Lanjutkan dengan foto transfer yang menjadi draf, lalu buka catatan tersebut di akun pekerja untuk konfirmasi. Siapkan contoh perubahan perjanjian dan kutipan chat pendek sebagai dua skenario tambahan.
