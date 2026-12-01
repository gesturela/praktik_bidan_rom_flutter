import '../../models/jenis_imunisasi_model.dart';
import '../../models/pemberian_imunisasi_model.dart';
import '../../services/bidan/imunisasi_service.dart';
import '../base_view_model.dart';

// Getter namaPasien / namaImunisasi / tanggal untuk PemberianImunisasiModel
// ikut tersedia di semua view yang meng-import view model ini.
export '../../services/bidan/imunisasi_service.dart' show InfoPemberianImunisasi;

/// Satu pilihan pada dropdown pemeriksaan (id + teks). Hanya tipe ringan
/// untuk tampilan, BUKAN model tabel, sehingga folder models tidak berubah.
typedef PilihanPemeriksaan = ({int id, String label});

/// View model Pemberian Imunisasi (peran Bidan).
/// Dipakai oleh index.dart, create.dart, edit.dart, dan show.dart.
///
/// Mewarisi dari BaseViewModel: sedangMemuat, sedangMenyimpan, adaError,
/// pesanError, error, kesalahanUntuk('kolom'), bersihkanError().
class BidanImunisasiViewModel extends BaseViewModel {
  final BidanImunisasiService _service = BidanImunisasiService();

  // ---------------------------------------------------------------------------
  // STATE
  // ---------------------------------------------------------------------------

  // ---- Daftar (index.dart)
  List<PemberianImunisasiModel> daftar = [];
  int halamanSekarang = 1;
  int halamanTerakhir = 1;
  int perHalaman = 0;
  int total = 0;

  // ---- Detail (show.dart & edit.dart)
  PemberianImunisasiModel? detail;

  // ---- Referensi (create.dart)
  List<JenisImunisasiModel> daftarJenis = [];
  List<PilihanPemeriksaan> daftarPemeriksaan = [];

  /// Penanda permintaan terbaru. Jawaban permintaan lama (mis. pencarian
  /// yang sudah diganti) dibuang agar tidak menimpa hasil yang lebih baru.
  int _nomorPermintaan = 0;

  bool get adaHalamanBerikutnya => halamanSekarang < halamanTerakhir;

  // ---------------------------------------------------------------------------
  // KPI (index.dart)
  // ---------------------------------------------------------------------------

  /// Total seluruh data menurut server (bukan hanya halaman ini).
  int get totalData => total;

  /// Jumlah pemberian pada bulan berjalan, dihitung dari halaman yang dimuat.
  int get jumlahBulanIni {
    final DateTime sekarang = DateTime.now();
    int jumlah = 0;
    for (final item in daftar) {
      final DateTime? t = item.tanggal;
      if (t != null && t.year == sekarang.year && t.month == sekarang.month) {
        jumlah++;
      }
    }
    return jumlah;
  }

  /// Jumlah harga seluruh baris pada halaman yang dimuat.
  num get totalNilai {
    num jumlah = 0;
    for (final item in daftar) {
      jumlah += item.harga;
    }
    return jumlah;
  }

  /// Nama imunisasi yang paling sering muncul pada halaman yang dimuat.
  /// Null jika daftar kosong.
  String? get jenisTerbanyak {
    final Map<String, int> hitung = {};
    String? terbanyak;
    int terbesar = 0;

    for (final item in daftar) {
      final String nama = item.namaImunisasi;
      final int jumlah = (hitung[nama] ?? 0) + 1;
      hitung[nama] = jumlah;
      if (jumlah > terbesar) {
        terbesar = jumlah;
        terbanyak = nama;
      }
    }
    return terbanyak;
  }

  // ---------------------------------------------------------------------------
  // MEMUAT DATA
  // ---------------------------------------------------------------------------

  /// Memuat satu halaman daftar. [cari] kosong = tanpa pencarian.
  Future<void> muat({
    int halaman = 1,
    String cari = '',
    String? pemeriksaanId,
  }) async {
    final int nomor = ++_nomorPermintaan;

    await jalankan(() async {
      final hasil = await _service.ambilHalaman(
        halaman: halaman,
        cari: cari,
        pemeriksaanId: pemeriksaanId,
      );
      if (nomor != _nomorPermintaan) {
        return; // sudah ada permintaan yang lebih baru
      }

      daftar = hasil.data;
      halamanSekarang = hasil.halamanSekarang;
      halamanTerakhir = hasil.halamanTerakhir;
      perHalaman = hasil.perHalaman;
      total = hasil.total;
    });
  }

  /// Memuat satu data untuk halaman detail / ubah.
  Future<void> muatDetail({
    required String pemeriksaanId,
    required String jenisImunisasiId,
  }) async {
    detail = null;

    await jalankan(() async {
      detail = await _service.ambilSatu(pemeriksaanId, jenisImunisasiId);
    });
  }

  /// Memuat dropdown untuk form tambah.
  /// Jika [pemeriksaanId] terisi (kolom dikunci), kegagalan memuat daftar
  /// pemeriksaan tidak menggagalkan form: labelnya jatuh ke "Pemeriksaan #id".
  Future<void> muatReferensi({String? pemeriksaanId}) async {
    await jalankan(() async {
      final bool terkunci = pemeriksaanId != null && pemeriksaanId.isNotEmpty;

      daftarJenis = await _service.ambilJenis();

      List<Map<String, dynamic>> mentah = [];
      try {
        mentah = await _service.ambilPemeriksaan();
      } catch (_) {
        if (!terkunci) {
          rethrow;
        }
      }

      final List<PilihanPemeriksaan> pilihan = [];
      for (final m in mentah) {
        final int? id = _keInt(m['id']);
        if (id != null) {
          pilihan.add((id: id, label: _labelPemeriksaan(id, m)));
        }
      }

      // Pastikan pemeriksaan yang dikunci selalu ada di daftar.
      if (terkunci) {
        final int? idKunci = int.tryParse(pemeriksaanId);
        if (idKunci != null) {
          bool ada = false;
          for (final p in pilihan) {
            if (p.id == idKunci) {
              ada = true;
            }
          }
          if (!ada) {
            pilihan.insert(0, (id: idKunci, label: 'Pemeriksaan #$idKunci'));
          }
        }
      }

      daftarPemeriksaan = pilihan;
    });
  }

  // ---------------------------------------------------------------------------
  // MENGIRIM DATA
  // ---------------------------------------------------------------------------

  /// Tambah. Kunci data: pemeriksaan_id, jenis_imunisasi_id, dosis_ke, harga.
  /// true = berhasil.
  Future<bool> simpan(Map<String, dynamic> data) {
    return kirim(() => _service.tambah(data));
  }

  /// Ubah. Kunci data: dosis_ke, harga. true = berhasil.
  Future<bool> ubah(
    String pemeriksaanId,
    String jenisImunisasiId,
    Map<String, dynamic> data,
  ) {
    return kirim(() => _service.ubah(pemeriksaanId, jenisImunisasiId, data));
  }

  /// Hapus. true = berhasil (data juga dibuang dari daftar lokal).
  Future<bool> hapus(PemberianImunisasiModel item) async {
    final bool berhasil = await kirim(
      () => _service.hapus(
        item.pemeriksaanId.toString(),
        item.jenisImunisasiId.toString(),
      ),
    );

    if (berhasil) {
      daftar = daftar
          .where((d) =>
              d.pemeriksaanId != item.pemeriksaanId ||
              d.jenisImunisasiId != item.jenisImunisasiId)
          .toList();
      if (total > 0) {
        total = total - 1;
      }
      detail = null;
      notifyListeners();
    }
    return berhasil;
  }

  // ---------------------------------------------------------------------------
  // FUNGSI BANTU
  // ---------------------------------------------------------------------------

  int? _keInt(dynamic nilai) {
    if (nilai is int) {
      return nilai;
    }
    if (nilai is String) {
      return int.tryParse(nilai);
    }
    return null;
  }

  /// "#12 - Siti Aminah (5 Nov 2026)". Bagian yang tidak ada dilewati.
  String _labelPemeriksaan(int id, Map<String, dynamic> m) {
    dynamic nama = m['nama_pasien'];
    if (nama == null && m['pasien'] is Map) {
      nama = (m['pasien'] as Map)['nama'];
    }
    final dynamic tanggal = m['tanggal'] ?? m['tanggal_kunjungan'];

    String label = '#$id';
    if (nama is String && nama.isNotEmpty) {
      label = '$label - $nama';
    }
    if (tanggal is String && tanggal.isNotEmpty) {
      label = '$label (${tanggal.split('T').first})';
    }
    return label;
  }
}