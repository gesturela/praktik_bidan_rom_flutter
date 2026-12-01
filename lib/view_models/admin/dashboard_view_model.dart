import '../../services/admin/dashboard_service.dart';
import '../base_view_model.dart';

// View cukup meng-import file ini untuk mendapatkan model datanya.
export '../../services/admin/dashboard_service.dart'
    show AdminDashboardData, KunjunganRingkas, StokMenipisItem, ItemProporsi;

/// View model halaman Dashboard Admin (views/admin/dashboard/index.dart).
///
/// Status dasar (sedangMemuat, adaError, pesanError, error) berasal dari
/// [BaseViewModel]. Tambahan di sini:
///  - [data]           : seluruh data dashboard (tidak pernah null)
///  - [sudahMemuat]    : true setelah pemuatan pertama berhasil. View memakainya
///                       untuk membedakan "memuat pertama kali" (skeleton) dari
///                       "menyegarkan" (data lama tetap tampil).
///  - [diperbaruiPada] : waktu data terakhir berhasil dimuat.
class AdminDashboardViewModel extends BaseViewModel {
  final DashboardService _service = DashboardService();

  AdminDashboardData _data = const AdminDashboardData();
  bool _sudahMemuat = false;
  DateTime? _diperbaruiPada;

  AdminDashboardData get data => _data;
  bool get sudahMemuat => _sudahMemuat;
  DateTime? get diperbaruiPada => _diperbaruiPada;

  /// Memuat (atau menyegarkan) data dashboard.
  /// Jika gagal, data lama dipertahankan dan [adaError] menjadi true.
  Future<void> muat() async {
    if (sedangMemuat) {
      return; // cegah permintaan ganda (mis. tarik-segarkan + tombol Perbarui)
    }

    await jalankan(() async {
      _data = await _service.ambil();
      _sudahMemuat = true;
      _diperbaruiPada = DateTime.now();
    });
  }
}