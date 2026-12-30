import 'models.dart';
import 'money.dart';

const Map<HomeStateKind, List<String>> mascotMessages = {
  HomeStateKind.normal: [
    'Masih aman. Satu kopi lagi masih boleh.',
    'Santai, jatah hari ini masih longgar.',
    'Pelan-pelan aja, kamu di jalur.',
  ],
  HomeStateKind.fresh: ['Hari baru, jatah penuh. Yuk jajan seperlunya.'],
  HomeStateKind.tanggalTua: [
    'Tanggal tua nih. Tarik napas, kita atur bareng.',
    'Sisa dikit, tapi masih cukup kalau dipilih-pilih.',
  ],
  HomeStateKind.over: [
    'Hari ini lewat {overAmount}. Tenang, jatah besok kita sesuaikan.',
  ],
  HomeStateKind.broke: ['Dompet lagi kosong. Kita cari jalan pelan-pelan.'],
  HomeStateKind.paydayNeeded: [
    'Kiriman udah masuk? Catat dulu biar jatahnya akurat.',
  ],
};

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
