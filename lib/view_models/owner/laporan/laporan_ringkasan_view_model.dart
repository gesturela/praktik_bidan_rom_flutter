import '../../../services/owner/laporan/laporan_service.dart';
import '../../base_view_model.dart';

/// View model ringkasan laporan owner
/// (halaman views/owner/laporan/ringkasan/index.dart).
///
/// Memuat GET /owner/laporan/ringkasan lewat [LaporanService]. Data disimpan
/// apa adanya sebagai Map (tidak ada model tabel yang cocok untuk ringkasan).
///
/// Pemakaian di view:
///   Consumer<LaporanRingkasanViewModel>(
///     builder: (_, vm, __) => OwnerLaporanRingkasanIndex(
///       data: vm.data,
///       sedangMemuat: vm.sedangMemuat,
///       pesanError: vm.pesanError,
///       onCobaLagi: vm.muat,
///       onUbahPeriode: (dari, sampai) => vm.muat(dari: dari, sampai: sampai),
///     ),
///   )
class LaporanRingkasanViewModel extends BaseViewModel {
  final LaporanService _service = LaporanService();

  Map<String, dynamic>? _data;

  // Periode terakhir yang dipakai, supaya "Coba Lagi" memuat periode yang sama.
  String? _dari;
  String? _sampai;

  /// Data ringkasan apa adanya dari API. Null sebelum pernah berhasil dimuat.
  Map<String, dynamic>? get data => _data;

  /// Awal periode terakhir ('yyyy-MM-dd'), null = bawaan server.
  String? get dari => _dari;

  /// Akhir periode terakhir ('yyyy-MM-dd'), null = bawaan server.
  String? get sampai => _sampai;

  /// Memuat ringkasan.
  ///
  /// Bila [dari] / [sampai] diisi, periode disimpan lalu dipakai. Bila keduanya
  /// kosong, periode terakhir dipakai ulang (cocok untuk "Coba Lagi" dan
  /// tarik-untuk-segarkan).
  Future<void> muat({String? dari, String? sampai}) async {
    if (dari != null || sampai != null) {
      _dari = dari;
      _sampai = sampai;
    }

    await jalankan(() async {
      _data = await _service.ambilRingkasan(dari: _dari, sampai: _sampai);
    });
  }

  /// Alias yang lebih jelas untuk tarik-untuk-segarkan.
  Future<void> muatUlang() => muat();
}