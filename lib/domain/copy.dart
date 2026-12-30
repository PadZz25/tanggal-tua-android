import 'models.dart';
import 'money.dart';

const Map<HomeStateKind, List<String>> mascotMessages = {
  HomeStateKind.normal: [
    'Masih aman. Satu es teh masih lolos sensor.',
    'Santai, jatah hari ini masih lumayan lega.',
    'Pelan-pelan aja, ritmemu lagi cakep.',
  ],
  HomeStateKind.fresh: [
    'Hari baru, jatah utuh. Mau ditahan sampai siang?',
    'Jatah hari ini masih utuh. Pakai buat yang paling kamu mau ya.',
  ],
  HomeStateKind.tanggalTua: [
    'Agak tipis nih. Mode pilih-pilih diaktifkan ya.',
    'Sisa dikit, tapi kita masih bisa bertahan bareng.',
  ],
  HomeStateKind.over: [
    'Lewat {overAmount} nih. Santai, besok kita atur ulang.',
    'Ups, kelewatan {overAmount}. Yang penting sudah dicatat jujur.',
  ],
  HomeStateKind.broke: [
    'Dompet lagi mode hemat ekstrem. Kita atur napas dulu ya.',
    'Saldo lagi kosong, bukan salahmu kok. Pelan-pelan kita isi lagi.',
  ],
  HomeStateKind.paydayNeeded: [
    'Tanggal kiriman lewat nih. Udah masuk? Sini dicatat.',
    'Saatnya update tanggal kiriman biar jatahmu hidup lagi.',
  ],
};

const List<String> _normalTapMessages = [
  'Eh, jangan dicolek mulu. Jatahmu masih aman kok.',
  'Hehe, geli. Tapi jajan tetap dipikir dulu ya.',
  'Aku koin, bukan tombol diskon, ya.',
  'Mau kopi? Intip sisa jatah dulu ya.',
  'Aman, aku cuma mantau sambil kedip.',
];

const Map<HomeStateKind, List<String>> mascotTapMessages = {
  HomeStateKind.normal: _normalTapMessages,
  HomeStateKind.fresh: _normalTapMessages,
  HomeStateKind.tanggalTua: [
    'Heh, dicolek tidak bikin saldo nambah lho.',
    'Mode hemat sedang bekerja. Tolong kerja samanya ya.',
    'Keringatanku keluar nih, tapi kita masih aman.',
  ],
  HomeStateKind.over: [
    'Duh, aku ikut deg-degan dikit. Besok kita kalem ya.',
    'Sudah dicatat aja sudah keren. Sisanya kita rapikan besok.',
    'Jangan panik, angka ini masih bisa kita kejar.',
  ],
  HomeStateKind.broke: [
    'Aku lagi rebahan dulu ya, tenagaku ikutan tipis.',
    'Colek boleh, traktir aku saldo juga boleh.',
    'Mode hemat total aktif. Fokus bertahan dulu aja.',
  ],
  HomeStateKind.paydayNeeded: [
    'Kalau kiriman udah masuk, kabari aku ya.',
    'Atur tanggal kiriman dulu yuk, biar aku bisa hitung lagi.',
  ],
};

const List<String> mascotCheerTapMessages = [
  'Masih heboh nih! Streak-mu lagi cakep banget.',
  'Biar koinnya loncat lagi, kamu memang rajin nyatat.',
];

int _hashDateString(String dateStr) {
  var hash = 0;
  for (var i = 0; i < dateStr.length; i++) {
    hash = ((hash * 31) + dateStr.codeUnitAt(i)) & 0xffffffff;
  }
  return hash;
}

String getMascotCopy({
  required HomeStateKind state,
  required String today,
  int remainingToday = 0,
}) {
  final templates = mascotMessages[state]!;
  final chosen = templates[_hashDateString(today) % templates.length];

  if (state == HomeStateKind.over) {
    final formatted = formatShort(remainingToday.abs(), withPrefix: true);
    return chosen.replaceAll('{overAmount}', formatted);
  }
  return chosen;
}

String getMascotTapCopy({
  required HomeStateKind state,
  required int tapIndex,
  bool isCelebrating = false,
}) {
  final list = isCelebrating
      ? mascotCheerTapMessages
      : mascotTapMessages[state]!;
  final safeIndex = tapIndex < 0 ? 0 : tapIndex;
  return list[safeIndex % list.length];
}

const Map<ParseErrorCode, String> parserHints = {
  ParseErrorCode.empty: 'Ketik pengeluaranmu, mis. kopi 18rb',
  ParseErrorCode.noAmount: 'Tambah nominal, mis. 10rb',
  ParseErrorCode.multipleAmounts: 'Catat satu per satu dulu ya',
  ParseErrorCode.outOfRange: 'Nominalnya di luar batas wajar',
  ParseErrorCode.invalidAmount: 'Nominalnya belum terbaca',
  ParseErrorCode.beforeOpeningDate:
      'Saldo awalmu dihitung mulai hari ini. Transaksi kemarin tidak perlu dicatat lagi.',
};

abstract final class UiStrings {
  static const appName = 'Tanggal Tua';
  static const tagline = 'Bertahan sampai kiriman berikutnya.';
  static const heroLabelNormal = 'Jatah hari ini';
  static const remainingBalanceLabel = 'Sisa uang';
  static const heroBadgeTanggalTua = 'Mode Tanggal Tua';
  static const quickSectionLabel = 'Catat cepat';
  static const todaySectionTitle = 'Hari ini';
  static const seeAllLink = 'Lihat semua';
  static const quickInputPlaceholder = 'Ketik: kopi 18rb';
  static const quickInputLabel = 'Catat transaksi cepat';
  static const undoButton = 'Batalkan';
  static const emptyToday = 'Belum ada catatan hari ini. Yuk catat yang pertama.';
  static const emptyHistory = 'Belum ada riwayat transaksi yang cocok.';
  static const emptySummary =
      'Belum ada catatan di periode ini. Yuk catat dulu.';
  static const summaryNoExpense = 'Belum ada pengeluaran';
  static const summaryTitle = 'Ringkasan';
  static const summaryPeriodWeek = 'Minggu';
  static const summaryPeriodMonth = 'Bulan';
  static const summaryTotalExpense = 'Total keluar';
  static const summaryTotalIncome = 'Total masuk';
  static const summaryNet = 'Selisih';
  static const summaryAvgPerDay = 'Rata-rata per hari';
  static const summaryCategoryTitle = 'Pengeluaran per kategori';
  static const summaryDailyTitle = 'Pengeluaran per hari';
  static const summaryInsightsEmpty =
      'Belum ada insight. Catat beberapa hari dulu, nanti muncul di sini.';
  static const privacySummary = 'Datamu hanya ada di perangkat ini.';
  static const deleteAllConfirm = 'Hapus semua data? Ini tidak bisa dibatalkan.';
  static const paydayPrompt = 'Kiriman sudah masuk? Catat';
  static const paydayRepeatLabel = 'Ulangi';
  static const paydayRepeatNone = 'Tidak';
  static const paydayRepeatWeekly = 'Tiap minggu';
  static const paydayRepeatMonthly = 'Tiap bulan';
  static const paydayWeekdayLabel = 'Hari kiriman';
  static const paydayWeeklyPreviewPrefix = 'Kiriman berikutnya:';
  static const paydayScheduleUpdated = 'Jadwal kiriman diperbarui';
  static const setNextPaydayCta = 'Atur kiriman berikutnya';
  static const recordIncomeCta = 'Catat pemasukan';
  static const savingsLockedMessage =
      'Transaksi ini terkait target tabungan. Kelola di versi web atau lewat cadangan data.';
  static const versionLabel = 'Versi 0.5.0+7';
}
