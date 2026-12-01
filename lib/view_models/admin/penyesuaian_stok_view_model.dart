import '../../models/penyesuaian_stok_model.dart';
import '../../services/admin/penyesuaian_stok_service.dart';
import '../base_view_model.dart';

/// View model Penyesuaian Stok (ADMIN, read-only).
///
/// Dipakai oleh:
///   views/admin/penyesuaian_stok/index.dart  -> muat(), cari(), halamanBerikutnya()...
///   views/admin/penyesuaian_stok/show.dart   -> muatDetail(id), detail
///
/// Contoh di view index:
///   final vm = context.watch<PenyesuaianStokViewModel>();
///   if (vm.sedangMemuat) ...skeleton...
///   if (vm.adaError)     ...Text(vm.pesanError!)...
///   ListView(children: [for (final p in vm.daftar) ...])
///   Text('Halaman ${vm.halamanSekarang} dari ${vm.halamanTerakhir} - Total ${vm.total} data')
class PenyesuaianStokViewModel extends BaseViewModel {
  final PenyesuaianStokService _service = PenyesuaianStokService();

  // ---------------------------------------------------------------------------
  // STATE DAFTAR
  // ---------------------------------------------------------------------------

  List<PenyesuaianStokModel> daftar = [];

  int halamanSekarang = 1;
  int halamanTerakhir = 1;
  int perHalaman = 0;
  int total = 0;

  String kataCari = '';
  String? filterObatId;

  bool get adaHalamanBerikutnya => halamanSekarang < halamanTerakhir;
  bool get adaHalamanSebelumnya => halamanSekarang > 1;

  /// true jika tidak ada data (dan tidak sedang memuat / error) -> tampilkan empty state.
  bool get kosong => daftar.isEmpty && !sedangMemuat && !adaError;

  // ---------------------------------------------------------------------------
  // STATE DETAIL
  // ---------------------------------------------------------------------------

  PenyesuaianStokModel? detail;

  // ---------------------------------------------------------------------------
  // DAFTAR
  // ---------------------------------------------------------------------------

  /// Memuat satu halaman daftar memakai kata cari & filter yang sedang aktif.
  Future<void> muat({int halaman = 1}) async {
    await jalankan(() async {
      final hasil = await _service.ambilSemua(
        halaman: halaman,
        cari: kataCari,
        obatId: filterObatId,
      );

      daftar = hasil.data;
      halamanSekarang = hasil.halamanSekarang;
      halamanTerakhir = hasil.halamanTerakhir;
      perHalaman = hasil.perHalaman;
      total = hasil.total;
    });
  }

  /// Ganti kata pencarian, kembali ke halaman 1.
  /// (Debounce dilakukan di view, mis. 400 ms setelah berhenti mengetik.)
  Future<void> cari(String kata) {
    kataCari = kata.trim();
    return muat(halaman: 1);
  }

  /// Filter satu obat (null = semua obat), kembali ke halaman 1.
  Future<void> filterObat(String? obatId) {
    filterObatId = obatId;
    return muat(halaman: 1);
  }

  Future<void> halamanBerikutnya() async {
    if (adaHalamanBerikutnya) {
      await muat(halaman: halamanSekarang + 1);
    }
  }

  Future<void> halamanSebelumnya() async {
    if (adaHalamanSebelumnya) {
      await muat(halaman: halamanSekarang - 1);
    }
  }

  /// Tarik-untuk-segarkan: muat ulang halaman yang sedang dibuka.
  Future<void> segarkan() => muat(halaman: halamanSekarang);

  // ---------------------------------------------------------------------------
  // DETAIL
  // ---------------------------------------------------------------------------

  /// Memuat satu data untuk halaman show.
  /// Data lama dikosongkan dulu supaya tidak sempat tampil data id sebelumnya.
  Future<void> muatDetail(String id) async {
    detail = null;
    await jalankan(() async {
      detail = await _service.ambilSatu(id);
    });
  }
}