import '../../services/owner/dashboard_service.dart';
import '../base_view_model.dart';

/// View model dashboard owner (read-only).
///
/// View hanya membaca: data, periode, diperbaruiPada, sedangMemuat, adaError,
/// pesanError. Aksi: muat() dan gantiPeriode().
class OwnerDashboardViewModel extends BaseViewModel {
  final OwnerDashboardService _service = OwnerDashboardService();

  /// null = belum pernah berhasil dimuat.
  OwnerDashboardData? data;

  /// Rentang grafik tren: 7 atau 30 hari.
  int periode = 7;

  /// Waktu terakhir data berhasil dimuat.
  DateTime? diperbaruiPada;

  Future<void> muat() async {
    await jalankan(() async {
      data = await _service.ambil(periode: periode);
      diperbaruiPada = DateTime.now();
    });
  }

  Future<void> gantiPeriode(int hari) async {
    if (hari == periode) {
      return;
    }
    periode = hari;
    await muat();
  }
}