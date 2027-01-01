# Changelog

All notable changes to Tanggal Tua Android are documented in this file.

The format follows Keep a Changelog, and this project uses Semantic Versioning (`versionName+versionCode`).

## [0.10.0] - 2027-01-01

Tahap 2 desain ulang setelah paritas (Pengaturan): halaman utama `Pengaturan` diringkas menjadi daftar menu 2 grup (`Keuangan` dan `Aplikasi`) tanpa paragraf panjang maupun nominal/data pribadi, dengan 6 halaman detail 1 tingkat (`Jadwal kiriman`, `Saldo & batas`, `Template cepat`, `Tampilan`, `Pengingat`, `Cadangan & data`). `Ringkasan`, skema SQLite (`schemaVersion: 3`), dan format cadangan JSON/CSV (`schemaVersion: 2`) tidak diubah.

### Added
- Helper domain murni `formatRelativeBackupAge` di `lib/domain/dates.dart` beserta unit test di `test/domain/dates_test.dart` untuk label ringkas usia cadangan (`Belum pernah`, `Hari ini`, `N hari lalu`).
- File `lib/features/settings/settings_detail_pages.dart` berisi 6 halaman detail 1 tingkat dengan kerangka bersama `_SettingsDetailScaffold` (tombol kembali bulat `44x44`, dismiss keyboard saat scroll, dan `AppToastOverlay` di tiap route aktif) serta tombol aksi responsif vertikal pada skala teks `>= 1.25x`.
- Test navigasi baru di `test/widgets/navigation_bar_test.dart` (CTA `Atur kiriman berikutnya` langsung ke `Jadwal kiriman` dan shortcut/notifikasi menutup halaman detail via `popUntil(isFirst)`) serta perluasan `test/widgets/settings_screen_test.dart` untuk alur seluruh menu, skala `1.3x`, dan teks penjelasan `Batas Mode Tanggal Tua`.

### Changed
- Halaman utama `Pengaturan` (`lib/features/settings/settings_screen.dart`) menampilkan 6 menu ringkas dengan ikon, judul pendek, dan nilai 1 baris tanpa nominal (`Saldo & batas` tidak menampilkan nilai di daftar menu), serta footer ringkas bermaskot Receh (`Tanggal Tua · Versi 0.10.0`, tanpa nomor build) dan `Offline, hanya di perangkat ini.`.
- Tautan `Atur kiriman berikutnya` dari `HeroCard` (`lib/features/home/home_screen.dart`) langsung membuka `PaydaySettingsPage` (`Jadwal kiriman`) sehingga tombol kembali langsung pulang ke `Beranda`.
- Penjelasan `Batas Mode Tanggal Tua` diselaraskan dengan logika domain di `lib/domain/allowance.dart`: aktif saat jatah awal harian di bawah angka batas, atau sisa hari ini tinggal 20% atau kurang.
- Peringatan aksi berisiko di `Cadangan & data` diperjelas: mode `Ganti semua` memakai aksen merah bata dengan peringatan langsung, berkas tidak terenkripsi tetap disebut, dialog `Ganti semua data?` dan panel konfirmasi inline `Hapus semua data` tetap utuh.

## [0.9.0] - 2027-01-01

Tahap 1 desain ulang setelah paritas (Beranda): navigasi bawah diringkas menjadi 3 tab (`Beranda`, `Riwayat`, `Ringkasan`), `Pengaturan` dibuka lewat ikon gerigi di header Beranda, kartu utama lebih fokus pada satu angka besar dengan rincian saat diketuk, maskot Receh tinggal satu di Beranda dengan kotak selebar isi kartu yang hanya menganimasikan tinggi, tombol nominal menempel di atas kolom ketik dengan tombol `+` yang dipin di kanan, koreksi jenis/kategori interaktif diingat per frasa setelah kata umum dibuang, dan tombol form manual membawa seluruh draf yang sedang diketik.

### Added
- Logika domain murni `lib/domain/parser/keyword_overrides.dart` (`overrideStopwords`, `extractOverridePhrase`, `matchKeywordOverride`, `matchRelaxedKeywordOverride`) dan perluasan `parse_quick_add.dart` (`overrides`, `matchCategoryForType`, `extractQuickAddDraft`, `phraseCandidate`, `hasUserNote`): prioritas awalan `+` eksplisit, (1) koreksi frasa penuh di input, (2) aturan kata kunci bawaan, (3) koreksi yang memuat semua kata bermakna input (paling baru bila seri), dan (4) `Lainnya`.
- Fokus kolom `QuickAddBar` dilepas otomatis saat membuka `Pengaturan`, form manual, atau berpindah tab sehingga keyboard tidak terbuka kembali tanpa diminta.
- Tabel Drift `keyword_overrides` (`schemaVersion` SQLite naik `2` ke `3` dengan migrasi aman tanpa menghapus data lama) dan CRUD di `TanggalTuaRepository` plus `keywordOverridesProvider`.
- Field opsional `keywordOverrides` pada ekspor/impor JSON (mode `merge` dan `replace`) dengan `schemaVersion` berkas cadangan tetap `2` agar tetap diterima web `1.1.0` dan tetap menerima berkas lama tanpa field tersebut.
- Chip koreksi `Keluar`/`Masuk` dan pemilih kategori 3 kolom saat nominal valid terdeteksi di `QuickAddBar`, menggantikan sementara chip nominal. Koreksi ikut tersimpan saat transaksi dikirim dan ikut batal saat pengguna menekan `Batalkan`.
- Tombol ikon form manual di sisi kiri kolom ketik yang membawa teks, nominal, jenis, dan kategori yang sedang diketik ke `TransactionSheet`, lalu membersihkan kolom ketik hanya bila transaksi berhasil disimpan.
- Unit & widget test baru: `test/domain/keyword_overrides_test.dart`, pengujian migrasi `v2` ke `v3` di `test/data/migration_test.dart`, pengujian ekspor/impor `keywordOverrides` dan berkas lama di `test/data/export_import_test.dart`, serta pembaruan `navigation_bar_test`, `hero_card_test`, `quick_add_bar_test`, `quick_chips_test`, `today_list_test`, `goals_integration_test`, `budgets_integration_test`, dan `widget_test`.

### Changed
- Navigasi bawah disederhanakan dari 4 tab menjadi 3 tab (`Beranda`, `Riwayat`, `Ringkasan`). `Pengaturan` menjadi route terpisah dengan tombol `Kembali` dan `AppToastOverlay` sendiri.
- Header Beranda menghapus ikon koin dan mengganti tombol `+` dengan ikon gerigi menuju `Pengaturan`. `onEditPayday` di `HeroCard` ikut membuka route `Pengaturan`.
- `HeroCard` menampilkan satu angka besar (`Jatah hari ini`), satu baris ringkas (`Sisa uang ... · N hari lagi`), dan chevron lipat. Rincian (`Jatah awal`, `Terpakai`, `Kiriman`, dan progress bar) muncul saat kartu diketuk.
- Kotak maskot Receh tetap selebar isi kartu dengan padding lebih ringkas (`8/6/12/6`) dan maskot `46 dp` tertambat di kiri atas. Teks pendek sejajar tengah, teks panjang tumbuh ke bawah tanpa titik tiga, tinggi beranimasi `220 ms`, dan teks crossfade `200 ms`. Keduanya dilewati penuh (`AnimatedSize`/`AnimatedSwitcher` tidak dipasang) saat `Remove animations` aktif agar tidak ada frame animasi maupun mutasi layout.
- Menghapus judul `"Catat cepat"`, baris `Target` di Beranda (tetap tersedia di `Ringkasan`), dan maskot kedua pada state kosong `Hari ini`.
- `QuickChips` menempel langsung di atas kolom ketik dengan area geser horizontal bergradasi tepi kanan yang ringan dan tombol `+` dipin di kanan agar tidak pernah terpotong.
- `AppToastOverlay` di Beranda dinaikkan ke `bottomOffset: 138` agar tetap berada di atas `QuickAddBar` yang menempel dengan baris chip.

## [0.8.0] - 2026-12-31

Rilis paritas akhir (`PA-11`, `PA-12`, layar pemulihan DB, dan perbaikan `lastExportAt`): pengingat harian lokal Android tanpa izin exact alarm (`flutter_local_notifications` mode inexact dengan penjadwalan slot mingguan agar lewati hari ini saat sudah mencatat dan tetap berjalan tanpa membuka app), prioritas banner tunggal di Beranda (`payday > reminder > budget > backup`), banner cadangan 30 hari, shortcut launcher statis (`Catat` dan `Ringkasan`), layar `LoadFailureScreen` dengan cadangan darurat `.sqlite` aman WAL (`VACUUM INTO`), serta perbaikan `lastExportAt` agar hanya diperbarui saat ekspor benar-benar berhasil.

### Added
- Logika domain murni `lib/domain/banners.dart` (`resolveActiveHomeBanner`, `shouldShowBackupReminder`, `shouldShowReminderBanner`) dan `lib/domain/reminder.dart` (`parseTimeParts`, `durationUntilReminderTime`, `ReminderScheduleSlot`, `allDailyReminderNotificationIds`, `computeDailyReminderSlots` dengan 7 slot mingguan atau 6 slot mingguan ditambah 4 cadangan sekali jalan saat melewati hari ini).
- Layanan notifikasi lokal Android `lib/services/reminder_notification_service.dart` (`daily_reminder` channel ID stabil dan payload JSON terstruktur `{"action":"quick_add","source":"daily_reminder"}` agar mudah diperluas untuk balas langsung nanti), bridge platform `lib/services/android_platform_service.dart`, serta konfigurasi manifest tanpa `SCHEDULE_EXACT_ALARM`/`USE_EXACT_ALARM` (`POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`, receiver boot/alarm, `coreLibraryDesugaring`, `compileSdk 37`).
- Shortcut launcher statis Android (`android/app/src/main/res/xml/shortcuts.xml`): `Catat` (membuka Beranda dan memfokuskan `QuickAddBar`) dan `Ringkasan` (membuka tab Ringkasan), ditangani baik cold launch maupun warm intent.
- Bagian `Pengingat` di `Pengaturan` (`Switch` aktif/mati yang baru meminta izin `POST_NOTIFICATIONS` saat diaktifkan, pemilih jam 24 jam, peringatan inline plus tombol `Buka pengaturan` bila izin ditolak).
- Banner pengingat harian dan banner cadangan 30 hari di Beranda dengan aturan satu banner aktif dalam satu waktu (`payday > reminder > budget > backup`).
- Layar pemulihan `LoadFailureScreen` (`lib/features/recovery/load_failure_screen.dart`) dan helper `lib/data/emergency_backup.dart` yang menggabungkan data `-wal` melalui `VACUUM INTO` ke berkas `.sqlite` mandiri (dengan fallback `wal_checkpoint(TRUNCATE)`).
- Unit dan widget test baru: `test/domain/banners_test.dart`, `test/domain/reminder_test.dart`, `test/data/emergency_backup_test.dart`, `test/services/reminder_notification_service_test.dart`, `test/widgets/home_banners_test.dart`, `test/widgets/reminder_settings_test.dart`, `test/widgets/shortcuts_and_recovery_test.dart`, serta tambahan pengujian `lastExportAt` di `test/data/export_import_test.dart`.

### Changed
- `exportAndShareJsonBackup` (`lib/services/backup_export_service.dart`) kini hanya memperbarui `lastExportAt` dan menghapus `backupSnoozeUntil` saat sheet bagikan mengembalikan `ShareResultStatus.success`, bukan saat dibatalkan.
- Inisialisasi integrasi platform Android (shortcut, notifikasi, preferensi tanggal tutup banner) dijalankan non-blocking setelah `bootstrap` selesai agar startup tetap cepat dan test widget di host non-Android tidak terhambat.
- Menambahkan dependency `flutter_local_notifications: ^23.2.0`, `timezone: ^0.11.2`, dan mempromosikan `sqlite3: ^3.9.5` sebagai dependency langsung untuk cadangan darurat WAL-safe.

## [0.7.0] - 2026-12-30

Penambahan fitur Target Tabungan (`PA-08`, `PA-09`, dan penyelarasan `PA-10`): halaman daftar `Target tabungan` (batas 3 target aktif + bagian `Selesai` + toggle arsip), halaman `Detail Target` dengan 2 tombol utama (`Sisihkan`, `Tarik`) dan menu titik tiga untuk aksi sekunder, info status dan saran setoran ringkas yang dapat diperluas, baris target aktif di `Beranda`, kartu `Target tabungan` di `Ringkasan`, serta toast `"Atur lewat halaman Target"` dengan tombol `"Buka"`. Tidak ada perubahan skema database (`schemaVersion: 2`), format cadangan JSON/CSV (`schemaVersion: 2`), maupun package eksternal.

### Added
- Logika domain murni `lib/domain/goals.dart` dan perluasan `lib/domain/savings.dart`: `computeGoalSaved`, `validateGoalDeposit`, `validateGoalWithdraw`, `canDeleteGoalTransaction`, `computeGoalMetrics` (status jalur `Lebih cepat`/`Di jalur`/`Sedikit tertinggal`, saran mingguan/bulanan dibulatkan ke atas kelipatan `Rp 1.000`, penanda `Agak berat` berbasis integer exact), `previewGoalDepositAllowance`, `detectGoalMilestone` (`25%`/`50%`/`75%`/`100%`), `computeHighestMilestoneReached`, `validateGoalInput`, `sortActiveGoals`, dan `pickPrimaryActiveGoal`, serta `copyWith`, `==`, dan `hashCode` pada `GoalRecord`.
- CRUD target tabungan atomik di `TanggalTuaRepository` (`watchAllGoals`, `watchGoalTransactions`, `createGoal` dengan batas 3 aktif, `updateGoal` yang menghitung ulang `lastMilestone`, `depositToGoal` tanpa menghapus penanda `no_spend` hari ini, `withdrawFromGoal`, `deleteGoalTransaction`, `completeGoalWithPurchase`, `hideCompletedGoal`, `archiveGoal` dengan pengembalian saldo otomatis, `deleteGoalPermanently` yang menolak status `completed`, dan `restoreDeletedGoalSnapshot` untuk undo), serta provider `goalsProvider`, `goalTransactionsProvider` (0 query saat belum ada target), `goalMetricsMapProvider`, dan `primaryActiveGoalProvider`.
- Layar `GoalsScreen` (`lib/features/goals/goals_screen.dart`), `GoalDetailScreen` (`lib/features/goals/goal_detail_screen.dart`), dan sheet aksi `lib/features/goals/goal_sheets.dart`: buat/ubah target, setor dengan pratinjau jatah harian, tarik dengan chip `Tarik semua`, konfirmasi 1 langkah `Pakai untuk beli`, arsipkan, hapus permanen, dan hapus riwayat setoran/penarikan ber-undo.
- Baris target aktif utama di bawah `Hari ini` pada `Beranda` dan kartu ringkas `Target tabungan` di bawah `Anggaran` pada `Ringkasan` (tetap tampil walau periode ringkasan kosong).
- Unit & widget test baru: `test/domain/goals_test.dart`, `test/widgets/goals_screen_test.dart`, `test/widgets/goal_detail_screen_test.dart`, `test/widgets/goals_integration_test.dart`, serta tambahan pengujian di `savings_test.dart`, `sql_domain_parity_test.dart`, `summary_screen_test.dart`, `history_screen_test.dart`, dan `transaction_sheet_test.dart`.

### Changed
- Perbedaan yang disengaja dari web `1.1.0`: di `Detail Target`, hanya `Sisihkan` dan `Tarik` yang tampil sebagai tombol utama, sementara `Pakai untuk beli`, `Ubah`, `Arsipkan`, dan `Hapus` dipindahkan ke menu titik tiga (`Menu target`).
- Strip status jalur dan kartu `Saran setoran` dibatasi maksimal 2 baris saat ringkas, dan rincian penuh (`Acuan hari ini`, estimasi mingguan/bulanan/harian, peringatan beban) baru muncul saat diketuk.
- Konfirmasi `Hapus permanen` menampilkan jumlah riwayat setoran/penarikan yang ikut terhapus beserta dampak pasti ke saldo utama, ditambah saran `Arsipkan` untuk target aktif.
- Menyederhanakan pesan transaksi tabungan terkunci (`PA-10`) menjadi `"Atur lewat halaman Target"` dengan tombol `"Buka"` yang membuka `GoalDetailScreen` terkait (tetap fail-closed tanpa `"Buka"` saat daftar target masih dimuat atau gagal dimuat).
- Toast `Sisihkan` yang menembus milestone tampil 2 baris (`"Disisihkan Rp X ke {Nama}\nTarget capai {M}%"`) sekaligus memicu bubble `cheer` dan `milestoneBurst` di maskot Beranda.

## [0.6.0] - 2026-12-30

Penambahan fitur Anggaran per Kategori (`PA-07`): halaman `Anggaran`, sheet tambah/ubah/hapus ber-undo, kartu ringkas 3 teratas di `Ringkasan`, banner peringatan di `Beranda`, toast ambang `80%`/`100%` saat mencatat transaksi baru, serta tata letak toast adaptif untuk pesan kombinasi panjang di layar `390 px` skala teks `1.3x`. Tidak ada perubahan skema database (`schemaVersion: 2`), format cadangan JSON/CSV (`schemaVersion: 2`), maupun package eksternal.

### Added
- Logika domain murni `lib/domain/budgets.dart`: evaluasi periode berjalan `week` (Senin sampai Minggu) dan `month` (tanggal 1 sampai akhir bulan) dengan ambang integer tepat (`spent * 5 >= amount * 4` untuk `hampir`, `spent >= amount` untuk `habis`), estimasi `perHari` dibulatkan ke bawah kelipatan `Rp 1.000`, urutan evaluasi (`ratio desc`, `spent desc`, `categoryId asc`), `getBudgetWindowRange`, `detectCrossing` (termasuk loncat `< 80%` ke `>= 100%`), `evaluateBudgetCrossingForNewTx`, dan `formatBudgetHomeAlert`.
- CRUD anggaran (`watchAllBudgets`, `upsertBudget` dengan validasi kategori pengeluaran biasa & nominal `1.000..1.000.000.000` serta mempertahankan `createdAt`, `deleteBudget` yang mengembalikan record terhapus, `restoreBudget`) dan query jendela ringan (`watchBudgetWindowExpenses`, `getBudgetWindowExpenses` memanfaatkan indeks `idx_transactions_type_date`) di `TanggalTuaRepository`, beserta provider `budgetsProvider`, `budgetWindowExpensesProvider` (0 query saat belum ada anggaran), `budgetEvaluationsProvider`, dan `budgetHomeAlertProvider`.
- Layar `BudgetsScreen` (`lib/features/budgets/budgets_screen.dart`) dan sheet `BudgetSheet` (`lib/features/budgets/budget_sheet.dart`) dengan pemilih kategori grid 3 kolom berikon bulat berwarna, segmented `Minggu | Bulan`, pratinjau nominal langsung, validasi inline, hapus ber-undo yang memulihkan `createdAt`/`updatedAt` asli, header responsif, dan `Semantics` tombol terpisah (`clickable=true`).
- Kartu ringkas `Anggaran` 3 teratas di bagian bawah `Ringkasan` (tetap tampil walau periode ringkasan kosong) dan banner peringatan anggaran di `Beranda` tepat di bawah `HeroCard` dengan prioritas banner tunggal `payday > budget`.
- Deteksi ambang anggaran `80%`/`100%` lewat `captureBudgetSnapshotBeforeSave` dan `runNewTransactionEffects` di `QuickAddBar`, `QuickChips`, serta tambah transaksi baru di `TransactionSheet` (tidak memicu saat mengubah transaksi lama).
- Unit & widget test baru: `test/domain/budgets_test.dart`, `test/widgets/budgets_screen_test.dart`, `test/widgets/budgets_integration_test.dart`, serta tambahan paritas SQL di `sql_domain_parity_test.dart`, kartu `Ringkasan` di `summary_screen_test.dart`, dan pengujian toast kombinasi `390 px` skala `1.3x` di `toast_and_mascot_test.dart`.

### Changed
- Menyederhanakan teks toast simpan menjadi `"Tersimpan · {catatan} {nominal}"` dengan satu baris pendek tambahan saat melewati ambang (`"Anggaran {Kategori} hampir habis"`, `"Anggaran {Kategori} lewat Rp X"`, atau `"Anggaran {Kategori} habis"`), menghapus teks streak harian serta kalimat `"Tidak apa-apa, kita pantau"` dari toast (milestone tetap tampil di bubble maskot `HeroCard` sambil mempertahankan tombol `Batalkan`).
- Menyederhanakan banner peringatan anggaran di `Beranda` agar menampilkan 1 anggaran paling kritis beserta `"+N lagi"` bila ada anggaran kritis lain.
- Menambahkan guard route-aware (`ModalRoute.of(context)?.isCurrent`) dan tata letak adaptif bertumpuk pada `AppToastOverlay` (`lib/widgets/app_toast.dart`) agar toast 2 baris tetap terbaca utuh tanpa overflow, dengan tombol `Batalkan` minimal `44x44` yang selalu dapat ditekan di layar `390 px` skala teks `1.3x`.
- Menambahkan `copyWith`, `==`, dan `hashCode` pada `BudgetRecord` di `lib/domain/models.dart`.

## [0.5.1] - 2026-12-30

Maskot Receh dibuat lebih ekspresif (jahil tapi ramah) tanpa menambah package baru atau animasi loop terus-menerus, serta perbaikan aksesibilitas `Semantics` pada pil streak di header Beranda. Tidak ada perubahan skema database (`schemaVersion: 2`) maupun format cadangan JSON.

### Added
- Reaksi ekspresif one-shot di `RecehMascot`: angguk senang saat menyimpan transaksi (`saveNod`, `380 ms`), loncat kecil dengan kedip `wink` saat bubble maskot diketuk (`tapHop`, `360 ms`), serta loncat dengan 5 koin mini beterbangan saat mencapai milestone streak (`milestoneBurst`, `650 ms`, digambar langsung di `Canvas` tanpa `Opacity` widget atau `saveLayer`).
- Perilaku diam ringan di `HeroCard` (`enableIdleBehavior: true`): berkedip ganti pose (`150 ms`, 2 frame) dan melirik dengan transisi pendek ter-eased (`120 ms` ke samping, tahan `480 ms`, `120 ms` kembali) lewat one-shot `Timer` berkala `5,2-7,2` detik. Otomatis berhenti saat tab tidak aktif (`TickerMode`), aplikasi ke background (`AppLifecycleState`), atau `disableAnimations` aktif.
- Ekspresi wajah ramah tanpa menyalahkan untuk kondisi `tanggalTua` (alis cemas tipis + tetes keringat biru muda + mulut datar bergelombang), `over` (mata melebar berkilau + tetes keringat + mulut `'o'`), dan `broke` (alis landai lemas empatik + pipi lembut + `z z` mungil).
- Interaksi ketuk di seluruh bubble maskot `HeroCard` (menampilkan kalimat jahil ramah bervariasi tanpa pengulangan beruntun, gugur saat state/tanggal berubah, dan memutar ulang `milestoneBurst` sambil tetap `cheer` selama perayaan aktif).
- Unit & widget test baru: `test/domain/copy_test.dart`, pengujian seluruh reaksi/idle/`disableAnimations` di `toast_and_mascot_test.dart`, pengujian ketuk bubble di `hero_card_test.dart`, dan pengujian `Semantics` pil streak di `streak_sheet_test.dart`.

### Changed
- Memperbarui kalimat status Hero dan menambahkan variasi kalimat ketuk ramah tanpa em dash (`lib/domain/copy.dart`).
- Memisahkan event reaksi maskot lewat `MascotReactionEvent` (`saveNod`, `tapHop`, `milestoneBurst`) di `mascotReactionTickProvider`.
- Menonaktifkan ripple `InkWell` pada bubble maskot ketika `disableAnimations` aktif.

### Fixed
- Menambahkan `container: true` pada `Semantics` di `_StreakPill` (`home_screen.dart`) agar TalkBack dan `uiautomator` memisahkan tombol `Streak mencatat N hari` dari judul `Tanggal Tua`.

## [0.5.0] - 2026-12-30

Penambahan fitur Streak Mencatat (`PA-06`), ekspresi maskot `cheer` dan `wink` (`PA-37`), efek perayaan milestone pasca-simpan, serta perapian struktur painter `RecehMascot` agar mudah diperluas di `0.5.1`. Tidak ada perubahan skema database (`schemaVersion: 2`) maupun format cadangan JSON.

### Added
- Logika domain murni `lib/domain/streak.dart`: perhitungan `currentStreak`, `longestStreak`, masa tenggang `isPendingToday`, kalender `last14Days`, milestone `[3, 7, 14, 30, 60, 100]` dengan reset baseline setelah streak putus, copy catatan pertama hari ini, copy milestone, copy streak putus, dan helper `canShowMascotCelebration`.
- Query SQL ringan `watchLoggedTransactionDates` / `getLoggedTransactionDates` (memanfaatkan indeks `idx_transactions_type_date`) dan CRUD `day_marks` (`watchDayMarks`, `markNoSpendDay`, `restoreDayMark`, `removeDayMark` yang mengembalikan record terhapus) di `TanggalTuaRepository`, serta provider `dayMarksProvider`, `loggedTransactionDatesProvider`, `streakProvider`, dan `mascotCelebrationProvider`.
- Ekspresi maskot baru `cheer` (mata lengkung ceria, 3 sinar koin, senyum lebar) dan `wink` (kedip satu mata) pada `MascotMood` dan `RecehMascot`.
- Pil streak `{N} hari` di header Beranda (`44 px`, `tabularFigures`, judul `Expanded` dengan `ellipsis`) dan bottom sheet `StreakSheet` (kalender 14 hari, status dinamis, tombol utama `"Catat transaksi"`, tombol sekunder `"Hari ini tidak ada pengeluaran"`, keterangan bantu, dan `"Batalkan penanda hari ini"`).
- Efek pasca-simpan `lib/features/transactions/post_save_effects.dart` yang terhubung di `QuickAddBar`, chip template cepat, `TransactionSheet`, dan `StreakSheet`: copy catatan pertama hari ini, perayaan milestone dengan undo yang mengembalikan `lastCelebratedStreak`, serta penghapusan otomatis penanda `no_spend` saat ada pengeluaran di tanggal yang sama (pulih kembali dengan `createdAt` asli saat `Batalkan`).
- Unit & widget test baru: `test/domain/streak_test.dart`, `test/widgets/streak_sheet_test.dart`, serta tambahan test di `toast_and_mascot_test.dart`, `sql_domain_parity_test.dart`, `hero_card_test.dart`, `quick_add_bar_test.dart`, dan `quick_chips_test.dart`.

### Changed
- Merapikan `_RecehPainter` di `lib/widgets/mascot.dart` menjadi helper terpisah (`_paintCoinBase`, `_paintEyes`, `_paintMouth`, `_paintCheeks`, `_paintAccents`) yang exhaustive pada `MascotMood` untuk memudahkan perluasan ekspresi di `0.5.1`.
- Perayaan `MascotCelebration` (`cheer` + pesan milestone di `HeroCard`) gugur otomatis saat transaksi berikutnya disimpan (kecuali mencapai milestone baru), saat hari berganti (dicek di `app.dart` pada timer tengah malam dan saat app kembali ke foreground), atau saat Hero masuk ke state `over`, `broke`, maupun `paydayNeeded`.
- Mengubah `_BalanceLine` pada `HeroCard` dari `Row` menjadi `Wrap` agar tidak overflow di lebar `390 px` pada skala teks `1.3x`.

## [0.4.0] - 2026-12-30

Penambahan tab ke-4 `Ringkasan` (ringkasan mingguan & bulanan, chart donut & batang harian, insight aturan `R1-R4`), chip filter kategori & rentang tanggal di `Riwayat`, token warna chart (`PA-36`), serta penyeragaman penuh perlakuan transaksi tabungan yatim di Beranda, Riwayat, Ringkasan, Insight, dan ekspor CSV.

### Added
- Tab navigasi ke-4 `Ringkasan` (`PA-01`, `PA-02`) dengan segmented `Minggu | Bulan`, navigator periode `< | label | >` yang dibatasi `openingDate..today`, kartu angka 2 kolom (`Total keluar`, `Total masuk`, `Selisih`, `Rata-rata per hari`, baris kondisional `Ditabung`, dan kalimat perbandingan adil hari-yang-sama), serta state kosong bermaskot.
- `CategoryDonutChart` (`PA-03`) berbasis `CustomPainter` ringan (`180 px`, tebal `26 px`, celah `2 px`, `RepaintBoundary`, patuh `disableAnimations`) beserta legenda yang saat diketuk membuka tab `Riwayat` terfilter kategori dan rentang tanggal.
- `DailyExpenseChart` (`PA-04`) berbasis `CustomPainter` ringan (7 batang `Sen-Min` untuk Minggu atau semua hari berlabel `1, 5, 10, 15, 20, 25, 30` untuk Bulan, kotak putus-putus hari depan, pil `4 px` hari nol) dengan interaksi tap dan geser horizontal tanpa mengganggu scroll vertikal.
- Logika `lib/domain/summary.dart`, `lib/domain/insights.dart` (`R4 -> R1 maks 2 -> R2 -> R3`, maks 3 item), dan `InsightsCard` (`PA-05`) dengan panel `"Kenapa muncul?"` (`formatFull`).
- Filter SQL opsional kategori & rentang tanggal (`watchTransactionsInDateRange` dan `watchTransactions` dengan fallback `cat-lainnya-expense`/`cat-lainnya-income`) serta chip hapus filter `"{Kategori} · {Rentang} ×"` di `Riwayat` (`PA-31`).
- Token warna chart 9 kategori (`chartColors`) dan status anggaran (`statusHampir`, `statusHampirBg`, `statusHabisBg`) di `AppColors` (`PA-36`) dengan test kontras WCAG `>= 3:1` / `>= 4,5:1`.
- Unit & widget test baru: `chart_contrast_test.dart`, `summary_test.dart`, `insights_test.dart`, `summary_screen_test.dart`, serta tambahan paritas SQL & benchmark 1.000 transaksi di `sql_domain_parity_test.dart`.

### Changed
- Menyamakan perlakuan transaksi tabungan yatim (`isLinkedGoalTransaction`, fail-closed saat data target belum/gagal dimuat) di `computeBalances` / `watchBalances` (`spentToday` Beranda), kolom `linked` pada `exportToCsv`, `Ringkasan`, dan `Insight`. Format JSON backup (`exportToJson`) tetap menyimpan `goalId` mentah agar kompatibel penuh dengan web.
- Memperbarui tautan `"Atur kiriman berikutnya"` di `HomeScreen` agar tetap mengarah ke tab `Pengaturan` (kini indeks `3`).

## [0.3.0] - 2026-12-30

Penyelarasan alur Onboarding, form `TransactionSheet`, layar `Riwayat`, layar `Pengaturan` inline, perlindungan transaksi tabungan yatim (`PA-10`), serta timer pergantian hari tengah malam (`PA-35`) agar setara dengan versi web `1.1.0`.

### Changed
- Onboarding diselaraskan menjadi 4 layar (saldo awal dengan preset nominal `300rb`/`500rb`/`850rb`/`1,5jt`, jadwal kiriman bulanan/mingguan lewat `PaydayScheduleControl`, kartu tema radio, dan pratinjau jatah harian).
- `CategoryIconBadge` diubah menjadi bulat penuh dengan dukungan ikon koreksi saldo (`tune`).
- `TransactionSheet` diselaraskan: default kategori `Makan` (pengeluaran) / `Kiriman ortu` (pemasukan), catatan kosong terisi otomatis dari nama kategori, tombol tutup `X`, grid kategori 3 kolom tanpa elipsis agar seluruh nama terbaca penuh, baris aksi `Hapus | Batal | Simpan` yang adaptif (`Wrap`) untuk mencegah overflow, serta dukungan ubah dan hapus transaksi `adjustment` dengan tetap mempertahankan tanda negatif/positif.
- `Riwayat` memakai header solid dengan tombol `"+ Tambah"`, menyertakan transaksi `adjustment` pada filter `Keluar`/`Masuk`, menghapus gesture swipe `Dismissible`, menggantinya dengan tombol ikon tong sampah `44x44` dengan undo `5` detik, dan menampilkan CTA di kartu kosong.
- `Pengaturan` beralih ke kontrol inline: tema (`AppSegmentedVariant.primaryChecked`), jadwal kiriman mingguan/bulanan/tidak berulang, koreksi saldo inline dengan validasi nominal negatif dan toast saat selisih nol, kartu inline `Batas Mode Tanggal Tua` (`PA-34`) tepat di bawah koreksi saldo, template catat cepat (template baru masuk di paling atas, info `dipakai Nx`, tombol urut/ubah/hapus dengan undo `restoreTemplate`), label `Cadangan terakhir`, nama berkas CSV `tanggal-tua-transaksi-YYYY-MM-DD.csv`, pilihan mode impor inline dengan dialog konfirmasi wajib untuk `Ganti semua`, panel konfirmasi inline `Hapus semua data`, dan kartu `Tentang` bermaskot Receh.
- Seluruh notifikasi di Pengaturan kini lewat `toastProvider`.

### Added
- Perlindungan `PA-10` (fail-closed): transaksi ber-`goalId` tetap terkunci selama `goalIdsProvider` masih dimuat atau gagal dimuat, dan baru bisa diedit/dihapus (dengan membersihkan `goalId`) jika target aslinya benar-benar sudah tidak ada.
- `PA-35`: `clockProvider`, timer pergantian hari tengah malam di `TanggalTuaApp`, dan cek ulang tanggal saat aplikasi kembali ke foreground (`AppLifecycleState.resumed`) untuk memperbarui `todayProvider` dan menjalankan `rollPayday` otomatis.
- Komponen `PaydayScheduleControl` dan varian gaya pada `AppSegmentedControl`.
- Unit/widget test baru: `payday_schedule_control_test.dart`, `onboarding_screen_test.dart`, `transaction_sheet_test.dart`, `history_screen_test.dart`, `settings_screen_test.dart`, `app_midnight_test.dart`, serta pembaruan `savings_test.dart`, `dates_test.dart`, `sql_domain_parity_test.dart`, dan `import_dialog_test.dart`.

## [0.2.0] - 2026-12-29

Penyelarasan tampilan dan interaksi Beranda, input cepat, toast, serta gaya bar navigasi bawah agar setara dengan versi web `1.1.0` sambil menjaga optimasi performa `0.1.1`.

### Changed
- Gaya bar navigasi bawah: tinggi `64`, border atas `1 px`, indikator stadium, ikon `Riwayat` memakai jam (`schedule`), dan label `11 px` (`w800` aktif / `w700` nonaktif). Tab ke-4 `Ringkasan` menyusul di `0.4.0`.
- `QuickAddBar` diubah menjadi kapsul mengambang (`56 px`, radius `28`, tombol kirim bulat `44x44`), hint error dipindah ke bawah kapsul, fokus dilepas setelah kirim, dan bar navigasi bawah disembunyikan saat keyboard terbuka.
- `Toast` global melayang `5` detik di atas `QuickAddBar` (tidak menutupi input cepat) dengan format `"Tersimpan · ..."`, `"Diperbarui · ..."`, dan `"Dihapus · ..."`.
- `HeroCard` diselaraskan untuk seluruh 6 state (`normal`, `fresh`, `tanggal-tua`, `over`, `broke`, `payday-needed`): banner kiriman kuning dipindah ke dalam Hero, pil kuning `"Mode Tanggal Tua"` + chip singkat, state `broke` menampilkan `"Rp 0"` dan tombol `"Catat pemasukan"`, state `payday-needed` mengurutkan `"Atur kiriman berikutnya"` di atas, kerning koma dipersempit, `HeroProgressBar` tinggi `10` (`300 ms`), dan mood maskot header dinamis.
- `QuickChips` memakai `Wrap` agar tidak terpotong di layar `390 px`, format `"Kopi 12rb"` tanpa `Rp`/`·`, dan tombol tambah bulat garis putus-putus ikon `+`.
- `TodayList` memindahkan judul `"Hari ini"` + `"Lihat semua"` ke luar kartu, menampilkan maskot kosong di tengah, jam `HH.mm`, divider antar baris, badge `"Tabungan"`, dan nominal `formatShort`.

### Added
- Pil pratinjau langsung (`livePreview`) di atas `QuickAddBar` yang menampilkan kategori serta tanda `+` untuk pemasukan dan nominal tanpa `+` untuk pengeluaran (terisolasi lewat `ValueListenableBuilder`).
- Animasi count-up ringan `380 ms` (`Curves.easeOutCubic`) pada angka `HeroCard` di dalam `RepaintBoundary` yang selalu berakhir tepat di nilai akhir saat ada transaksi cepat berurutan dan mati saat `disableAnimations` aktif.
- Reaksi scale one-shot `1.0 -> 1.1 -> 1.0` (`320 ms`) pada maskot Receh saat transaksi disimpan (mati saat `disableAnimations` aktif).
- Widget test baru: `navigation_bar_test.dart`, `toast_and_mascot_test.dart`, `hero_card_test.dart`, `quick_chips_test.dart`, dan `quick_add_bar_test.dart`, serta `today_list_test.dart`.

### Fixed
- Undo chip `Catat cepat` kini dijalankan atomik (`applyTemplateQuickTap` / `revertTemplateQuickTap`) sehingga saldo dan `usageCount` template sama-sama kembali ke nilai semula.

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
