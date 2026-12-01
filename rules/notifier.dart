import 'package:flutter/material.dart';
import 'package:quickalert/quickalert.dart';
import 'package:toastification/toastification.dart';

import '../../app_theme.dart';

/// Pusat notifikasi aplikasi.
///
/// Toast (pesan kecil di pojok, hilang sendiri)  : toastification
///   Notifier.sukses(context, 'Data tersimpan');
///   Notifier.gagal(context, 'Gagal menyimpan');
///
/// Dialog konfirmasi (menunggu pilihan pengguna) : quickalert
///   final yakin = await Notifier.konfirmasiHapus(context, nama: 'Paracetamol');
///   if (yakin == true) { ... proses hapus ... }
///
/// Catatan: MaterialApp sudah dibungkus ToastificationWrapper di main.dart.
class Notifier {
  Notifier._();

  // ---------------------------------------------------------------------------
  // TOAST
  // ---------------------------------------------------------------------------

  /// Pesan berhasil (hijau).
  static void sukses(BuildContext context, String pesan) {
    _tampilkanToast(
      context: context,
      jenis: ToastificationType.success,
      judul: 'Berhasil',
      pesan: pesan,
    );
  }

  /// Pesan gagal (merah).
  static void gagal(BuildContext context, String pesan) {
    _tampilkanToast(
      context: context,
      jenis: ToastificationType.error,
      judul: 'Gagal',
      pesan: pesan,
      detik: 7, // pesan error perlu waktu baca lebih lama
    );
  }

  /// Pesan peringatan (kuning).
  static void peringatan(BuildContext context, String pesan) {
    _tampilkanToast(
      context: context,
      jenis: ToastificationType.warning,
      judul: 'Perhatian',
      pesan: pesan,
      detik: 5,
    );
  }

  /// Pesan informasi (biru).
  static void info(BuildContext context, String pesan) {
    _tampilkanToast(
      context: context,
      jenis: ToastificationType.info,
      judul: 'Informasi',
      pesan: pesan,
    );
  }

  /// Fungsi dasar yang dipakai keempat toast di atas.
  static void _tampilkanToast({
    required BuildContext context,
    required ToastificationType jenis,
    required String judul,
    required String pesan,
    int detik = 4,
  }) {
    toastification.show(
      context: context,
      type: jenis,
      style: ToastificationStyle.flat,
      title: Text(judul),
      description: Text(pesan),
      alignment: Alignment.topRight,
      autoCloseDuration: Duration(seconds: detik),
      borderRadius: AppRadius.lgAll,
      showProgressBar: false,
    );
  }

  // ---------------------------------------------------------------------------
  // DIALOG (QuickAlert)
  // ---------------------------------------------------------------------------

  /// Dialog sukses. Cocok untuk hasil penting, misalnya transaksi selesai.
  static Future<void> dialogSukses(
    BuildContext context, {
    String judul = 'Berhasil',
    required String pesan,
  }) async {
    await QuickAlert.show(
      context: context,
      type: QuickAlertType.success,
      title: judul,
      text: pesan,
      confirmBtnText: 'OK',
      confirmBtnColor: AppColors.success,
    );
  }

  /// Dialog gagal. Cocok untuk error yang harus dibaca pengguna.
  static Future<void> dialogGagal(
    BuildContext context, {
    String judul = 'Gagal',
    required String pesan,
  }) async {
    await QuickAlert.show(
      context: context,
      type: QuickAlertType.error,
      title: judul,
      text: pesan,
      confirmBtnText: 'Tutup',
      confirmBtnColor: AppColors.danger,
    );
  }

  /// Dialog konfirmasi umum (ya / tidak).
  /// Hasil: true jika pengguna menekan tombol konfirmasi, selain itu false.
  static Future<bool> konfirmasi(
    BuildContext context, {
    required String judul,
    required String pesan,
    String teksYa = 'Ya',
    String teksTidak = 'Batal',
    Color warnaYa = AppColors.info,
  }) async {
    bool hasil = false;

    await QuickAlert.show(
      context: context,
      type: QuickAlertType.confirm,
      title: judul,
      text: pesan,
      confirmBtnText: teksYa,
      cancelBtnText: teksTidak,
      confirmBtnColor: warnaYa,
      onConfirmBtnTap: () {
        hasil = true;
        Navigator.of(context, rootNavigator: true).pop(); // tutup dialog (root navigator)
      },
    );

    return hasil;
  }

  /// Konfirmasi hapus data. Hasil: true jika pengguna yakin ingin menghapus.
  static Future<bool> konfirmasiHapus(
    BuildContext context, {
    String? nama,
  }) {
    String pesan = 'Data yang dihapus tidak dapat dikembalikan.';
    if (nama != null && nama.isNotEmpty) {
      pesan = 'Hapus "$nama"? Data yang dihapus tidak dapat dikembalikan.';
    }

    return konfirmasi(
      context,
      judul: 'Hapus data?',
      pesan: pesan,
      teksYa: 'Hapus',
      teksTidak: 'Batal',
      warnaYa: AppColors.danger,
    );
  }
}