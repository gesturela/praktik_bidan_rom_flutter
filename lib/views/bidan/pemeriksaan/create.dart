import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/kunjungan_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/bidan/pemeriksaan_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// HALAMAN TAMBAH PEMERIKSAAN (PERAN BIDAN)
//
// Lokasi : lib/views/bidan/pemeriksaan/create.dart
// Route  : AppRoutes.bidanPemeriksaanCreate  (dibungkus BidanLayout/ShellRoute)
//          Boleh membawa ?kunjungan_id=5 -> kunjungan langsung terpilih
//          (dipakai tombol "Periksa" dari halaman Antrian).
//
// Susunan halaman (mengikuti CRUD_DESIGN.md bagian 4A, semua full-width):
//   1. Header         : tombol kembali, judul, deskripsi, catatan "* wajib"
//   2. Ringkasan galat: muncul bila ada isian yang belum benar
//   3. Kartu form     : (1) Kunjungan  (2) Tanda vital  (3) Keluhan & diagnosa
//                       (4) Jadwal kontrol. Input disusun grid 1/2/4 kolom.
//   4. Bar aksi       : Batal + Simpan, menempel di bawah layar (selalu terjangkau)
//
// Prinsip UI/UX yang diterapkan:
//   - Visibilitas status sistem : spinner di tombol Simpan, skeleton memuat opsi
//   - Pencegahan error          : pembatas rentang angka, keyboard sesuai jenis
//                                 data, validasi sebelum kirim, tombol nonaktif
//                                 saat menyimpan (cegah dobel kirim)
//   - Pemulihan error           : pesan spesifik di bawah kolom, fokus & gulir
//                                 otomatis ke kolom salah pertama, pesan galat
//                                 server (422) ditempel ke kolom yang tepat
//   - Kontrol pengguna          : konfirmasi bila keluar saat isian belum disimpan
//   - Aksesibilitas             : warna tidak jadi satu-satunya penanda (ikon+teks),
//                                 target sentuh >= 44 dp, label Semantics, hormati
//                                 Reduce Motion, kontras diatur per mode terang/gelap
//
// KONTRAK VIEW MODEL (view_models/bidan/pemeriksaan_view_model.dart)
// Halaman ini hanya MEMBACA / MEMANGGIL anggota berikut:
//
//   // dari BaseViewModel
//   bool sedangMemuat;  bool sedangMenyimpan;  bool adaError;
//   String? pesanError;  ApiException? error;
//   String? kesalahanUntuk(String field);  void bersihkanError();
//
//   // milik PemeriksaanViewModel (TAMBAHAN untuk halaman create)
//   List<KunjunganModel> kunjunganTersedia;
//       // kunjungan hari ini berstatus 'dipanggil' / 'diperiksa' yang BELUM
//       // punya pemeriksaan. Contoh isi muat:
//       //   Future<bool> muatKunjunganTersedia() =>
//       //       jalankan(() async { kunjunganTersedia = await _service.kunjunganTersedia(); });
//   Future<bool> muatKunjunganTersedia();
//   Future<bool> tambah(Map<String, dynamic> data);   // true = berhasil
//       // data berisi kunci kolom SQL: kunjungan_id, berat_badan_kg,
//       // tinggi_badan_cm, tekanan_sistolik, tekanan_diastolik, keluhan_utama,
//       // riwayat_sakit, diagnosa, kontrol_berikutnya (yyyy-MM-dd).
//       // 'diperiksa_oleh' sebaiknya diisi server dari pengguna yang login.
//
// Jika view model disediakan di router (bukan di sini), hapus
// ChangeNotifierProvider di BidanPemeriksaanCreate dan kembalikan _Halaman().
// =============================================================================

class BidanPemeriksaanCreate extends StatelessWidget {
  /// Dari query ?kunjungan_id=... (boleh null).
  final String? kunjunganId;

  const BidanPemeriksaanCreate({super.key, this.kunjunganId});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PemeriksaanViewModel>(
      create: (_) => PemeriksaanViewModel(),
      child: _Halaman(kunjunganIdAwal: kunjunganId),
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
  return '${t.day} ${_namaBulan[t.month - 1]} ${t.year}';
}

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
// ADAPTER MODEL -> OPSI DROPDOWN
//
// SATU-SATUNYA tempat yang menyentuh field KunjunganModel. Jika nama field di
// model Anda berbeda, cukup ubah factory _Opsi.dari() di bawah ini.
// Field yang diasumsikan: id, pasienId, noAntrian, tanggal, status,
// serta namaPasien (dikirim API lewat join / resource).
// =============================================================================

class _Opsi {
  final String id;
  final String pasien;
  final String? noAntrian;
  final String? tanggal;
  final String status;

  const _Opsi({
    required this.id,
    required this.pasien,
    required this.noAntrian,
    required this.tanggal,
    required this.status,
  });

  factory _Opsi.dari(KunjunganModel m, String? namaPasien) {
    return _Opsi(
      id: m.id.toString(),
      pasien: _teks(namaPasien) ?? 'Pasien #${m.pasienId}',
      noAntrian: _teks(m.noAntrian),
      tanggal: _tanggal(m.tanggal),
      status: (_teks(m.status) ?? '').toLowerCase(),
    );
  }

  /// Cadangan bila kunjungan dari link tidak ada di daftar (mis. sudah diperiksa).
  factory _Opsi.cadangan(String id) {
    return _Opsi(
      id: id,
      pasien: 'Kunjungan #$id',
      noAntrian: null,
      tanggal: null,
      status: '',
    );
  }

  String get label {
    final List<String> bagian = [pasien];
    if (noAntrian != null) {
      bagian.add('Antrian $noAntrian');
    }
    if (tanggal != null) {
      bagian.add(tanggal!);
    }
    String hasil = bagian.join(' · ');
    if (status == 'dipanggil') {
      hasil = '$hasil (Dipanggil)';
    } else if (status == 'diperiksa') {
      hasil = '$hasil (Sedang diperiksa)';
    }
    return hasil;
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

// =============================================================================
// NAMA KOLOM FORM (sama dengan nama kolom SQL & nama field validasi API)
// =============================================================================

const String _fKunjungan = 'kunjungan_id';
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
  _fKunjungan,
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
  final String? kunjunganIdAwal;

  const _Halaman({required this.kunjunganIdAwal});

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

  String? _kunjunganId;
  DateTime? _tanggalKontrol;
  String? _gagalMuatOpsi; // pesan bila daftar kunjungan gagal dimuat
  bool _sudahDimuat = false; // true setelah percobaan muat pertama selesai

  @override
  void initState() {
    super.initState();

    _kunjunganId = _teks(widget.kunjunganIdAwal);

    for (final nama in _fieldTeks) {
      _kontrol[nama] = TextEditingController();
      _fokus[nama] = FocusNode();
    }
    for (final nama in _urutanField) {
      _kunci[nama] = GlobalKey();
    }

    // Dijalankan setelah frame pertama: view model memanggil notifyListeners()
    // saat memuat, dan itu tidak boleh terjadi di tengah proses build.
    WidgetsBinding.instance.addPostFrameCallback((_) => _muatOpsi());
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
  // STATUS FORM
  // ---------------------------------------------------------------------------

  String _isi(String nama) => _kontrol[nama]!.text;

  /// true bila pengguna sudah mengubah sesuatu (untuk konfirmasi keluar).
  bool get _sudahDiubah {
    if (_kunjunganId != _teks(widget.kunjunganIdAwal)) {
      return true;
    }
    if (_tanggalKontrol != null) {
      return true;
    }
    for (final nama in _fieldTeks) {
      if (_isi(nama).trim().isNotEmpty) {
        return true;
      }
    }
    return false;
  }

  // ---------------------------------------------------------------------------
  // MEMUAT OPSI KUNJUNGAN
  // ---------------------------------------------------------------------------

  Future<void> _muatOpsi() async {
    final PemeriksaanViewModel vm = context.read<PemeriksaanViewModel>();
    final bool berhasil = await vm.muatKunjunganTersedia();
    if (!mounted) {
      return;
    }

    setState(() {
      _sudahDimuat = true;
      if (berhasil) {
        _gagalMuatOpsi = null;
      } else {
        _gagalMuatOpsi =
            vm.pesanError ?? 'Daftar kunjungan tidak dapat dimuat.';
      }
    });

    if (!berhasil) {
      vm.bersihkanError();
    }
  }

  /// Daftar opsi dropdown. Bila kunjungan dari link tidak ada di daftar,
  /// ditambahkan sebagai opsi cadangan agar tetap terlihat terpilih.
  List<_Opsi> _susunOpsi(PemeriksaanViewModel vm) {
    final List<_Opsi> opsi = [];
    for (final item in vm.kunjunganTersedia) {
      opsi.add(_Opsi.dari(item, vm.namaPasienKunjungan(item.id)));
    }

    final String? terpilih = _kunjunganId;
    if (terpilih != null) {
      bool ada = false;
      for (final o in opsi) {
        if (o.id == terpilih) {
          ada = true;
        }
      }
      if (!ada && _sudahDimuat) {
        opsi.insert(0, _Opsi.cadangan(terpilih));
      }
    }
    return opsi;
  }

  // ---------------------------------------------------------------------------
  // VALIDASI
  // ---------------------------------------------------------------------------

  /// Mengisi _galat. Mengembalikan true bila semua isian benar.
  bool _validasi() {
    final Map<String, String> g = {};

    // Kunjungan (satu-satunya isian wajib)
    if (_kunjunganId == null) {
      g[_fKunjungan] = 'Pilih kunjungan pasien yang akan diperiksa.';
    }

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

    // Kontrol berikutnya: tidak boleh sebelum hari ini
    if (_tanggalKontrol != null) {
      final DateTime sekarang = DateTime.now();
      final DateTime hariIni =
          DateTime(sekarang.year, sekarang.month, sekarang.day);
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
      _fKunjungan: int.tryParse(_kunjunganId ?? '') ?? _kunjunganId,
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

    if (!_validasi()) {
      _keGalatPertama();
      return;
    }

    final PemeriksaanViewModel vm = context.read<PemeriksaanViewModel>();
    final bool berhasil = await vm.tambah(_susunData());
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Pemeriksaan berhasil disimpan.');
      context.go(AppRoutes.bidanPemeriksaan);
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
        vm.pesanError ?? 'Pemeriksaan gagal disimpan. Silakan coba lagi.';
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
      pesan: 'Isian yang sudah Anda tulis akan hilang.',
      teksYa: 'Keluar',
      teksTidak: 'Lanjut mengisi',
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
    context.go(AppRoutes.bidanPemeriksaan);
  }

  Future<void> _pilihTanggalKontrol() async {
    final DateTime sekarang = DateTime.now();
    final DateTime hariIni = DateTime(sekarang.year, sekarang.month, sekarang.day);

    DateTime awal = hariIni.add(const Duration(days: 7));
    if (_tanggalKontrol != null && !_tanggalKontrol!.isBefore(hariIni)) {
      awal = _tanggalKontrol!;
    }

    final DateTime? hasil = await showDatePicker(
      context: context,
      initialDate: awal,
      firstDate: hariIni,
      lastDate: DateTime(hariIni.year + 2, hariIni.month, hariIni.day),
      helpText: 'Pilih tanggal kontrol',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (hasil == null || !mounted) {
      return;
    }

    setState(() {
      _tanggalKontrol = hasil;
      _kontrolTeksTanggal.text = '${hasil.day} ${_namaBulan[hasil.month - 1]} ${hasil.year}';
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
          setState(() {}); // memperbarui lencana tekanan darah & status ubah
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

  Widget _kolomKunjungan(PemeriksaanViewModel vm) {
    final bool memuat = vm.sedangMemuat && !_sudahDimuat;
    final List<_Opsi> opsi = _susunOpsi(vm);
    final bool menyimpan = vm.sedangMenyimpan;

    // ---- Sedang memuat: skeleton setinggi kolom
    if (memuat) {
      return KeyedSubtree(
        key: _kunci[_fKunjungan],
        child: const _Denyut(child: _Kotak(tinggi: 48)),
      );
    }

    // ---- Gagal memuat
    if (_gagalMuatOpsi != null && opsi.isEmpty) {
      return KeyedSubtree(
        key: _kunci[_fKunjungan],
        child: _BannerError(pesan: _gagalMuatOpsi!, onUlang: _muatOpsi),
      );
    }

    // ---- Tidak ada kunjungan yang siap diperiksa
    if (opsi.isEmpty) {
      return KeyedSubtree(
        key: _kunci[_fKunjungan],
        child: _PanelKosong(
          judul: 'Belum ada pasien yang siap diperiksa',
          pesan:
              'Panggil pasien dari menu Antrian terlebih dahulu, lalu kembali ke halaman ini.',
          tombol: 'Buka Antrian',
          onTombol: () => context.go(AppRoutes.bidanAntrian),
        ),
      );
    }

    // ---- Dropdown (bisa diketik untuk mencari nama pasien)
    final List<DropdownMenuEntry<String>> entri = [];
    for (final o in opsi) {
      entri.add(DropdownMenuEntry<String>(value: o.id, label: o.label));
    }

    return KeyedSubtree(
      key: _kunci[_fKunjungan],
      child: DropdownMenu<String>(
        // key berubah saat daftar selesai dimuat agar pilihan awal ikut tampil.
        key: ValueKey<String>('kunjungan-${opsi.length}-${_kunjunganId ?? ''}'),
        initialSelection: _kunjunganId,
        enabled: !menyimpan,
        expandedInsets: EdgeInsets.zero,
        enableFilter: true,
        requestFocusOnTap: true,
        menuHeight: 320,
        label: const Text('Kunjungan pasien *'),
        hintText: 'Pilih atau ketik nama pasien',
        helperText: 'Hanya pasien yang sudah dipanggil dan belum diperiksa.',
        leadingIcon: const Icon(Icons.person_search_outlined),
        errorText: _galat[_fKunjungan],
        dropdownMenuEntries: entri,
        onSelected: (nilai) {
          setState(() {
            _kunjunganId = nilai;
            _galat.remove(_fKunjungan);
          });
        },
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
        label: 'Tekanan darah $sis/$dia mmHg di atas 140/90. Periksa ulang dan catat pada diagnosa.',
        ikon: Icons.warning_amber_rounded,
        nada: _nadaMerah,
      );
    } else if (sis < 90 || dia < 60) {
      lencana = _Lencana(
        label: 'Tekanan darah $sis/$dia mmHg di bawah 90/60. Periksa ulang bila ada keluhan.',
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

  @override
  Widget build(BuildContext context) {
    final PemeriksaanViewModel vm = context.watch<PemeriksaanViewModel>();
    final bool menyimpan = vm.sedangMenyimpan;

    final List<TextInputFormatter> desimal = [
      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
      LengthLimitingTextInputFormatter(6),
    ];
    final List<TextInputFormatter> bulat = [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(3),
    ];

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
                    _Header(onKembali: menyimpan ? null : _batal),
                    const SizedBox(height: AppSpacing.s6),

                    // ---- 2. Ringkasan galat
                    if (_galat.isNotEmpty) ...[
                      _RingkasanGalat(jumlah: _galat.length),
                      const SizedBox(height: AppSpacing.s4),
                    ],

                    // ---- 3a. Kunjungan
                    _KartuSeksi(
                      ikon: Icons.person_search_outlined,
                      nada: _nadaBiru,
                      judul: 'Kunjungan pasien',
                      deskripsi: 'Pilih pasien yang akan diperiksa sekarang.',
                      anak: _kolomKunjungan(vm),
                    ),
                    const SizedBox(height: AppSpacing.s4),

                    // ---- 3b. Tanda vital
                    _KartuSeksi(
                      ikon: Icons.monitor_heart_outlined,
                      nada: _nadaHijau,
                      judul: 'Tanda vital',
                      deskripsi:
                          'Boleh dikosongkan, misalnya untuk layanan imunisasi.',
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
                                jenis: const TextInputType.numberWithOptions(
                                    decimal: true),
                                pembatas: desimal,
                              ),
                              _kolomTeks(
                                nama: _fTinggi,
                                label: 'Tinggi badan',
                                hint: '160,5',
                                satuan: 'cm',
                                ikon: Icons.height,
                                jenis: const TextInputType.numberWithOptions(
                                    decimal: true),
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
                      deskripsi:
                          'Catatan klinis. Diagnosa dapat dilengkapi lewat Ubah pemeriksaan.',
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
                ),
              ),
            ),
          ),

          // ---- 4. Bar aksi (menempel di bawah)
          _BarAksi(
            menyimpan: menyimpan,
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
  final VoidCallback? onKembali;

  const _Header({required this.onKembali});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton.outlined(
          tooltip: 'Kembali ke daftar pemeriksaan',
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
                  'Tambah Pemeriksaan',
                  style: tema.textTheme.headlineMedium,
                ),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Catat tanda vital, keluhan, diagnosa, dan jadwal kontrol pasien. '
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
// 4. BAR AKSI (Batal + Simpan)
// =============================================================================

class _BarAksi extends StatelessWidget {
  final bool menyimpan;
  final VoidCallback onBatal;
  final VoidCallback onSimpan;

  const _BarAksi({
    required this.menyimpan,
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

    // Tombol memakai kata kerja spesifik, dan berubah saat proses berjalan.
    final Widget simpan = FilledButton.icon(
      onPressed: menyimpan ? null : onSimpan,
      icon: menyimpan
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.save_outlined),
      label: Text(menyimpan ? 'Menyimpan...' : 'Simpan Pemeriksaan'),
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
// STATE: KOSONG / ERROR / MEMUAT
// =============================================================================

class _PanelKosong extends StatelessWidget {
  final String judul;
  final String pesan;
  final String tombol;
  final VoidCallback onTombol;

  const _PanelKosong({
    required this.judul,
    required this.pesan,
    required this.tombol,
    required this.onTombol,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s6),
      decoration: BoxDecoration(
        color: tema.colorScheme.surfaceContainerLow,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: tema.colorScheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.format_list_numbered,
                size: 28, color: tema.colorScheme.onPrimaryContainer),
          ),
          const SizedBox(height: AppSpacing.s3),
          Text(judul,
              textAlign: TextAlign.center, style: tema.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.s1),
          Text(pesan,
              textAlign: TextAlign.center, style: tema.textTheme.bodyMedium),
          const SizedBox(height: AppSpacing.s4),
          FilledButton(onPressed: onTombol, child: Text(tombol)),
        ],
      ),
    );
  }
}

class _BannerError extends StatelessWidget {
  final String pesan;
  final VoidCallback onUlang;

  const _BannerError({required this.pesan, required this.onUlang});

  @override
  Widget build(BuildContext context) {
    final Color warna = _nadaMerah.teks(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s2,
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
          Expanded(child: Text(pesan, style: TextStyle(color: warna))),
          TextButton(onPressed: onUlang, child: const Text('Coba Lagi')),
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
      label: 'Memuat daftar kunjungan',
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