# Changelog

All notable changes to Tanggal Tua Android are documented in this file.

The format follows Keep a Changelog, and this project uses Semantic Versioning (`versionName+versionCode`).

## [0.1.0] - 2026-12-28

Versi awal aplikasi Android (`0.1.0+1`) dengan cakupan MVP F1-F10.

### Added
- Onboarding 3 langkah: saldo awal, jadwal kiriman berikutnya (opsi ulangi bulanan), pilihan tema, dan pratinjau jatah harian.
- Beranda dengan Hero card 6 status (`normal`, `fresh`, `tanggal-tua`, `over`, `broke`, `payday-needed`), baris "Sisa uang" total saldo, progress bar, dan maskot koin Receh.
- Catat cepat satu baris dengan parser bahasa Indonesia (prioritas 5 tingkat untuk pengeluaran dan pemasukan, dukungan `rb`/`k`/`jt`, dan kata `kemarin`) plus tombol `Batalkan` 3 detik.
- Chip template catat cepat (top 3 berdasarkan pemakaian) dan manajemen template di Pengaturan.
- Form transaksi bottom sheet untuk tambah, ubah, dan hapus pengeluaran/pemasukan.
- Riwayat transaksi dikelompokkan per hari dengan filter `Semua | Keluar | Masuk`, total keluar harian, dan hapus dengan `Batalkan`.
- Pengaturan: tema (`Sistem | Terang | Gelap`), jadwal kiriman, koreksi saldo (`adjustment`), batas Mode Tanggal Tua, kelola template, ekspor/impor JSON, ekspor CSV, hapus semua data 2 tahap, dan info versi.
- Skema Drift (SQLite) siap kompatibel penuh dengan backup JSON versi web `schemaVersion: 1` dan `schemaVersion: 2` (termasuk tabel `goals`, `day_marks`, `budgets`, kolom `goalId`, `isSystem`, dan jadwal kiriman mingguan).
- Aturan angka lintas versi: transaksi ber-`goalId` mengurangi saldo tanpa menambah `spentToday`, dan jadwal kiriman mingguan bergeser `+7` hari pada `rollPayday`.
- Font Plus Jakarta Sans (TTF offline) beserta lisensi OFL dan ikon launcher maskot Receh (adaptive dan legacy).

### Fixed
- Toast `Batalkan` yang sebelumnya terus menempel sampai di-swipe karena bawaan `persist: true` pada `SnackBar` dengan tombol aksi, kini otomatis hilang setelah 3 detik.
