import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/pemeriksaan_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/bidan/pemeriksaan_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// HALAMAN UBAH PEMERIKSAAN (PERAN BIDAN)
//
// Lokasi : lib/views/bidan/pemeriksaan/edit.dart
// Route  : AppRoutes.bidanPemeriksaanEdit  (/bidan/pemeriksaan/:id/edit)
//          Dibungkus BidanLayout lewat ShellRoute.
//
// Susunan halaman (mengikuti CRUD_DESIGN.md bagian 4A, semua full-width):
//   1. Header         : tombol kembali, judul, deskripsi, catatan "* wajib"
//   2. Ringkasan galat: muncul bila ada isian yang belum benar
//   3. Kartu form     : (1) Kunjungan (hanya baca)  (2) Tanda vital
//                       (3) Keluhan & diagnosa      (4) Jadwal kontrol
//   4. Bar aksi       : Batal + Simpan Perubahan, menempel di bawah layar
//
// Perbedaan dengan halaman Tambah:
//   - Kunjungan TIDAK bisa diganti (1 kunjungan = 1 pemeriksaan, kunci unik
//     uq_pemeriksaan_kunjungan), jadi ditampilkan sebagai kartu hanya-baca.
//   - Form terisi otomatis dari data tersimpan.
//   - "Simpan" hanya aktif bila ada perubahan nyata (mencegah kirim sia-sia).
//   - Tanggal kontrol lama yang sudah lewat tidak dianggap salah selama
//     tidak diubah.
//
// Prinsip UI/UX yang diterapkan:
//   - Visibilitas status sistem : skeleton saat memuat, spinner di tombol Simpan
//   - Pencegahan error          : pembatas rentang angka, keyboard sesuai jenis
//                                 data, validasi sebelum kirim, tombol nonaktif
//                                 saat menyimpan (cegah dobel kirim)
//   - Pemulihan error           : pesan spesifik di bawah kolom, fokus & gulir
//                                 ke kolom salah pertama, galat server (422)
//                                 ditempel ke kolom yang tepat, tombol "Coba
//                                 Lagi" bila data gagal dimuat
//   - Kontrol pengguna          : konfirmasi bila keluar saat ada perubahan
//                                 yang belum disimpan
//   - Konsistensi               : komponen & warna sama dengan create.dart
//   - Aksesibilitas             : warna bukan satu-satunya penanda (ikon+teks),
//                                 target sentuh >= 44 dp, label Semantics,
//                                 hormati Reduce Motion, kontras per mode
//
// KONTRAK VIEW MODEL (view_models/bidan/pemeriksaan_view_model.dart)
// Halaman ini hanya MEMBACA / MEMANGGIL anggota berikut:
//
//   // dari BaseViewModel
//   bool sedangMemuat;  bool sedangMenyimpan;  bool adaError;
//   String? pesanError;  ApiException? error;
//   String? kesalahanUntuk(String field);  void bersihkanError();
//
//   // milik PemeriksaanViewModel (TAMBAHAN untuk halaman edit)
//   PemeriksaanModel? detail;
//       // satu pemeriksaan yang sedang dibuka. Contoh isi muat:
//       //   Future<bool> muatDetail(String id) =>
//       //       jalankan(() async { detail = await _service.ambil(id); });
//   Future<bool> muatDetail(String id);
//   Future<bool> ubah(String id, Map<String, dynamic> data);  // true = berhasil
//       // data berisi kunci kolom SQL: berat_badan_kg, tinggi_badan_cm,
//       // tekanan_sistolik, tekanan_diastolik, keluhan_utama, riwayat_sakit,
//       // diagnosa, kontrol_berikutnya (yyyy-MM-dd atau null).
//       // kunjungan_id TIDAK dikirim (tidak boleh diganti).
//       // Contoh: kirim(() => _service.ubah(id, data));
//
// Jika view model disediakan di router (bukan di sini), hapus
// ChangeNotifierProvider di BidanPemeriksaanEdit dan kembalikan _Halaman().
// =============================================================================

class BidanPemeriksaanEdit extends StatelessWidget {
  /// Dari path /bidan/pemeriksaan/:id/edit.
  final String id;

  const BidanPemeriksaanEdit({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PemeriksaanViewModel>(
      create: (_) => PemeriksaanViewModel(),
      child: _Halaman(id: id),
    );
  }
}

// =============================================================================
// FUNGSI BANTU
// =============================================================================

const List<String> _namaBulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

/// Teks tidak kosong, atau null.
String? _teks(Object? nilai) {
  if (nilai == null) {
    return null;
  }
  final String hasil = nilai.toString().trim();
  if (hasil.isEmpty || hasil == 'null') {
    return null;
  }
  return hasil;
}

/// Mengubah int / double / String menjadi angka, atau null.
num? _angka(Object? nilai) {
  if (nilai is num) {
    return nilai;
  }
  if (nilai is String) {
    return num.tryParse(nilai);
  }
  return null;
}

/// 55.0 -> "55", 55.5 -> "55,5" (koma, sesuai kebiasaan pengguna).
String _keTeksForm(num? nilai) {
  if (nilai == null) {
    return '';
  }
  if (nilai == nilai.roundToDouble()) {
    return nilai.toStringAsFixed(0);
  }
  return nilai.toString().replaceAll('.', ',');
}

/// DateTime -> tanggal saja (jam dibuang).
DateTime _hanyaTanggal(DateTime t) => DateTime(t.year, t.month, t.day);

/// "2026-12-02" -> DateTime(2026, 12, 2), atau null.
DateTime? _bacaTanggal(Object? nilai) {
  final String? teks = _teks(nilai);
  if (teks == null) {
    return null;
  }
  final DateTime? t = DateTime.tryParse(teks);
  if (t == null) {
    return null;
  }
  return _hanyaTanggal(t);
}

/// "2026-12-02" -> "2 Des 2026"
String? _tanggal(Object? nilai) {
  final String? teks = _teks(nilai);
  if (teks == null) {
    return null;
  }
  final DateTime? t = DateTime.tryParse(teks);
  if (t == null) {
    return teks;
  }
  return _tampilTanggal(t);
}

String _tampilTanggal(DateTime t) => '${t.day} ${_namaBulan[t.month - 1]} ${t.year}';

/// DateTime -> "yyyy-MM-dd" (format yang diminta API).
String _formatApi(DateTime t) {
  final String bulan = t.month.toString().padLeft(2, '0');
  final String hari = t.day.toString().padLeft(2, '0');
  return '${t.year}-$bulan-$hari';
}

/// Membaca angka desimal; koma diterima sebagai pemisah ("55,5" -> 55.5).
double? _keDesimal(String teks) {
  final String bersih = teks.trim().replaceAll(',', '.');
  if (bersih.isEmpty) {
    return null;
  }
  return double.tryParse(bersih);
}

// =============================================================================
// ADAPTER MODEL -> DATA FORM
//
// SATU-SATUNYA tempat yang menyentuh field PemeriksaanModel. Jika nama field
// di model Anda berbeda, cukup ubah factory _Data.dari() di bawah ini.
// Field yang diasumsikan: id, kunjunganId, beratBadanKg, tinggiBadanCm,
// tekananSistolik, tekananDiastolik, keluhanUtama, riwayatSakit, diagnosa,
// kontrolBerikutnya, serta (relasi dari API) namaPasien, tanggalKunjungan,
// noAntrian, statusKunjungan.
// =============================================================================

class _Data {
  final String id;
  final String pasien;
  final String? tanggalKunjungan;
  final String? noAntrian;
  final String status;
  final String berat;
  final String tinggi;
  final String sistolik;
  final String diastolik;
  final String keluhan;
  final String riwayat;
  final String diagnosa;
  final DateTime? kontrol;

  const _Data({
    required this.id,
    required this.pasien,
    required this.tanggalKunjungan,
    required this.noAntrian,
    required this.status,
    required this.berat,
    required this.tinggi,
    required this.sistolik,
    required this.diastolik,
    required this.keluhan,
    required this.riwayat,
    required this.diagnosa,
    required this.kontrol,
  });

  factory _Data.dari(PemeriksaanModel m, Map<String, dynamic> r) {
    final num? sis = _angka(m.tekananSistolik);
    final num? dia = _angka(m.tekananDiastolik);

    return _Data(
      id: m.id.toString(),
      pasien: _teks(r['nama_pasien']) ?? 'Kunjungan #${m.kunjunganId}',
      tanggalKunjungan: _tanggal(r['tanggal_kunjungan']),
      noAntrian: _teks(r['no_antrian']),
      status: (_teks(r['status_kunjungan']) ?? '').toLowerCase(),
      berat: _keTeksForm(_angka(m.beratBadanKg)),
      tinggi: _keTeksForm(_angka(m.tinggiBadanCm)),
      sistolik: sis == null ? '' : sis.toInt().toString(),
      diastolik: dia == null ? '' : dia.toInt().toString(),
      keluhan: _teks(m.keluhanUtama) ?? '',
      riwayat: _teks(m.riwayatSakit) ?? '',
      diagnosa: _teks(m.diagnosa) ?? '',
      kontrol: _bacaTanggal(m.kontrolBerikutnya),
    );
  }
}

// =============================================================================
// WARNA & LENCANA (warna selalu ditemani ikon + teks)
// =============================================================================

class _Nada {
  final Color terang; // mode terang (tingkat 700)
  final Color gelap; // mode gelap (tingkat 300)

  const _Nada(this.terang, this.gelap);

  Color teks(BuildContext context) {
    final bool modeGelap = Theme.of(context).brightness == Brightness.dark;
    return modeGelap ? gelap : terang;
  }

  Color latar(BuildContext context) => teks(context).withValues(alpha: 0.12);
}

const _Nada _nadaBiru = _Nada(Color(0xFF0369A1), Color(0xFF7DD3FC));
const _Nada _nadaHijau = _Nada(Color(0xFF047857), Color(0xFF6EE7B7));
const _Nada _nadaKuning = _Nada(Color(0xFFB45309), Color(0xFFFCD34D));
const _Nada _nadaPink = _Nada(Color(0xFFBE185D), Color(0xFFF9A8D4));
const _Nada _nadaMerah = _Nada(Color(0xFFB91C1C), Color(0xFFFCA5A5));
const _Nada _nadaAbu = _Nada(Color(0xFF475569), Color(0xFFCBD5E1));

/// Lencana berbentuk kotak membulat (untuk pesan tekanan darah).
class _Lencana extends StatelessWidget {
  final String label;
  final IconData ikon;
  final _Nada nada;

  const _Lencana({required this.label, required this.ikon, required this.nada});

  @override
  Widget build(BuildContext context) {
    final Color warna = nada.teks(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s3,
        vertical: AppSpacing.s2,
      ),
      decoration: BoxDecoration(
        color: nada.latar(context),
        borderRadius: AppRadius.lgAll,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ikon, size: 18, color: warna),
          const SizedBox(width: AppSpacing.s2),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: warna,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Lencana status kunjungan berbentuk pil (sama dengan halaman index).
class _LencanaStatus extends StatelessWidget {
  final String status;

  const _LencanaStatus({required this.status});

  @override
  Widget build(BuildContext context) {
    String label;
    IconData ikon;
    _Nada nada;

    if (status == 'diperiksa') {
      label = 'Sedang Diperiksa';
      ikon = Icons.hourglass_top_outlined;
      nada = _nadaKuning;
    } else if (status == 'selesai') {
      label = 'Selesai';
      ikon = Icons.check_circle_outline;
      nada = _nadaHijau;
    } else if (status == 'batal') {
      label = 'Batal';
      ikon = Icons.cancel_outlined;
      nada = _nadaMerah;
    } else {
      label = status.isEmpty
          ? 'Belum ada status'
          : status[0].toUpperCase() + status.substring(1);
      ikon = Icons.schedule;
      nada = _nadaAbu;
    }

    final Color warna = nada.teks(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s2,
        vertical: AppSpacing.s1,
      ),
      decoration: BoxDecoration(
        color: nada.latar(context),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ikon, size: 14, color: warna),
          const SizedBox(width: AppSpacing.s1),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: warna,
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// NAMA KOLOM FORM (sama dengan nama kolom SQL & nama field validasi API)
// =============================================================================

const String _fBerat = 'berat_badan_kg';
const String _fTinggi = 'tinggi_badan_cm';
const String _fSistolik = 'tekanan_sistolik';
const String _fDiastolik = 'tekanan_diastolik';
const String _fKeluhan = 'keluhan_utama';
const String _fRiwayat = 'riwayat_sakit';
const String _fDiagnosa = 'diagnosa';
const String _fKontrol = 'kontrol_berikutnya';

/// Urutan tampil (dipakai untuk menggulir ke galat pertama).
const List<String> _urutanField = [
  _fBerat,
  _fTinggi,
  _fSistolik,
  _fDiastolik,
  _fKeluhan,
  _fRiwayat,
  _fDiagnosa,
  _fKontrol,
];

/// Field berupa kolom teks (punya controller & focus node).
const List<String> _fieldTeks = [
  _fBerat,
  _fTinggi,
  _fSistolik,
  _fDiastolik,
  _fKeluhan,
  _fRiwayat,
  _fDiagnosa,
];

// =============================================================================
// STATE HALAMAN
// =============================================================================

class _Halaman extends StatefulWidget {
  final String id;

  const _Halaman({required this.id});

  @override
  State<_Halaman> createState() => _HalamanState();
}

class _HalamanState extends State<_Halaman> {
  final Map<String, TextEditingController> _kontrol = {};
  final Map<String, FocusNode> _fokus = {};
  final Map<String, GlobalKey> _kunci = {};
  final TextEditingController _kontrolTeksTanggal = TextEditingController();

  /// Galat per kolom (dari validasi lokal ATAU dari server 422).
  final Map<String, String> _galat = {};

  _Data? _data; // data tersimpan (untuk kartu kunjungan)
  Map<String, dynamic> _dataAwal = {}; // isian saat halaman dibuka
  DateTime? _tanggalKontrol;
  DateTime? _kontrolAwal;
  String? _gagalMuat; // pesan bila data gagal dimuat
  bool _terisi = false; // true setelah form berhasil diisi dari data

  @override
  void initState() {
    super.initState();

    for (final nama in _fieldTeks) {
      _kontrol[nama] = TextEditingController();
      _fokus[nama] = FocusNode();
    }
    for (final nama in _urutanField) {
      _kunci[nama] = GlobalKey();
    }

    // Dijalankan setelah frame pertama: view model memanggil notifyListeners()
    // saat memuat, dan itu tidak boleh terjadi di tengah proses build.
    WidgetsBinding.instance.addPostFrameCallback((_) => _muat());
  }

  @override
  void dispose() {
    for (final k in _kontrol.values) {
      k.dispose();
    }
    for (final f in _fokus.values) {
      f.dispose();
    }
    _kontrolTeksTanggal.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // MEMUAT DATA
  // ---------------------------------------------------------------------------

  Future<void> _muat() async {
    final PemeriksaanViewModel vm = context.read<PemeriksaanViewModel>();

    setState(() => _gagalMuat = null);

    final bool berhasil = await vm.muatDetail(widget.id);
    if (!mounted) {
      return;
    }

    final PemeriksaanModel? model = vm.detail;

    if (berhasil && model != null) {
      _isiForm(_Data.dari(model, vm.relasi(model.id)));
      return;
    }

    final bool tidakAda = vm.error?.tidakDitemukan ?? false;
    setState(() {
      _gagalMuat = tidakAda
          ? 'Data pemeriksaan tidak ditemukan. Mungkin sudah dihapus.'
          : (vm.pesanError ?? 'Data pemeriksaan tidak dapat dimuat.');
    });
    vm.bersihkanError();
  }

  /// Mengisi kolom dari data tersimpan, lalu mencatat isian awal.
  void _isiForm(_Data d) {
    _kontrol[_fBerat]!.text = d.berat;
    _kontrol[_fTinggi]!.text = d.tinggi;
    _kontrol[_fSistolik]!.text = d.sistolik;
    _kontrol[_fDiastolik]!.text = d.diastolik;
    _kontrol[_fKeluhan]!.text = d.keluhan;
    _kontrol[_fRiwayat]!.text = d.riwayat;
    _kontrol[_fDiagnosa]!.text = d.diagnosa;

    _tanggalKontrol = d.kontrol;
    _kontrolAwal = d.kontrol;
    _kontrolTeksTanggal.text =
        d.kontrol == null ? '' : _tampilTanggal(d.kontrol!);

    setState(() {
      _data = d;
      _terisi = true;
      _gagalMuat = null;
      _galat.clear();
      _dataAwal = _susunData();
    });
  }

  // ---------------------------------------------------------------------------
  // STATUS FORM
  // ---------------------------------------------------------------------------

  String _isi(String nama) => _kontrol[nama]!.text;

  /// true bila isian berbeda dari data tersimpan (untuk tombol Simpan
  /// dan konfirmasi keluar).
  bool get _sudahDiubah {
    if (!_terisi) {
      return false;
    }
    return !mapEquals(_susunData(), _dataAwal);
  }

  // ---------------------------------------------------------------------------
  // VALIDASI
  // ---------------------------------------------------------------------------

  /// Mengisi _galat. Mengembalikan true bila semua isian benar.
  bool _validasi() {
    final Map<String, String> g = {};

    // Berat badan: 2 - 300 kg
    final String teksBerat = _isi(_fBerat).trim();
    if (teksBerat.isNotEmpty) {
      final double? n = _keDesimal(teksBerat);
      if (n == null) {
        g[_fBerat] = 'Isi dengan angka, contoh: 55,5.';
      } else if (n < 2 || n > 300) {
        g[_fBerat] = 'Berat badan harus antara 2 dan 300 kg.';
      }
    }

    // Tinggi badan: 30 - 250 cm
    final String teksTinggi = _isi(_fTinggi).trim();
    if (teksTinggi.isNotEmpty) {
      final double? n = _keDesimal(teksTinggi);
      if (n == null) {
        g[_fTinggi] = 'Isi dengan angka, contoh: 160,5.';
      } else if (n < 30 || n > 250) {
        g[_fTinggi] = 'Tinggi badan harus antara 30 dan 250 cm.';
      }
    }

    // Tekanan darah: keduanya diisi bersama, sistolik > diastolik
    final String teksSis = _isi(_fSistolik).trim();
    final String teksDia = _isi(_fDiastolik).trim();
    final int? sis = int.tryParse(teksSis);
    final int? dia = int.tryParse(teksDia);

    if (teksSis.isNotEmpty && (sis == null || sis < 50 || sis > 300)) {
      g[_fSistolik] = 'Sistolik harus antara 50 dan 300 mmHg.';
    }
    if (teksDia.isNotEmpty && (dia == null || dia < 30 || dia > 200)) {
      g[_fDiastolik] = 'Diastolik harus antara 30 dan 200 mmHg.';
    }
    if (teksSis.isNotEmpty && teksDia.isEmpty) {
      g[_fDiastolik] = 'Isi juga diastolik (angka bawah).';
    }
    if (teksDia.isNotEmpty && teksSis.isEmpty) {
      g[_fSistolik] = 'Isi juga sistolik (angka atas).';
    }
    if (!g.containsKey(_fSistolik) &&
        !g.containsKey(_fDiastolik) &&
        sis != null &&
        dia != null &&
        sis <= dia) {
      g[_fSistolik] = 'Sistolik harus lebih besar dari diastolik.';
    }

    // Kontrol berikutnya: tidak boleh sebelum hari ini, KECUALI tanggal lama
    // yang memang tidak diubah pengguna.
    if (_tanggalKontrol != null && _tanggalKontrol != _kontrolAwal) {
      final DateTime hariIni = _hanyaTanggal(DateTime.now());
      if (_tanggalKontrol!.isBefore(hariIni)) {
        g[_fKontrol] = 'Tanggal kontrol tidak boleh sebelum hari ini.';
      }
    }

    setState(() {
      _galat
        ..clear()
        ..addAll(g);
    });

    return g.isEmpty;
  }

  /// Menghapus galat satu kolom saat pengguna mulai memperbaikinya.
  void _bersihkanGalat(String nama) {
    if (_galat.containsKey(nama)) {
      setState(() => _galat.remove(nama));
    }
  }

  /// Fokus + gulir ke kolom salah pertama.
  void _keGalatPertama() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      for (final nama in _urutanField) {
        if (!_galat.containsKey(nama)) {
          continue;
        }
        _fokus[nama]?.requestFocus();

        final BuildContext? ctx = _kunci[nama]?.currentContext;
        if (ctx != null) {
          final bool kurangiGerak = MediaQuery.disableAnimationsOf(context);
          Scrollable.ensureVisible(
            ctx,
            alignment: 0.15,
            duration:
                kurangiGerak ? Duration.zero : const Duration(milliseconds: 250),
          );
        }
        return;
      }
    });
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Map<String, dynamic> _susunData() {
    String? teks(String nama) {
      final String t = _isi(nama).trim();
      return t.isEmpty ? null : t;
    }

    return <String, dynamic>{
      _fBerat: _keDesimal(_isi(_fBerat)),
      _fTinggi: _keDesimal(_isi(_fTinggi)),
      _fSistolik: int.tryParse(_isi(_fSistolik).trim()),
      _fDiastolik: int.tryParse(_isi(_fDiastolik).trim()),
      _fKeluhan: teks(_fKeluhan),
      _fRiwayat: teks(_fRiwayat),
      _fDiagnosa: teks(_fDiagnosa),
      _fKontrol:
          _tanggalKontrol == null ? null : _formatApi(_tanggalKontrol!),
    };
  }

  Future<void> _simpan() async {
    FocusScope.of(context).unfocus();

    if (!_sudahDiubah) {
      Notifier.info(context, 'Belum ada perubahan yang perlu disimpan.');
      return;
    }

    if (!_validasi()) {
      _keGalatPertama();
      return;
    }

    final PemeriksaanViewModel vm = context.read<PemeriksaanViewModel>();
    final bool berhasil = await vm.ubah(widget.id, _susunData());
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Perubahan pemeriksaan berhasil disimpan.');
      context.go(AppRoutes.toBidanPemeriksaanShow(widget.id));
      return;
    }

    // Gagal: tempelkan galat validasi server (422) ke kolom yang tepat.
    final Map<String, String> dariServer = {};
    for (final nama in _urutanField) {
      final String? pesan = vm.kesalahanUntuk(nama);
      if (pesan != null) {
        dariServer[nama] = pesan;
      }
    }

    final String pesanUmum =
        vm.pesanError ?? 'Perubahan gagal disimpan. Silakan coba lagi.';
    vm.bersihkanError();

    if (dariServer.isNotEmpty) {
      setState(() {
        _galat
          ..clear()
          ..addAll(dariServer);
      });
      _keGalatPertama();
    }
    Notifier.gagal(context, pesanUmum);
  }

  Future<bool> _konfirmasiKeluar() {
    return Notifier.konfirmasi(
      context,
      judul: 'Keluar tanpa menyimpan?',
      pesan: 'Perubahan yang sudah Anda tulis akan hilang.',
      teksYa: 'Keluar',
      teksTidak: 'Lanjut mengubah',
      warnaYa: AppColors.danger,
    );
  }

  /// Tombol Batal / panah kembali.
  Future<void> _batal() async {
    if (_sudahDiubah) {
      final bool yakin = await _konfirmasiKeluar();
      if (!yakin || !mounted) {
        return;
      }
    }
    context.go(AppRoutes.toBidanPemeriksaanShow(widget.id));
  }

  Future<void> _pilihTanggalKontrol() async {
    final DateTime hariIni = _hanyaTanggal(DateTime.now());

    // Bila tanggal tersimpan sudah lewat, rentang dimulai dari tanggal itu
    // supaya date picker tidak error (initialDate harus >= firstDate).
    DateTime awal = hariIni.add(const Duration(days: 7));
    DateTime paling = hariIni;
    if (_tanggalKontrol != null) {
      awal = _tanggalKontrol!;
      if (_tanggalKontrol!.isBefore(hariIni)) {
        paling = _tanggalKontrol!;
      }
    }

    final DateTime? hasil = await showDatePicker(
      context: context,
      initialDate: awal,
      firstDate: paling,
      lastDate: DateTime(hariIni.year + 2, hariIni.month, hariIni.day),
      helpText: 'Pilih tanggal kontrol',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (hasil == null || !mounted) {
      return;
    }

    setState(() {
      _tanggalKontrol = _hanyaTanggal(hasil);
      _kontrolTeksTanggal.text = _tampilTanggal(hasil);
      _galat.remove(_fKontrol);
    });
  }

  void _hapusTanggalKontrol() {
    setState(() {
      _tanggalKontrol = null;
      _kontrolTeksTanggal.clear();
      _galat.remove(_fKontrol);
    });
  }

  // ---------------------------------------------------------------------------
  // KOMPONEN FORM
  // ---------------------------------------------------------------------------

  /// Satu kolom teks. Dibungkus KeyedSubtree agar bisa digulir ke layar.
  Widget _kolomTeks({
    required String nama,
    required String label,
    String? hint,
    String? satuan,
    String? bantuan,
    IconData? ikon,
    TextInputType jenis = TextInputType.text,
    List<TextInputFormatter>? pembatas,
    bool banyakBaris = false,
    TextInputAction aksi = TextInputAction.next,
  }) {
    return KeyedSubtree(
      key: _kunci[nama],
      child: TextField(
        controller: _kontrol[nama],
        focusNode: _fokus[nama],
        keyboardType: banyakBaris ? TextInputType.multiline : jenis,
        textInputAction: banyakBaris ? TextInputAction.newline : aksi,
        textCapitalization: banyakBaris
            ? TextCapitalization.sentences
            : TextCapitalization.none,
        inputFormatters: pembatas,
        minLines: banyakBaris ? 3 : 1,
        maxLines: banyakBaris ? 6 : 1,
        enabled: !context.watch<PemeriksaanViewModel>().sedangMenyimpan,
        onChanged: (_) {
          _bersihkanGalat(nama);
          setState(() {}); // memperbarui lencana tekanan darah & tombol Simpan
        },
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          suffixText: satuan,
          helperText: bantuan,
          helperMaxLines: 2,
          errorText: _galat[nama],
          errorMaxLines: 3,
          alignLabelWithHint: banyakBaris,
          prefixIcon: ikon == null ? null : Icon(ikon),
        ),
      ),
    );
  }

  Widget _kolomTanggalKontrol(bool menyimpan) {
    final bool terisi = _tanggalKontrol != null;

    return KeyedSubtree(
      key: _kunci[_fKontrol],
      child: TextField(
        controller: _kontrolTeksTanggal,
        readOnly: true,
        enabled: !menyimpan,
        onTap: _pilihTanggalKontrol,
        decoration: InputDecoration(
          labelText: 'Kontrol berikutnya',
          hintText: 'Pilih tanggal (opsional)',
          helperText: 'Kosongkan bila pasien tidak perlu kontrol ulang.',
          helperMaxLines: 2,
          errorText: _galat[_fKontrol],
          prefixIcon: const Icon(Icons.event_repeat_outlined),
          suffixIcon: terisi
              ? IconButton(
                  tooltip: 'Hapus tanggal kontrol',
                  icon: const Icon(Icons.close),
                  onPressed: menyimpan ? null : _hapusTanggalKontrol,
                )
              : IconButton(
                  tooltip: 'Pilih tanggal kontrol',
                  icon: const Icon(Icons.calendar_month_outlined),
                  onPressed: menyimpan ? null : _pilihTanggalKontrol,
                ),
        ),
      ),
    );
  }

  /// Lencana status tekanan darah (muncul setelah kedua angka terisi & valid).
  Widget _lencanaTekanan() {
    final int? sis = int.tryParse(_isi(_fSistolik).trim());
    final int? dia = int.tryParse(_isi(_fDiastolik).trim());

    if (sis == null || dia == null || sis <= dia) {
      return const SizedBox.shrink();
    }

    Widget lencana;
    if (sis >= 140 || dia >= 90) {
      lencana = _Lencana(
        label:
            'Tekanan darah $sis/$dia mmHg di atas 140/90. Periksa ulang dan catat pada diagnosa.',
        ikon: Icons.warning_amber_rounded,
        nada: _nadaMerah,
      );
    } else if (sis < 90 || dia < 60) {
      lencana = _Lencana(
        label:
            'Tekanan darah $sis/$dia mmHg di bawah 90/60. Periksa ulang bila ada keluhan.',
        ikon: Icons.info_outline,
        nada: _nadaKuning,
      );
    } else {
      lencana = _Lencana(
        label: 'Tekanan darah $sis/$dia mmHg',
        ikon: Icons.check_circle_outline,
        nada: _nadaHijau,
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.s3),
      // liveRegion: pembaca layar membacakan perubahan status otomatis.
      child: Semantics(liveRegion: true, child: lencana),
    );
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  /// Isi halaman sesuai keadaan: memuat / gagal / form.
  Widget _isiHalaman(PemeriksaanViewModel vm) {
    final bool menyimpan = vm.sedangMenyimpan;

    final List<TextInputFormatter> desimal = [
      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
      LengthLimitingTextInputFormatter(6),
    ];
    final List<TextInputFormatter> bulat = [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(3),
    ];

    // ---- Memuat data awal
    if (!_terisi && _gagalMuat == null) {
      return const _SkeletonForm();
    }

    // ---- Gagal memuat
    if (!_terisi && _gagalMuat != null) {
      return _PanelGagal(
        pesan: _gagalMuat!,
        onUlang: _muat,
        onKembali: () => context.go(AppRoutes.bidanPemeriksaan),
      );
    }

    final _Data d = _data!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ---- 2. Ringkasan galat
        if (_galat.isNotEmpty) ...[
          _RingkasanGalat(jumlah: _galat.length),
          const SizedBox(height: AppSpacing.s4),
        ],

        // ---- 3a. Kunjungan (hanya baca)
        _KartuSeksi(
          ikon: Icons.person_search_outlined,
          nada: _nadaBiru,
          judul: 'Kunjungan pasien',
          deskripsi: 'Kunjungan tidak dapat diganti pada pemeriksaan ini.',
          anak: _InfoKunjungan(data: d),
        ),
        const SizedBox(height: AppSpacing.s4),

        // ---- 3b. Tanda vital
        _KartuSeksi(
          ikon: Icons.monitor_heart_outlined,
          nada: _nadaHijau,
          judul: 'Tanda vital',
          deskripsi: 'Boleh dikosongkan, misalnya untuk layanan imunisasi.',
          anak: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Grid(
                maksKolom: 4,
                anak: [
                  _kolomTeks(
                    nama: _fBerat,
                    label: 'Berat badan',
                    hint: '55,5',
                    satuan: 'kg',
                    ikon: Icons.monitor_weight_outlined,
                    jenis:
                        const TextInputType.numberWithOptions(decimal: true),
                    pembatas: desimal,
                  ),
                  _kolomTeks(
                    nama: _fTinggi,
                    label: 'Tinggi badan',
                    hint: '160,5',
                    satuan: 'cm',
                    ikon: Icons.height,
                    jenis:
                        const TextInputType.numberWithOptions(decimal: true),
                    pembatas: desimal,
                  ),
                  _kolomTeks(
                    nama: _fSistolik,
                    label: 'Sistolik (atas)',
                    hint: '120',
                    satuan: 'mmHg',
                    ikon: Icons.favorite_border,
                    jenis: TextInputType.number,
                    pembatas: bulat,
                  ),
                  _kolomTeks(
                    nama: _fDiastolik,
                    label: 'Diastolik (bawah)',
                    hint: '80',
                    satuan: 'mmHg',
                    ikon: Icons.favorite_border,
                    jenis: TextInputType.number,
                    pembatas: bulat,
                  ),
                ],
              ),
              _lencanaTekanan(),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s4),

        // ---- 3c. Keluhan & diagnosa
        _KartuSeksi(
          ikon: Icons.edit_note_outlined,
          nada: _nadaKuning,
          judul: 'Keluhan dan diagnosa',
          deskripsi: 'Catatan klinis hasil pemeriksaan bidan.',
          anak: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Grid(
                maksKolom: 2,
                anak: [
                  _kolomTeks(
                    nama: _fKeluhan,
                    label: 'Keluhan utama',
                    hint: 'Contoh: nyeri perut bagian bawah sejak 2 hari',
                    banyakBaris: true,
                  ),
                  _kolomTeks(
                    nama: _fRiwayat,
                    label: 'Riwayat sakit',
                    hint: 'Contoh: pernah operasi caesar tahun 2022',
                    banyakBaris: true,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s4),
              _kolomTeks(
                nama: _fDiagnosa,
                label: 'Diagnosa',
                hint: 'Hasil penilaian bidan',
                banyakBaris: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s4),

        // ---- 3d. Jadwal kontrol
        _KartuSeksi(
          ikon: Icons.event_repeat_outlined,
          nada: _nadaPink,
          judul: 'Jadwal kontrol',
          deskripsi: 'Tanggal pasien diminta datang kembali.',
          anak: _Grid(
            maksKolom: 2,
            anak: [_kolomTanggalKontrol(menyimpan)],
          ),
        ),
        const SizedBox(height: AppSpacing.s4),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final PemeriksaanViewModel vm = context.watch<PemeriksaanViewModel>();
    final bool menyimpan = vm.sedangMenyimpan;

    // PopScope: tombol kembali sistem (Android / gestur) ikut meminta konfirmasi.
    return PopScope(
      canPop: !_sudahDiubah,
      onPopInvokedWithResult: (sudahPop, hasil) async {
        if (sudahPop) {
          return;
        }
        await _batal();
      },
      child: Column(
        children: [
          // ---- Area isi yang bisa digulir
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior:
                  ScrollViewKeyboardDismissBehavior.onDrag,
              child: AppContainer(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ---- 1. Header
                    _Header(
                      id: widget.id,
                      onKembali: menyimpan ? null : _batal,
                    ),
                    const SizedBox(height: AppSpacing.s6),
                    _isiHalaman(vm),
                  ],
                ),
              ),
            ),
          ),

          // ---- 4. Bar aksi (hanya setelah data termuat)
          if (_terisi)
            _BarAksi(
              menyimpan: menyimpan,
              adaPerubahan: _sudahDiubah,
              onBatal: _batal,
              onSimpan: _simpan,
            ),
        ],
      ),
    );
  }
}

// =============================================================================
// 1. HEADER
// =============================================================================

class _Header extends StatelessWidget {
  final String id;
  final VoidCallback? onKembali;

  const _Header({required this.id, required this.onKembali});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton.outlined(
          tooltip: 'Kembali ke detail pemeriksaan',
          icon: const Icon(Icons.arrow_back),
          onPressed: onKembali,
        ),
        const SizedBox(width: AppSpacing.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'Ubah Pemeriksaan #$id',
                  style: tema.textTheme.headlineMedium,
                ),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Perbarui tanda vital, keluhan, diagnosa, dan jadwal kontrol pasien. '
                'Isian bertanda * wajib diisi.',
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// RINGKASAN GALAT
// =============================================================================

class _RingkasanGalat extends StatelessWidget {
  final int jumlah;

  const _RingkasanGalat({required this.jumlah});

  @override
  Widget build(BuildContext context) {
    final Color warna = _nadaMerah.teks(context);

    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s4,
          vertical: AppSpacing.s3,
        ),
        decoration: BoxDecoration(
          color: _nadaMerah.latar(context),
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: warna.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline, color: warna),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Text(
                '$jumlah isian perlu diperbaiki. Periksa kolom yang ditandai merah.',
                style: TextStyle(color: warna, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// KARTU SEKSI (judul + ikon pastel di kiri, isi di bawah; full-width)
// =============================================================================

class _KartuSeksi extends StatelessWidget {
  final IconData ikon;
  final _Nada nada;
  final String judul;
  final String deskripsi;
  final Widget anak;

  const _KartuSeksi({
    required this.ikon,
    required this.nada,
    required this.judul,
    required this.deskripsi,
    required this.anak,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s4),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: nada.latar(context),
                  borderRadius: AppRadius.lgAll,
                ),
                child: Icon(ikon, size: 22, color: nada.teks(context)),
              ),
              const SizedBox(width: AppSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(judul, style: tema.textTheme.titleMedium),
                    ),
                    Text(deskripsi, style: tema.textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s4),
          anak,
        ],
      ),
    );
  }
}

// =============================================================================
// INFO KUNJUNGAN (hanya baca)
// Dibaca pembaca layar sebagai satu kesatuan.
// =============================================================================

class _InfoKunjungan extends StatelessWidget {
  final _Data data;

  const _InfoKunjungan({required this.data});

  Widget _butir(BuildContext context, IconData ikon, String teks) {
    final tema = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(ikon, size: 16, color: tema.colorScheme.onSurfaceVariant),
        const SizedBox(width: AppSpacing.s1),
        Text(teks, style: tema.textTheme.bodyMedium),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.s3),
        decoration: BoxDecoration(
          color: tema.colorScheme.surfaceContainerLow,
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: tema.colorScheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    data.pasien,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.titleSmall,
                  ),
                ),
                const SizedBox(width: AppSpacing.s2),
                _LencanaStatus(status: data.status),
              ],
            ),
            const SizedBox(height: AppSpacing.s2),
            Wrap(
              spacing: AppSpacing.s4,
              runSpacing: AppSpacing.s2,
              children: [
                _butir(context, Icons.calendar_today_outlined,
                    data.tanggalKunjungan ?? 'Tanggal belum ada'),
                if (data.noAntrian != null)
                  _butir(context, Icons.format_list_numbered,
                      'Antrian No. ${data.noAntrian}'),
                _butir(context, Icons.tag, 'Pemeriksaan #${data.id}'),
              ],
            ),
            if (data.status == 'selesai') ...[
              const SizedBox(height: AppSpacing.s3),
              _Lencana(
                label:
                    'Pemeriksaan ini sudah selesai. Perubahan akan memperbarui rekam medis.',
                ikon: Icons.info_outline,
                nada: _nadaKuning,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// GRID KOLOM RESPONSIF (mengikuti lebar kartu, bukan lebar layar)
//   maksKolom 4: >=900 -> 4 kolom, >=300 -> 2 kolom, selain itu 1
//   maksKolom 2: >=640 -> 2 kolom, selain itu 1
// =============================================================================

class _Grid extends StatelessWidget {
  final int maksKolom;
  final List<Widget> anak;

  const _Grid({required this.maksKolom, required this.anak});

  int _hitungKolom(double lebar) {
    if (maksKolom >= 4) {
      if (lebar >= 900) {
        return 4;
      }
      if (lebar >= 300) {
        return 2;
      }
      return 1;
    }
    if (lebar >= 640) {
      return 2;
    }
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, k) {
        const double jarak = AppSpacing.s4;
        final int kolom = _hitungKolom(k.maxWidth);
        final double lebar = (k.maxWidth - jarak * (kolom - 1)) / kolom;

        final List<Widget> isi = [];
        for (final item in anak) {
          isi.add(SizedBox(width: lebar, child: item));
        }

        return Wrap(spacing: jarak, runSpacing: jarak, children: isi);
      },
    );
  }
}

// =============================================================================
// 4. BAR AKSI (Batal + Simpan Perubahan)
// =============================================================================

class _BarAksi extends StatelessWidget {
  final bool menyimpan;
  final bool adaPerubahan;
  final VoidCallback onBatal;
  final VoidCallback onSimpan;

  const _BarAksi({
    required this.menyimpan,
    required this.adaPerubahan,
    required this.onBatal,
    required this.onSimpan,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget batal = OutlinedButton(
      onPressed: menyimpan ? null : onBatal,
      child: const Text('Batal'),
    );

    // Tombol Simpan redup bila belum ada perubahan, dan berubah saat proses
    // berjalan (spinner + teks), agar tidak terkirim dua kali.
    final Widget simpan = FilledButton.icon(
      onPressed: (menyimpan || !adaPerubahan) ? null : onSimpan,
      icon: menyimpan
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.save_outlined),
      label: Text(menyimpan ? 'Menyimpan...' : 'Simpan Perubahan'),
    );

    return Container(
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        border: Border(top: BorderSide(color: tema.colorScheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: context.pagePadding,
            vertical: AppSpacing.s3,
          ),
          child: LayoutBuilder(
            builder: (context, k) {
              // Layar sempit: dua tombol berbagi lebar. Layar lebar: rata kanan.
              if (k.maxWidth < 480) {
                return Row(
                  children: [
                    Expanded(child: batal),
                    const SizedBox(width: AppSpacing.s3),
                    Expanded(flex: 2, child: simpan),
                  ],
                );
              }
              return Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (!adaPerubahan && !menyimpan) ...[
                    Text(
                      'Belum ada perubahan',
                      style: tema.textTheme.bodySmall,
                    ),
                    const SizedBox(width: AppSpacing.s4),
                  ],
                  batal,
                  const SizedBox(width: AppSpacing.s3),
                  simpan,
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// STATE: GAGAL MEMUAT / MEMUAT
// =============================================================================

class _PanelGagal extends StatelessWidget {
  final String pesan;
  final VoidCallback onUlang;
  final VoidCallback onKembali;

  const _PanelGagal({
    required this.pesan,
    required this.onUlang,
    required this.onKembali,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s6,
        vertical: AppSpacing.s10,
      ),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: tema.colorScheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.error_outline,
                size: 32, color: tema.colorScheme.onPrimaryContainer),
          ),
          const SizedBox(height: AppSpacing.s4),
          Semantics(
            liveRegion: true,
            child: Text('Data tidak dapat dimuat',
                textAlign: TextAlign.center, style: tema.textTheme.titleMedium),
          ),
          const SizedBox(height: AppSpacing.s1),
          Text(pesan,
              textAlign: TextAlign.center, style: tema.textTheme.bodyMedium),
          const SizedBox(height: AppSpacing.s4),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.s3,
            runSpacing: AppSpacing.s3,
            children: [
              OutlinedButton(
                onPressed: onKembali,
                child: const Text('Ke Daftar Pemeriksaan'),
              ),
              FilledButton.icon(
                onPressed: onUlang,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba Lagi'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Membuat isi berdenyut pelan. Bila pengguna mematikan animasi di sistem
/// (Reduce Motion), isi ditampilkan diam.
class _Denyut extends StatefulWidget {
  final Widget child;

  const _Denyut({required this.child});

  @override
  State<_Denyut> createState() => _DenyutState();
}

class _DenyutState extends State<_Denyut> with SingleTickerProviderStateMixin {
  late final AnimationController _kontrol = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _kontrol.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Widget isi = Semantics(
      label: 'Memuat data pemeriksaan',
      liveRegion: true,
      child: ExcludeSemantics(child: widget.child),
    );

    if (MediaQuery.disableAnimationsOf(context)) {
      return isi;
    }

    return FadeTransition(
      opacity: Tween<double>(begin: 0.5, end: 1).animate(
        CurvedAnimation(parent: _kontrol, curve: Curves.easeInOut),
      ),
      child: isi,
    );
  }
}

class _Kotak extends StatelessWidget {
  final double tinggi;

  const _Kotak({required this.tinggi});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: tinggi,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: AppRadius.lgAll,
      ),
    );
  }
}

/// Skeleton yang meniru bentuk form (4 kartu seksi, 100% lebar).
class _SkeletonForm extends StatelessWidget {
  const _SkeletonForm();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final List<Widget> kartu = [];
    const List<double> tinggi = [72, 120, 200, 72];

    for (final t in tinggi) {
      if (kartu.isNotEmpty) {
        kartu.add(const SizedBox(height: AppSpacing.s4));
      }
      kartu.add(
        Container(
          padding: const EdgeInsets.all(AppSpacing.s4),
          decoration: BoxDecoration(
            color: tema.colorScheme.surface,
            borderRadius: AppRadius.xlAll,
            border: Border.all(color: tema.colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _Kotak(tinggi: 40),
              const SizedBox(height: AppSpacing.s4),
              _Kotak(tinggi: t),
            ],
          ),
        ),
      );
    }

    return _Denyut(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: kartu,
      ),
    );
  }
}