# Changelog

All notable changes to Tanggal Tua Android are documented in this file.

The format follows Keep a Changelog, and this project uses Semantic Versioning (`versionName+versionCode`).

## [0.1.1] - 2026-12-28

Optimasi performa (`0.1.1+3`) untuk memperkecil frame drop, mempercepat query saat data membesar, dan memangkas ukuran APK `arm64`.

### Changed
- Menambah `operator ==` dan `hashCode` pada model domain (`lib/domain/models.dart`) serta provider turunan (`categoryMapProvider`, `selectableCategoriesProvider`, `topTemplatesProvider`) agar `select` di Riverpod melewati rebuild yang tidak berubah.
- Meng-cache `ThemeData` terang/gelap (`appLightTheme`, `appDarkTheme`), mematikan `AnimatedTheme` (`themeAnimationDuration: Duration.zero`), dan memakai `InkRipple.splashFactory` agar pergantian tema tidak memicu banyak frame > 16 ms.
- Mengganti `IndexedStack` di shell navigasi dengan satu tab aktif plus `PageStorageKey` untuk menjaga posisi scroll tanpa menahan 3 layar sekaligus saat ganti tema.
- Memecah `HomeScreen` dan `SettingsScreen` menjadi sub-widget `const` kecil, mengisolasi state input/hint ke `QuickAddBar`, dan memisahkan pratinjau nominal di `TransactionSheet` agar ketikan tidak me-rebuild seluruh form.
- Mengganti `ChoiceChip` dan `SegmentedButton` dengan `CategoryChip` dan `AppSegmentedControl` yang lebih ringan, serta menyetel `elevation: 0` + border 1 px pada modal bottom sheet dan dialog.
- Mengganti latar datar hero dark mode dengan `LinearGradient` halus (`#283264 -> #1B1E33` dan `#9E3F27 -> #7B2E1B` untuk status `tanggal-tua`/`over`, kontras WCAG AA >= 5,21:1) tanpa `BackdropFilter`, blur, atau bayangan.
- Menghapus `ClipRRect` di `HeroProgressBar` dan `OnboardingScreen`, membungkus `HeroProgressBar` dan `RecehMascot` dengan `RepaintBoundary`, serta menghormati `MediaQuery.disableAnimationsOf(context)` pada animasi bar dan sheet.
- Migrasi skema Drift `v1 -> v2`: menambah index `idx_transactions_date_occurred` dan `idx_transactions_type_date` serta mengaktifkan mode WAL tanpa mengubah tabel atau format backup JSON.
- Mengganti pembacaan penuh seluruh tabel `transactions` di Beranda dengan query agregasi SQL (`watchBalances`) dan `LIMIT 3` (`watchTodayTopTransactions`), meratakan daftar `HistoryScreen` ke item `[header | row]` di `ListView.builder` dengan filter SQL, menambah fast-path `ensureSeeded`, dan memindahkan `jsonDecode`/`JsonEncoder` ke `Isolate.run`.
- Menghapus dependensi `cupertino_icons` yang tidak terpakai dan menambahkan filter `packaging.jniLibs.excludes` untuk build single-ABI (`-Ptarget-platform=android-arm64`) sehingga `libdartjni.so` `x86_64` dan `armeabi-v7a` tidak ikut terbawa (APK arm64 20,15 MB -> 20,00 MB).

### Added
- Unit test kesamaan nilai model domain (`test/domain/models_equality_test.dart`), widget test `HeroProgressBar` tanpa `ClipRRect` dan patuh `disableAnimations` (`test/widgets/progress_bar_test.dart`).
- Unit test paritas query SQL vs fungsi `lib/domain` (`test/data/sql_domain_parity_test.dart`) dan test migrasi Drift `v1 -> v2` (`test/data/migration_test.dart`).

### Fixed
- Merapikan layout dialog `Impor cadangan` dengan tombol bertumpuk penuh berjarak tegas (`Gabungkan`, `Ganti semua`, `Batal`) dan menambahkan `actionsOverflowButtonSpacing` pada dialog lain agar tepi tombol tidak saling menempel di layar sempit.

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
