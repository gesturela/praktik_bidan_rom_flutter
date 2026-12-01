import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/pemeriksaan_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/bidan/pemeriksaan_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// HALAMAN DETAIL PEMERIKSAAN (PERAN BIDAN)
//
// Lokasi : lib/views/bidan/pemeriksaan/show.dart
// Route  : AppRoutes.bidanPemeriksaanShow  (/bidan/pemeriksaan/:id)
//          Dibungkus BidanLayout lewat ShellRoute.
//
// Susunan halaman (mengikuti CRUD_DESIGN.md bagian 4B, semua full-width):
//   1. Header          : tombol kembali, judul, deskripsi, aksi (Ubah, Selesai)
//   2. Kartu profil    : ringkasan pasien + status kunjungan (full-width)
//   3. Kartu KPI       : Tekanan Darah | Berat Badan | Tinggi Badan | Kontrol
//   4. Peringatan      : muncul bila tekanan darah di luar rentang normal
//   5. Grid informasi  : (kiri) Catatan klinis, (kanan) Info kunjungan
//                        + Jadwal kontrol. Menjadi satu kolom di layar sempit.
//   6. Layanan terkait : pintasan ke Resep, Imunisasi, Pelayanan KB
//
// Prinsip UI/UX yang diterapkan:
//   - Visibilitas status sistem : skeleton saat memuat, spinner di tombol aksi,
//                                 indikator tipis saat memuat ulang
//   - Pencegahan error          : tombol "Tandai selesai" nonaktif bila status
//                                 sudah selesai/batal, konfirmasi sebelum aksi
//   - Pemulihan error           : panel galat + "Coba Lagi", 404 punya pesan
//                                 khusus, data lama tetap tampil bila gagal
//                                 memuat ulang
//   - Pengenalan, bukan ingatan : kolom kosong tertulis "Belum diisi" (bukan
//                                 dibiarkan hilang), satuan selalu disertakan
//   - Konsistensi               : komponen & warna sama dengan index/create/edit
//   - Aksesibilitas             : warna bukan satu-satunya penanda (ikon+teks),
//                                 target sentuh >= 44 dp, label Semantics,
//                                 teks catatan bisa diseleksi/disalin, hormati
//                                 Reduce Motion, kontras diatur per mode
//
// KONTRAK VIEW MODEL (view_models/bidan/pemeriksaan_view_model.dart)
// Halaman ini hanya MEMBACA / MEMANGGIL anggota berikut (semuanya sudah
// dipakai oleh index.dart dan edit.dart, jadi TIDAK ada tambahan baru):
//
//   // dari BaseViewModel
//   bool sedangMemuat;  bool sedangMenyimpan;  bool adaError;
//   String? pesanError;  ApiException? error;  void bersihkanError();
//
//   // milik PemeriksaanViewModel
//   PemeriksaanModel? detail;
//   Future<bool> muatDetail(String id);              // true = berhasil
//   Future<bool> selesai(PemeriksaanModel model);    // true = berhasil
//
// Jika view model disediakan di router (bukan di sini), hapus
// ChangeNotifierProvider di BidanPemeriksaanShow dan kembalikan _Halaman().
// =============================================================================

class BidanPemeriksaanShow extends StatelessWidget {
  /// Dari path /bidan/pemeriksaan/:id.
  final String id;

  const BidanPemeriksaanShow({super.key, required this.id});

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
String _rapi(num nilai) {
  if (nilai == nilai.roundToDouble()) {
    return nilai.toStringAsFixed(0);
  }
  return nilai.toString().replaceAll('.', ',');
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

/// True bila tanggal sudah lewat dibanding hari ini.
bool _sudahLewat(Object? nilai) {
  final String? teks = _teks(nilai);
  if (teks == null) {
    return false;
  }
  final DateTime? t = DateTime.tryParse(teks);
  if (t == null) {
    return false;
  }
  final DateTime sekarang = DateTime.now();
  final DateTime hariIni = DateTime(sekarang.year, sekarang.month, sekarang.day);
  return DateTime(t.year, t.month, t.day).isBefore(hariIni);
}

// =============================================================================
// ADAPTER MODEL -> TAMPILAN
//
// SATU-SATUNYA tempat yang menyentuh field PemeriksaanModel. Jika nama field
// di model Anda berbeda, cukup ubah factory _Data.dari() di bawah ini.
// Field yang diasumsikan (sama dengan index.dart & edit.dart): id, kunjunganId,
// beratBadanKg, tinggiBadanCm, tekananSistolik, tekananDiastolik, keluhanUtama,
// riwayatSakit, diagnosa, kontrolBerikutnya, serta (relasi dari API) namaPasien,
// tanggalKunjungan, noAntrian, statusKunjungan.
// =============================================================================

class _Tekanan {
  final String teks; // "120/80"
  final String ringkas; // "Normal" / "Tinggi" / "Rendah"
  final String pesan; // kalimat lengkap untuk banner
  final IconData ikon;
  final _Nada nada;
  final bool perluPerhatian;

  const _Tekanan({
    required this.teks,
    required this.ringkas,
    required this.pesan,
    required this.ikon,
    required this.nada,
    required this.perluPerhatian,
  });

  /// Sama dengan ambang di halaman Tambah: >= 140/90 tinggi, < 90/60 rendah.
  static _Tekanan? dari(num? sis, num? dia) {
    if (sis == null || dia == null) {
      return null;
    }
    final String teks = '${_rapi(sis)}/${_rapi(dia)}';

    if (sis >= 140 || dia >= 90) {
      return _Tekanan(
        teks: teks,
        ringkas: 'Tinggi',
        pesan:
            'Tekanan darah $teks mmHg di atas 140/90. Pastikan sudah dicatat pada diagnosa dan dipantau.',
        ikon: Icons.warning_amber_rounded,
        nada: _nadaMerah,
        perluPerhatian: true,
      );
    }
    if (sis < 90 || dia < 60) {
      return _Tekanan(
        teks: teks,
        ringkas: 'Rendah',
        pesan:
            'Tekanan darah $teks mmHg di bawah 90/60. Pantau bila pasien memiliki keluhan.',
        ikon: Icons.info_outline,
        nada: _nadaKuning,
        perluPerhatian: true,
      );
    }
    return _Tekanan(
      teks: teks,
      ringkas: 'Normal',
      pesan: 'Tekanan darah $teks mmHg dalam rentang normal.',
      ikon: Icons.check_circle_outline,
      nada: _nadaHijau,
      perluPerhatian: false,
    );
  }
}

class _Data {
  final PemeriksaanModel model;
  final String id;
  final String kunjunganId;
  final String pasien;
  final String? tanggalKunjungan;
  final String? noAntrian;
  final String status; // huruf kecil: diperiksa / selesai / batal / ...
  final String? berat; // sudah rapi, tanpa satuan
  final String? tinggi;
  final _Tekanan? tekanan;
  final String? keluhan;
  final String? riwayat;
  final String? diagnosa;
  final String? kontrol;
  final bool kontrolLewat;

  const _Data({
    required this.model,
    required this.id,
    required this.kunjunganId,
    required this.pasien,
    required this.tanggalKunjungan,
    required this.noAntrian,
    required this.status,
    required this.berat,
    required this.tinggi,
    required this.tekanan,
    required this.keluhan,
    required this.riwayat,
    required this.diagnosa,
    required this.kontrol,
    required this.kontrolLewat,
  });

  factory _Data.dari(PemeriksaanModel m, Map<String, dynamic> r) {
    final num? berat = _angka(m.beratBadanKg);
    final num? tinggi = _angka(m.tinggiBadanCm);

    return _Data(
      model: m,
      id: m.id.toString(),
      kunjunganId: m.kunjunganId.toString(),
      pasien: _teks(r['nama_pasien']) ?? 'Kunjungan #${m.kunjunganId}',
      tanggalKunjungan: _tanggal(r['tanggal_kunjungan']),
      noAntrian: _teks(r['no_antrian']),
      status: (_teks(r['status_kunjungan']) ?? '').toLowerCase(),
      berat: berat == null ? null : _rapi(berat),
      tinggi: tinggi == null ? null : _rapi(tinggi),
      tekanan: _Tekanan.dari(
        _angka(m.tekananSistolik),
        _angka(m.tekananDiastolik),
      ),
      keluhan: _teks(m.keluhanUtama),
      riwayat: _teks(m.riwayatSakit),
      diagnosa: _teks(m.diagnosa),
      kontrol: _tanggal(m.kontrolBerikutnya),
      kontrolLewat: _sudahLewat(m.kontrolBerikutnya),
    );
  }

  /// Pemeriksaan yang sudah selesai / batal tidak perlu ditandai selesai lagi.
  bool get bisaSelesai => status != 'selesai' && status != 'batal';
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

/// Banner berbentuk kotak membulat (untuk peringatan tekanan darah).
class _Banner extends StatelessWidget {
  final String pesan;
  final IconData ikon;
  final _Nada nada;

  const _Banner({required this.pesan, required this.ikon, required this.nada});

  @override
  Widget build(BuildContext context) {
    final Color warna = nada.teks(context);

    // liveRegion: pembaca layar membacakan peringatan saat data selesai dimuat.
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s4,
          vertical: AppSpacing.s3,
        ),
        decoration: BoxDecoration(
          color: nada.latar(context),
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: warna.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            Icon(ikon, color: warna),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Text(
                pesan,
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
// STATE HALAMAN
// =============================================================================

class _Halaman extends StatefulWidget {
  final String id;

  const _Halaman({required this.id});

  @override
  State<_Halaman> createState() => _HalamanState();
}

class _HalamanState extends State<_Halaman> {
  String? _gagalMuat; // pesan bila data gagal dimuat
  bool _tidakDitemukan = false; // true bila server menjawab 404

  @override
  void initState() {
    super.initState();

    // Dijalankan setelah frame pertama: view model memanggil notifyListeners()
    // saat memuat, dan itu tidak boleh terjadi di tengah proses build.
    WidgetsBinding.instance.addPostFrameCallback((_) => _muat());
  }

  // ---------------------------------------------------------------------------
  // MEMUAT DATA
  // ---------------------------------------------------------------------------

  Future<void> _muat() async {
    final PemeriksaanViewModel vm = context.read<PemeriksaanViewModel>();

    setState(() {
      _gagalMuat = null;
      _tidakDitemukan = false;
    });

    final bool berhasil = await vm.muatDetail(widget.id);
    if (!mounted) {
      return;
    }

    if (berhasil && vm.detail != null) {
      return; // build() membaca vm.detail langsung
    }

    final bool tidakAda = vm.error?.tidakDitemukan ?? false;
    setState(() {
      _tidakDitemukan = tidakAda;
      _gagalMuat = tidakAda
          ? 'Data pemeriksaan tidak ditemukan. Mungkin sudah dihapus.'
          : (vm.pesanError ?? 'Data pemeriksaan tidak dapat dimuat.');
    });
    vm.bersihkanError();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  void _kembali() => context.go(AppRoutes.bidanPemeriksaan);

  Future<void> _tandaiSelesai(_Data d) async {
    final PemeriksaanViewModel vm = context.read<PemeriksaanViewModel>();

    final bool yakin = await Notifier.konfirmasi(
      context,
      judul: 'Tandai selesai?',
      pesan: 'Pemeriksaan untuk "${d.pasien}" akan ditandai selesai.',
      teksYa: 'Ya, Selesaikan',
      warnaYa: AppColors.success,
    );
    if (!yakin || !mounted) {
      return;
    }

    final bool berhasil = await vm.selesai(d.model);
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Pemeriksaan "${d.pasien}" ditandai selesai.');
      await _muat(); // memuat ulang agar status terbaru tampil
    } else {
      Notifier.gagal(
        context,
        vm.pesanError ?? 'Pemeriksaan gagal ditandai selesai.',
      );
      vm.bersihkanError();
    }
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final PemeriksaanViewModel vm = context.watch<PemeriksaanViewModel>();

    final PemeriksaanModel? model = vm.detail;
    final _Data? d = model == null ? null : _Data.dari(model, vm.relasi(model.id));

    final bool pertamaMemuat = d == null && _gagalMuat == null;
    final bool gagalTanpaData = d == null && _gagalMuat != null;

    Widget isi;
    if (pertamaMemuat) {
      isi = const _SkeletonHalaman();
    } else if (gagalTanpaData) {
      isi = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(d: null, sibuk: false, onKembali: _kembali),
          const SizedBox(height: AppSpacing.s6),
          _PanelStatus(
            ikon: _tidakDitemukan
                ? Icons.search_off
                : ((vm.error?.masalahJaringan ?? false)
                    ? Icons.cloud_off_outlined
                    : Icons.error_outline),
            judul: _tidakDitemukan
                ? 'Pemeriksaan tidak ditemukan'
                : 'Data tidak dapat dimuat',
            pesan: _gagalMuat ?? 'Terjadi kesalahan. Silakan coba lagi.',
            tombol: _tidakDitemukan ? 'Kembali ke Daftar' : 'Coba Lagi',
            ikonTombol: _tidakDitemukan ? Icons.arrow_back : Icons.refresh,
            onTombol: _tidakDitemukan ? _kembali : _muat,
          ),
        ],
      );
    } else {
      isi = _IsiDetail(
        d: d!,
        sibuk: vm.sedangMenyimpan,
        memuatUlang: vm.sedangMemuat,
        galatMuatUlang: _gagalMuat,
        onKembali: _kembali,
        onMuatUlang: _muat,
        onUbah: () => context.go(AppRoutes.toBidanPemeriksaanEdit(d.id)),
        onSelesai: () => _tandaiSelesai(d),
        onResep: () =>
            context.go(AppRoutes.toBidanResep(pemeriksaanId: d.id)),
        onImunisasi: () =>
            context.go(AppRoutes.toBidanImunisasi(pemeriksaanId: d.id)),
        onKb: () => context.go(AppRoutes.toBidanKbShow(d.id)),
      );
    }

    return RefreshIndicator(
      onRefresh: _muat,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(child: isi),
      ),
    );
  }
}

// =============================================================================
// ISI HALAMAN SAAT DATA TERSEDIA
// =============================================================================

class _IsiDetail extends StatelessWidget {
  final _Data d;
  final bool sibuk; // sedang mengirim (tandai selesai)
  final bool memuatUlang; // sedang memuat ulang (data lama masih tampil)
  final String? galatMuatUlang;
  final VoidCallback onKembali;
  final VoidCallback onMuatUlang;
  final VoidCallback onUbah;
  final VoidCallback onSelesai;
  final VoidCallback onResep;
  final VoidCallback onImunisasi;
  final VoidCallback onKb;

  const _IsiDetail({
    required this.d,
    required this.sibuk,
    required this.memuatUlang,
    required this.galatMuatUlang,
    required this.onKembali,
    required this.onMuatUlang,
    required this.onUbah,
    required this.onSelesai,
    required this.onResep,
    required this.onImunisasi,
    required this.onKb,
  });

  @override
  Widget build(BuildContext context) {
    final _Tekanan? td = d.tekanan;

    // ---- Kartu KPI (ikon pastel di kiri, label kecil, angka tebal)
    final List<_DataKpi> kpi = [
      _DataKpi(
        ikon: Icons.favorite_border,
        label: 'Tekanan Darah',
        nilai: td == null ? '-' : td.teks,
        catatan: td == null ? 'Belum diisi' : 'mmHg · ${td.ringkas}',
        nada: td == null ? _nadaAbu : td.nada,
      ),
      _DataKpi(
        ikon: Icons.monitor_weight_outlined,
        label: 'Berat Badan',
        nilai: d.berat == null ? '-' : '${d.berat} kg',
        catatan: d.berat == null ? 'Belum diisi' : null,
        nada: _nadaHijau,
      ),
      _DataKpi(
        ikon: Icons.height,
        label: 'Tinggi Badan',
        nilai: d.tinggi == null ? '-' : '${d.tinggi} cm',
        catatan: d.tinggi == null ? 'Belum diisi' : null,
        nada: _nadaBiru,
      ),
      _DataKpi(
        ikon: Icons.event_repeat_outlined,
        label: 'Kontrol Berikutnya',
        nilai: d.kontrol ?? '-',
        catatan: d.kontrol == null
            ? 'Tidak dijadwalkan'
            : (d.kontrolLewat ? 'Tanggal sudah lewat' : null),
        nada: d.kontrolLewat ? _nadaKuning : _nadaPink,
      ),
    ];

    // ---- Kartu Catatan Klinis
    final Widget catatan = _KartuSeksi(
      ikon: Icons.edit_note_outlined,
      nada: _nadaKuning,
      judul: 'Catatan klinis',
      deskripsi: 'Keluhan, riwayat sakit, dan hasil penilaian bidan.',
      anak: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _BlokCatatan(judul: 'Keluhan utama', isi: d.keluhan),
          const Divider(height: AppSpacing.s6),
          _BlokCatatan(judul: 'Riwayat sakit', isi: d.riwayat),
          const Divider(height: AppSpacing.s6),
          _BlokCatatan(judul: 'Diagnosa', isi: d.diagnosa, tebal: true),
        ],
      ),
    );

    // ---- Kartu Info Kunjungan
    final Widget infoKunjungan = _KartuSeksi(
      ikon: Icons.person_outline,
      nada: _nadaBiru,
      judul: 'Informasi kunjungan',
      deskripsi: 'Pasien dan antrian yang diperiksa.',
      anak: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _BarisInfo(
            ikon: Icons.person_outline,
            label: 'Nama pasien',
            teks: d.pasien,
          ),
          const SizedBox(height: AppSpacing.s4),
          _BarisInfo(
            ikon: Icons.calendar_today_outlined,
            label: 'Tanggal kunjungan',
            teks: d.tanggalKunjungan,
          ),
          const SizedBox(height: AppSpacing.s4),
          _BarisInfo(
            ikon: Icons.format_list_numbered,
            label: 'Nomor antrian',
            teks: d.noAntrian,
          ),
          const SizedBox(height: AppSpacing.s4),
          _BarisInfo(
            ikon: Icons.flag_outlined,
            label: 'Status kunjungan',
            isiWidget: Align(
              alignment: Alignment.centerLeft,
              child: _LencanaStatus(status: d.status),
            ),
          ),
          const SizedBox(height: AppSpacing.s4),
          _BarisInfo(
            ikon: Icons.tag,
            label: 'Kode',
            teks: 'Pemeriksaan #${d.id} · Kunjungan #${d.kunjunganId}',
          ),
        ],
      ),
    );

    // ---- Kartu Layanan Terkait
    final Widget layanan = _KartuSeksi(
      ikon: Icons.link,
      nada: _nadaPink,
      judul: 'Layanan terkait',
      deskripsi: 'Data lain yang tercatat pada pemeriksaan ini.',
      anak: _Grid(
        anak: [
          _TileTautan(
            ikon: Icons.receipt_long_outlined,
            judul: 'Resep obat',
            deskripsi: 'Obat yang diresepkan',
            onTap: onResep,
          ),
          _TileTautan(
            ikon: Icons.vaccines_outlined,
            judul: 'Imunisasi',
            deskripsi: 'Imunisasi yang diberikan',
            onTap: onImunisasi,
          ),
          _TileTautan(
            ikon: Icons.family_restroom_outlined,
            judul: 'Pelayanan KB',
            deskripsi: 'Metode KB pasien',
            onTap: onKb,
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ---- 1. Header
        _Header(
          d: d,
          sibuk: sibuk,
          onKembali: onKembali,
          onUbah: onUbah,
          onSelesai: onSelesai,
        ),

        // Indikator tipis saat memuat ulang (tinggi tetap agar tidak "loncat").
        SizedBox(
          height: AppSpacing.s4,
          child: memuatUlang
              ? const Align(
                  alignment: Alignment.center,
                  child: LinearProgressIndicator(minHeight: 3),
                )
              : null,
        ),

        // Galat saat data lama masih tampil (mis. gagal memuat ulang).
        if (galatMuatUlang != null) ...[
          _BannerError(pesan: galatMuatUlang!, onUlang: onMuatUlang),
          const SizedBox(height: AppSpacing.s4),
        ],

        // ---- 2. Kartu profil
        _KartuProfil(d: d),
        const SizedBox(height: AppSpacing.s4),

        // ---- 3. KPI
        _BarisKpi(kartu: kpi),
        const SizedBox(height: AppSpacing.s4),

        // ---- 4. Peringatan tekanan darah
        if (td != null && td.perluPerhatian) ...[
          _Banner(pesan: td.pesan, ikon: td.ikon, nada: td.nada),
          const SizedBox(height: AppSpacing.s4),
        ],

        // ---- 5. Grid informasi (2 kolom di layar lebar)
        LayoutBuilder(
          builder: (context, k) {
            if (k.maxWidth >= 900) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: catatan),
                  const SizedBox(width: AppSpacing.s4),
                  Expanded(flex: 2, child: infoKunjungan),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                catatan,
                const SizedBox(height: AppSpacing.s4),
                infoKunjungan,
              ],
            );
          },
        ),
        const SizedBox(height: AppSpacing.s4),

        // ---- 6. Layanan terkait
        layanan,
        const SizedBox(height: AppSpacing.s4),
      ],
    );
  }
}

// =============================================================================
// 1. HEADER (kembali, judul, aksi)
// =============================================================================

class _Header extends StatelessWidget {
  final _Data? d; // null saat belum ada data (aksi disembunyikan)
  final bool sibuk;
  final VoidCallback onKembali;
  final VoidCallback? onUbah;
  final VoidCallback? onSelesai;

  const _Header({
    required this.d,
    required this.sibuk,
    required this.onKembali,
    this.onUbah,
    this.onSelesai,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget judul = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton.outlined(
          tooltip: 'Kembali ke daftar pemeriksaan',
          icon: const Icon(Icons.arrow_back),
          onPressed: sibuk ? null : onKembali,
        ),
        const SizedBox(width: AppSpacing.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'Detail Pemeriksaan',
                  style: tema.textTheme.headlineMedium,
                ),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Tanda vital, catatan klinis, dan jadwal kontrol pasien.',
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );

    final _Data? data = d;
    if (data == null) {
      return judul;
    }

    // Tombol memakai kata kerja spesifik; spinner muncul saat proses berjalan.
    final Widget ubah = OutlinedButton.icon(
      onPressed: sibuk ? null : onUbah,
      icon: const Icon(Icons.edit_outlined),
      label: const Text('Ubah'),
    );

    final Widget selesai = FilledButton.icon(
      onPressed: (sibuk || !data.bisaSelesai) ? null : onSelesai,
      icon: sibuk
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.task_alt),
      label: Text(sibuk ? 'Memproses...' : 'Tandai Selesai'),
    );

    return LayoutBuilder(
      builder: (context, k) {
        if (k.maxWidth >= 820) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: judul),
              const SizedBox(width: AppSpacing.s4),
              ubah,
              const SizedBox(width: AppSpacing.s3),
              selesai,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            judul,
            const SizedBox(height: AppSpacing.s4),
            Row(
              children: [
                Expanded(child: ubah),
                const SizedBox(width: AppSpacing.s3),
                Expanded(flex: 2, child: selesai),
              ],
            ),
          ],
        );
      },
    );
  }
}

// =============================================================================
// 2. KARTU PROFIL (ringkasan pasien + status; full-width)
// =============================================================================

class _KartuProfil extends StatelessWidget {
  final _Data d;

  const _KartuProfil({required this.d});

  Widget _info(BuildContext context, IconData ikon, String teks) {
    final tema = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(ikon, size: 16, color: tema.colorScheme.onSurfaceVariant),
        const SizedBox(width: AppSpacing.s1),
        Text(teks, style: tema.textTheme.bodySmall),
      ],
    );
  }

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
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: tema.colorScheme.primaryContainer,
              borderRadius: AppRadius.xlAll,
            ),
            child: Icon(
              Icons.monitor_heart_outlined,
              size: 28,
              color: tema.colorScheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(width: AppSpacing.s4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  d.pasien,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: tema.textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.s1),
                Wrap(
                  spacing: AppSpacing.s4,
                  runSpacing: AppSpacing.s1,
                  children: [
                    _info(context, Icons.tag, 'Pemeriksaan #${d.id}'),
                    if (d.tanggalKunjungan != null)
                      _info(context, Icons.calendar_today_outlined,
                          d.tanggalKunjungan!),
                    if (d.noAntrian != null)
                      _info(context, Icons.format_list_numbered,
                          'Antrian No. ${d.noAntrian}'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.s3),
          _LencanaStatus(status: d.status),
        ],
      ),
    );
  }
}

// =============================================================================
// 3. KARTU KPI (ikon pastel di kiri, label kecil, angka tebal)
// =============================================================================

class _DataKpi {
  final IconData ikon;
  final String label;
  final String nilai;
  final String? catatan;
  final _Nada nada;

  const _DataKpi({
    required this.ikon,
    required this.label,
    required this.nilai,
    required this.nada,
    this.catatan,
  });
}

/// Jumlah kolom KPI mengikuti lebar area konten (bukan lebar layar),
/// karena sebagian layar dipakai sidebar.
int _kolomKpi(double lebar) {
  if (lebar >= 900) {
    return 4;
  }
  if (lebar >= 340) {
    return 2;
  }
  return 1;
}

class _BarisKpi extends StatelessWidget {
  final List<_DataKpi> kartu;

  const _BarisKpi({required this.kartu});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, k) {
        const double jarak = AppSpacing.s4;
        final int kolom = _kolomKpi(k.maxWidth);
        final double lebar = (k.maxWidth - jarak * (kolom - 1)) / kolom;

        final List<Widget> isi = [];
        for (final data in kartu) {
          isi.add(SizedBox(width: lebar, child: _KartuKpi(data: data)));
        }

        return Wrap(spacing: jarak, runSpacing: jarak, children: isi);
      },
    );
  }
}

class _KartuKpi extends StatelessWidget {
  final _DataKpi data;

  const _KartuKpi({required this.data});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    // MergeSemantics: pembaca layar membacakan "Berat Badan, 55 kg" sekaligus.
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.s4),
        decoration: BoxDecoration(
          color: tema.colorScheme.surface,
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: tema.colorScheme.outlineVariant),
          boxShadow: AppShadows.sm,
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: data.nada.latar(context),
                borderRadius: AppRadius.lgAll,
              ),
              child: Icon(data.ikon, color: data.nada.teks(context)),
            ),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    data.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.bodySmall,
                  ),
                  Text(
                    data.nilai,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  if (data.catatan != null)
                    Text(
                      data.catatan!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.labelSmall,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// 5. KARTU SEKSI & KOMPONEN ISI
// =============================================================================

/// Judul + ikon pastel di kiri, isi di bawah; mengisi 100% lebar kolomnya.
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

/// Satu catatan klinis. Bila kosong tampil "Belum diisi" (bukan dihilangkan),
/// sehingga bidan tahu kolom itu memang kosong. Teks bisa diseleksi & disalin.
class _BlokCatatan extends StatelessWidget {
  final String judul;
  final String? isi;
  final bool tebal;

  const _BlokCatatan({required this.judul, required this.isi, this.tebal = false});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(judul, style: tema.textTheme.bodySmall),
        const SizedBox(height: AppSpacing.s1),
        if (isi == null)
          Text(
            'Belum diisi',
            style: tema.textTheme.bodyMedium?.copyWith(
              color: tema.colorScheme.onSurfaceVariant,
              fontStyle: FontStyle.italic,
            ),
          )
        else
          SelectableText(
            isi!,
            style: tema.textTheme.bodyLarge?.copyWith(
              fontWeight: tebal ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
      ],
    );
  }
}

/// Satu baris "ikon + label kecil + nilai". Nilai berupa teks ([teks]) atau
/// widget bebas ([isiWidget]). Bila teks null -> "Belum diisi".
class _BarisInfo extends StatelessWidget {
  final IconData ikon;
  final String label;
  final String? teks;
  final Widget? isiWidget;

  const _BarisInfo({
    required this.ikon,
    required this.label,
    this.teks,
    this.isiWidget,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    Widget nilai;
    if (isiWidget != null) {
      nilai = isiWidget!;
    } else if (teks == null) {
      nilai = Text(
        'Belum diisi',
        style: tema.textTheme.bodyMedium?.copyWith(
          color: tema.colorScheme.onSurfaceVariant,
          fontStyle: FontStyle.italic,
        ),
      );
    } else {
      nilai = Text(
        teks!,
        style: tema.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
      );
    }

    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ikon, size: 20, color: tema.colorScheme.onSurfaceVariant),
          const SizedBox(width: AppSpacing.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: tema.textTheme.bodySmall),
                const SizedBox(height: 2),
                nilai,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Pintasan ke halaman turunan (resep / imunisasi / KB). Tinggi >= 56 dp.
class _TileTautan extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String deskripsi;
  final VoidCallback onTap;

  const _TileTautan({
    required this.ikon,
    required this.judul,
    required this.deskripsi,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Material(
      color: tema.colorScheme.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.lgAll,
        side: BorderSide(color: tema.colorScheme.outlineVariant),
      ),
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s3,
              vertical: AppSpacing.s3,
            ),
            child: Row(
              children: [
                Icon(ikon, color: tema.colorScheme.primary),
                const SizedBox(width: AppSpacing.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(judul, style: tema.textTheme.titleSmall),
                      Text(deskripsi, style: tema.textTheme.bodySmall),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right,
                    color: tema.colorScheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Grid responsif untuk tile (mengikuti lebar kartu): >=720 -> 3 kolom,
/// >=480 -> 2 kolom, selain itu 1.
class _Grid extends StatelessWidget {
  final List<Widget> anak;

  const _Grid({required this.anak});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, k) {
        const double jarak = AppSpacing.s3;
        int kolom = 1;
        if (k.maxWidth >= 720) {
          kolom = 3;
        } else if (k.maxWidth >= 480) {
          kolom = 2;
        }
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
// STATE: ERROR / MEMUAT
// =============================================================================

/// Panel galat di tengah kontainer full-width.
class _PanelStatus extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String tombol;
  final IconData ikonTombol;
  final VoidCallback onTombol;

  const _PanelStatus({
    required this.ikon,
    required this.judul,
    required this.pesan,
    required this.tombol,
    required this.ikonTombol,
    required this.onTombol,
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
            child: Icon(ikon,
                size: 32, color: tema.colorScheme.onPrimaryContainer),
          ),
          const SizedBox(height: AppSpacing.s4),
          Text(judul,
              textAlign: TextAlign.center, style: tema.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.s1),
          Text(pesan,
              textAlign: TextAlign.center, style: tema.textTheme.bodyMedium),
          const SizedBox(height: AppSpacing.s4),
          OutlinedButton.icon(
            onPressed: onTombol,
            icon: Icon(ikonTombol),
            label: Text(tombol),
          ),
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
      label: 'Memuat detail pemeriksaan',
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
  final double? lebar;

  const _Kotak({required this.tinggi, this.lebar});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: lebar,
      height: tinggi,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: AppRadius.lgAll,
      ),
    );
  }
}

/// Skeleton yang meniru susunan halaman: header, profil, KPI, dua kartu.
class _SkeletonHalaman extends StatelessWidget {
  const _SkeletonHalaman();

  @override
  Widget build(BuildContext context) {
    return _Denyut(
      child: LayoutBuilder(
        builder: (context, k) {
          const double jarak = AppSpacing.s4;
          final int kolom = _kolomKpi(k.maxWidth);
          final double lebarKpi = (k.maxWidth - jarak * (kolom - 1)) / kolom;

          final List<Widget> kpi = [];
          for (int i = 0; i < 4; i++) {
            kpi.add(_Kotak(tinggi: 82, lebar: lebarKpi));
          }

          final Widget kartuBesar = const _Kotak(tinggi: 260);

          Widget dua;
          if (k.maxWidth >= 900) {
            dua = Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: kartuBesar),
                const SizedBox(width: jarak),
                const Expanded(flex: 2, child: _Kotak(tinggi: 260)),
              ],
            );
          } else {
            dua = Column(
              children: [
                kartuBesar,
                const SizedBox(height: jarak),
                const _Kotak(tinggi: 220),
              ],
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _Kotak(tinggi: 48),
              const SizedBox(height: AppSpacing.s6),
              const _Kotak(tinggi: 88),
              const SizedBox(height: jarak),
              Wrap(spacing: jarak, runSpacing: jarak, children: kpi),
              const SizedBox(height: jarak),
              dua,
            ],
          );
        },
      ),
    );
  }
}