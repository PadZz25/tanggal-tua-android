# Tanggal Tua (Android)

Aplikasi Android offline-first untuk mencatat uang jajan harian dan melihat sisa jatah hari ini sampai tanggal kiriman berikutnya. Semua data disimpan lokal di perangkat (SQLite/Drift), tanpa backend dan tanpa akun.

## Fitur 0.1.0

- **Onboarding 3 langkah:** atur saldo awal, jadwal kiriman berikutnya (dengan opsi ulangi bulanan), pilihan tema, dan pratinjau jatah harian pertama.
- **Beranda:** Hero card 6 status (`normal`, `fresh`, `tanggal-tua`, `over`, `broke`, `payday-needed`), baris **Sisa uang** (total saldo), progress bar, dan maskot koin Receh.
- **Catat cepat satu baris:** parser bahasa Indonesia (prioritas 5 tingkat untuk pengeluaran dan pemasukan, dukungan `rb`/`k`/`jt`, dan kata `kemarin`) plus toast **Batalkan** yang hilang otomatis setelah 3 detik.
- **Chip template catat cepat:** 3 template paling sering dipakai di Beranda dan pengelolaan template lengkap di Pengaturan.
- **Form transaksi:** bottom sheet untuk menambah, mengubah, dan menghapus pengeluaran atau pemasukan.
- **Riwayat:** dikelompokkan per hari dengan filter `Semua | Keluar | Masuk`, total pengeluaran harian, dan geser untuk hapus dengan **Batalkan**.
- **Pengaturan:** tema (`Sistem | Terang | Gelap`), jadwal kiriman, koreksi saldo (`adjustment`), batas Mode Tanggal Tua, serta informasi versi (`0.1.0+1`).
- **Cadangan & ekspor data:** ekspor/impor JSON (kompatibel dengan backup versi web `schemaVersion: 1` dan `2`, termasuk aturan saldo tabungan dan jadwal kiriman mingguan) serta ekspor CSV (UTF-8 BOM).

## Cara Menjalankan

Prasyarat:
- Flutter SDK (`Dart ^3.14.4`)
- Android SDK (`minSdk 29` / Android 10+)
- Perangkat Android atau emulator

Langkah:

```bash
flutter pub get
dart run build_runner build
flutter analyze
flutter test
flutter run
```

## Privasi

Datamu hanya ada di perangkat ini. Aplikasi tidak mengirim data transaksi ke server mana pun.
