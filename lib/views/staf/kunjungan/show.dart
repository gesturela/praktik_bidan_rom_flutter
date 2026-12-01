import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/kehamilan_model.dart';
import '../../../models/kunjungan_layanan_model.dart';
import '../../../models/kunjungan_model.dart';
import '../../../models/pasien_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/staf/kunjungan_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman Detail Kunjungan (peran Staf).
///
/// Dipakai router:
///   StafKunjunganShow(id: state.pathParameters['id']!)
///
/// Mengikuti CRUD_DESIGN.md (bagian 4B): header penuh -> kartu ringkasan
/// (ikon di kiri, warna pastel) -> grid 2 kolom di desktop / 1 kolom di
/// mobile. Semua kartu selebar area kerja (tanpa celah di kanan).
///
/// ISI HALAMAN
///  - Header        : tombol kembali, judul, no. antrian, lencana status.
///  - Kartu ringkas : No. antrian, jam dipanggil, jumlah layanan, total tagihan.
///  - Aksi          : Ubah, Kelola layanan, Lihat tagihan, Batalkan kunjungan
///                    (hanya yang relevan dengan status; yang terkunci diberi alasan).
///  - Informasi     : tanggal, status, waktu, pendaftar.
///  - Alur status   : Terdaftar -> Dipanggil -> Diperiksa -> Selesai (atau Dibatalkan).
///  - Layanan       : daftar layanan + harga + total.
///  - Pasien        : nama, umur, no. HP, tautan ke data pasien.
///  - Kehamilan     : kehamilan yang terkait (jika ada).
///
/// Prinsip UI/UX yang diterapkan:
///  - Visibility of system status : skeleton saat memuat, tiap kartu punya
///                                  status memuat / gagal / kosong sendiri,
///                                  alur status menandai tahap saat ini.
///  - Match real world            : bahasa sehari-hari, "Selasa, 1 Des 2026", "Rp 150.000".
///  - User control & freedom      : kembali, tarik-untuk-muat-ulang, konfirmasi
///                                  sebelum membatalkan (data tidak dihapus).
///  - Consistency & standards     : struktur, warna, komponen sama dengan
///                                  index.dart / edit.dart / create.dart.
///  - Error prevention            : tombol tidak bisa ditekan dua kali, aksi
///                                  yang tidak boleh dinonaktifkan + alasan.
///  - Recognition > recall        : semua aksi terlihat di satu kartu, bukan
///                                  tersembunyi di menu.
///  - Help users recover          : gagal memuat -> "Coba lagi" (per kartu).
///  - Accessibility               : target sentuh >= 48 dp, Semantics, status
///                                  tidak hanya dengan warna (ikon + teks),
///                                  hormati "kurangi animasi".
///  - Responsif                   : desktop = 2 kolom, mobile = 1 kolom.
///
/// KONTRAK DATA dari KunjunganViewModel (staf) — sesuaikan view model Anda:
///
///   // --- Sudah ada (dipakai edit.dart) ---
///   Future<KunjunganModel?> ambilDetail(String id);       // GET /staf/kunjungan/{id}
///   Future<PasienModel?> ambilPasien(String id);          // GET /staf/pasien/{id}
///   List<KehamilanModel> daftarKehamilan;
///   Future<void> muatKehamilan(String pasienId);          // GET /staf/kehamilan?pasien_id=
///   Future<bool> batal(String id);                        // PATCH /staf/kunjungan/{id}/batal
///
///   // --- BARU, dibutuhkan halaman ini ---
///   // GET /staf/kunjungan-layanan?kunjungan_id=  -> true bila berhasil.
///   List<KunjunganLayananModel> daftarLayananKunjungan;
///   Future<bool> muatLayananKunjungan(String kunjunganId);
///
///   // + dari BaseViewModel: error, pesanError
///
/// Properti model hanya dibaca di adapter (_DataKunjungan, _DataPasien,
/// _DataKehamilan, _DataLayanan). Jika nama properti model berbeda, ubah di
/// sana saja. Dua properti yang BELUM dipakai halaman lain dan perlu dicek:
///   KunjunganModel.waktuSelesai, KunjunganModel.didaftarkanOleh
///   KunjunganLayananModel.layananId, .harga (nama layanan dicocokkan dari LayananModel)
class StafKunjunganShow extends StatelessWidget {
  final String id;

  const StafKunjunganShow({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<KunjunganViewModel>(
      create: (_) => KunjunganViewModel(),
      child: _IsiHalaman(id: id),
    );
  }
}

// =============================================================================
// ADAPTER (model -> tampilan)
// =============================================================================

class _DataKunjungan {
  final String id;
  final String pasienId;
  final String namaPasien;
  final String? kehamilanId;
  final dynamic tanggal; // String 'yyyy-MM-dd' atau DateTime
  final int noAntrian;
  final String status;
  final dynamic waktuDipanggil;
  final dynamic waktuSelesai;
  final String didaftarkanOleh;

  const _DataKunjungan({
    required this.id,
    required this.pasienId,
    required this.namaPasien,
    required this.kehamilanId,
    required this.tanggal,
    required this.noAntrian,
    required this.status,
    required this.waktuDipanggil,
    required this.waktuSelesai,
    required this.didaftarkanOleh,
  });

  factory _DataKunjungan.dari(KunjunganModel k, {String? namaPasien}) {
    return _DataKunjungan(
      id: k.id.toString(),
      pasienId: k.pasienId.toString(),
      namaPasien: namaPasien ?? 'Pasien #${k.pasienId}',
      kehamilanId: k.kehamilanId?.toString(),
      tanggal: k.tanggal,
      noAntrian: k.noAntrian,
      status: k.status.toLowerCase(),
      waktuDipanggil: k.waktuDipanggil,
      waktuSelesai: k.waktuSelesai,
      didaftarkanOleh: 'Pengguna #${k.didaftarkanOleh}',
    );
  }

  /// Salinan dengan nama pasien (diisi setelah PasienModel dimuat).
  _DataKunjungan denganNama(String nama) => _DataKunjungan(
        id: id,
        pasienId: pasienId,
        namaPasien: nama,
        kehamilanId: kehamilanId,
        tanggal: tanggal,
        noAntrian: noAntrian,
        status: status,
        waktuDipanggil: waktuDipanggil,
        waktuSelesai: waktuSelesai,
        didaftarkanOleh: didaftarkanOleh,
      );

  /// Kunjungan hanya boleh diubah / dibatalkan sebelum diperiksa.
  bool get bisaUbah => status == 'menunggu' || status == 'dipanggil';
  bool get bisaBatal => bisaUbah;
  bool get bisaKelolaLayanan => status != 'batal';
  bool get bisaLihatTagihan => status == 'selesai';
}

class _DataPasien {
  final String nama;
  final dynamic tanggalLahir;
  final String noHp;

  const _DataPasien({
    required this.nama,
    required this.tanggalLahir,
    required this.noHp,
  });

  factory _DataPasien.dari(PasienModel p) {
    return _DataPasien(
      nama: p.nama,
      tanggalLahir: p.tanggalLahir,
      noHp: p.noHpPribadi,
    );
  }

  String get umur {
    final DateTime? lahir = _keTanggal(tanggalLahir);
    if (lahir == null) {
      return '-';
    }
    final DateTime now = DateTime.now();
    int tahun = now.year - lahir.year;
    if (now.month < lahir.month ||
        (now.month == lahir.month && now.day < lahir.day)) {
      tahun--;
    }
    return '$tahun tahun';
  }
}

class _DataKehamilan {
  final String id;
  final int kehamilanKe;
  final dynamic hpht;
  final dynamic tanggalBerakhir;

  const _DataKehamilan({
    required this.id,
    required this.kehamilanKe,
    required this.hpht,
    required this.tanggalBerakhir,
  });

  factory _DataKehamilan.dari(KehamilanModel k) {
    return _DataKehamilan(
      id: k.id.toString(),
      kehamilanKe: k.kehamilanKe,
      hpht: k.hpht,
      tanggalBerakhir: k.tanggalBerakhir,
    );
  }

  /// Kehamilan masih berjalan bila belum ada tanggal berakhir.
  bool get aktif => _keTanggal(tanggalBerakhir) == null;

  /// Perkiraan usia kehamilan dari HPHT, mis. "28 minggu". Null bila tidak masuk akal.
  String? get usia {
    final DateTime? h = _keTanggal(hpht);
    if (h == null || !aktif) {
      return null;
    }
    final int minggu = DateTime.now().difference(h).inDays ~/ 7;
    if (minggu < 0 || minggu > 45) {
      return null;
    }
    return '$minggu minggu';
  }
}

class _DataLayanan {
  final String nama;
  final double harga;

  const _DataLayanan({required this.nama, required this.harga});

  factory _DataLayanan.dari(KunjunganLayananModel l, {String? nama}) {
    return _DataLayanan(
      nama: nama ?? 'Layanan #${l.layananId}',
      harga: _keAngka(l.harga),
    );
  }
}

// =============================================================================
// FORMAT & STATUS
// =============================================================================

const List<String> _bulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

const List<String> _hari = [
  'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu',
];

DateTime? _keTanggal(dynamic nilai) {
  if (nilai is DateTime) {
    return nilai;
  }
  if (nilai is String && nilai.isNotEmpty) {
    return DateTime.tryParse(nilai);
  }
  return null;
}

/// Harga dari API bisa int, double, atau teks ("150000.00").
double _keAngka(dynamic nilai) {
  if (nilai is num) {
    return nilai.toDouble();
  }
  if (nilai is String) {
    return double.tryParse(nilai) ?? 0;
  }
  return 0;
}

String _dua(int n) => n.toString().padLeft(2, '0');

/// 2026-12-01 -> "1 Des 2026"
String _formatTanggal(dynamic nilai) {
  final DateTime? t = _keTanggal(nilai);
  if (t == null) {
    return '-';
  }
  return '${t.day} ${_bulan[t.month - 1]} ${t.year}';
}

/// -> "Selasa, 1 Des 2026"
String _formatTanggalPanjang(dynamic nilai) {
  final DateTime? t = _keTanggal(nilai);
  if (t == null) {
    return '-';
  }
  return '${_hari[t.weekday - 1]}, ${_formatTanggal(t)}';
}

/// -> "09:30" (tanda "-" jika kosong)
String _formatJam(dynamic nilai) {
  final DateTime? t = _keTanggal(nilai);
  if (t == null) {
    return '-';
  }
  return '${_dua(t.hour)}:${_dua(t.minute)}';
}

/// -> "1 Des 2026, 09:30" (tanda "-" jika kosong)
String _formatWaktu(dynamic nilai) {
  final DateTime? t = _keTanggal(nilai);
  if (t == null) {
    return '-';
  }
  return '${_formatTanggal(t)}, ${_formatJam(t)}';
}

/// 150000 -> "Rp 150.000"
String _rupiah(double nilai) {
  final String angka = nilai.round().abs().toString();
  final StringBuffer hasil = StringBuffer();
  for (int i = 0; i < angka.length; i++) {
    if (i > 0 && (angka.length - i) % 3 == 0) {
      hasil.write('.');
    }
    hasil.write(angka[i]);
  }
  final String minus = nilai < 0 ? '-' : '';
  return '${minus}Rp ${hasil.toString()}';
}

/// Tampilan satu status. Penanda TIDAK hanya warna: ada ikon + teks.
class _InfoStatus {
  final String label;
  final IconData ikon;
  final Color latar;
  final Color teks;
  const _InfoStatus(this.label, this.ikon, this.latar, this.teks);
}

const Map<String, _InfoStatus> _daftarStatus = {
  'menunggu': _InfoStatus('Menunggu', Icons.hourglass_empty,
      Color(0xFFFEF3C7), Color(0xFF92400E)),
  'dipanggil': _InfoStatus('Dipanggil', Icons.campaign_outlined,
      Color(0xFFE0F2FE), Color(0xFF075985)),
  'diperiksa': _InfoStatus('Diperiksa', Icons.medical_services_outlined,
      Color(0xFFEDE9FE), Color(0xFF5B21B6)),
  'selesai': _InfoStatus('Selesai', Icons.check_circle_outline,
      Color(0xFFD1FAE5), Color(0xFF065F46)),
  'batal': _InfoStatus('Batal', Icons.cancel_outlined,
      Color(0xFFFEE2E2), Color(0xFF991B1B)),
};

_InfoStatus _infoStatus(String status) {
  return _daftarStatus[status] ??
      _InfoStatus(status, Icons.help_outline, const Color(0xFFF1F5F9),
          const Color(0xFF334155));
}

// =============================================================================
// ISI HALAMAN
// =============================================================================

enum _Fase { memuat, gagal, siap }

class _IsiHalaman extends StatefulWidget {
  final String id;
  const _IsiHalaman({required this.id});

  @override
  State<_IsiHalaman> createState() => _IsiHalamanState();
}

class _IsiHalamanState extends State<_IsiHalaman> {
  // ---- Data utama
  _Fase _fase = _Fase.memuat;
  String? _pesanMuat;
  bool _tidakDitemukan = false;
  _DataKunjungan? _data;

  // ---- Data pendukung (masing-masing punya status sendiri)
  _DataPasien? _pasien;
  bool _pasienMemuat = false;
  bool _kehamilanMemuat = false;
  bool _layananMemuat = false;
  bool _layananGagal = false;

  // ---- Aksi
  bool _sedangBatal = false; // pengaman klik ganda

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _muat());
  }

  // ---------------------------------------------------------------------------
  // MEMUAT DATA
  // ---------------------------------------------------------------------------

  /// [diam] = true: muat ulang tanpa skeleton (data lama tetap terlihat).
  Future<void> _muat({bool diam = false}) async {
    if (!diam || _data == null) {
      setState(() {
        _fase = _Fase.memuat;
        _pesanMuat = null;
        _tidakDitemukan = false;
      });
    }

    final vm = context.read<KunjunganViewModel>();
    final KunjunganModel? model = await vm.ambilDetail(widget.id);
    if (!mounted) {
      return;
    }

    if (model == null) {
      // Muat ulang diam-diam gagal: pertahankan data lama, beri tahu pengguna.
      if (diam && _data != null) {
        Notifier.gagal(
          context,
          vm.pesanError ?? 'Data belum dapat diperbarui.',
        );
        return;
      }
      setState(() {
        _fase = _Fase.gagal;
        _tidakDitemukan = vm.error?.tidakDitemukan ?? false;
        _pesanMuat = vm.pesanError ?? 'Data kunjungan belum dapat dimuat.';
      });
      return;
    }

    final _DataKunjungan d = _DataKunjungan.dari(model);
    setState(() {
      _data = d;
      _fase = _Fase.siap;
    });

    // Data pendukung dimuat di belakang layar: halaman sudah bisa dibaca.
    unawaited(_muatPendukung(d));
  }

  Future<void> _muatPendukung(_DataKunjungan d) async {
    final vm = context.read<KunjunganViewModel>();
    setState(() {
      _pasienMemuat = true;
      _kehamilanMemuat = d.kehamilanId != null;
      _layananMemuat = true;
      _layananGagal = false;
    });

    final Future<PasienModel?> pasien = vm.ambilPasien(d.pasienId);
    final Future<void> kehamilan = d.kehamilanId == null
        ? Future<void>.value()
        : vm.muatKehamilan(d.pasienId);
    final Future<bool> layanan = vm.muatLayananKunjungan(d.id);

    final PasienModel? p = await pasien;
    if (mounted) {
      setState(() {
        _pasien = p == null ? null : _DataPasien.dari(p);
        if (p != null) {
          _data = _data?.denganNama(p.nama);
        }
        _pasienMemuat = false;
      });
    }

    await kehamilan;
    if (mounted) {
      setState(() => _kehamilanMemuat = false);
    }

    final bool layananOk = await layanan;
    if (mounted) {
      setState(() {
        _layananMemuat = false;
        _layananGagal = !layananOk;
      });
    }
  }

  Future<void> _muatUlangLayanan() async {
    final _DataKunjungan? d = _data;
    if (d == null) {
      return;
    }
    setState(() {
      _layananMemuat = true;
      _layananGagal = false;
    });
    final bool ok =
        await context.read<KunjunganViewModel>().muatLayananKunjungan(d.id);
    if (!mounted) {
      return;
    }
    setState(() {
      _layananMemuat = false;
      _layananGagal = !ok;
    });
  }

  Future<void> _muatUlangPasien() async {
    final _DataKunjungan? d = _data;
    if (d == null) {
      return;
    }
    setState(() => _pasienMemuat = true);
    final PasienModel? p =
        await context.read<KunjunganViewModel>().ambilPasien(d.pasienId);
    if (!mounted) {
      return;
    }
    setState(() {
      _pasien = p == null ? null : _DataPasien.dari(p);
        if (p != null) {
          _data = _data?.denganNama(p.nama);
        }
      _pasienMemuat = false;
    });
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  void _kembali() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.stafKunjungan);
    }
  }

  void _ubah() => context.go(AppRoutes.toStafKunjunganEdit(widget.id));

  void _kelolaLayanan() =>
      context.go(AppRoutes.toStafKunjunganLayanan(kunjunganId: widget.id));

  void _tambahLayanan() => context
      .go(AppRoutes.toStafKunjunganLayananCreate(kunjunganId: widget.id));

  void _lihatTagihan() => context.go(AppRoutes.toStafTagihanShow(widget.id));

  void _lihatPasien() {
    final _DataKunjungan? d = _data;
    if (d != null) {
      context.go(AppRoutes.toStafPasienShow(d.pasienId));
    }
  }

  void _lihatKehamilan(String kehamilanId) =>
      context.go(AppRoutes.toStafKehamilanShow(kehamilanId));

  Future<void> _batalkan() async {
    final _DataKunjungan? d = _data;
    if (d == null || _sedangBatal || !d.bisaBatal) {
      return;
    }

    final bool yakin = await Notifier.konfirmasi(
      context,
      judul: 'Batalkan kunjungan?',
      pesan: 'Antrian nomor ${d.noAntrian} atas nama ${d.namaPasien} akan '
          'dibatalkan. Data tidak dihapus dan tetap tercatat.',
      teksYa: 'Batalkan kunjungan',
      teksTidak: 'Kembali',
      warnaYa: AppColors.danger,
    );
    if (!yakin || !mounted) {
      return;
    }

    final vm = context.read<KunjunganViewModel>();
    setState(() => _sedangBatal = true);
    final bool ok = await vm.batal(widget.id);
    if (!mounted) {
      return;
    }
    setState(() => _sedangBatal = false);

    if (ok) {
      Notifier.sukses(context, 'Kunjungan ${d.namaPasien} dibatalkan.');
      await _muat(diam: true); // status & alur langsung diperbarui
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Kunjungan gagal dibatalkan.');
    }
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    Widget isi;

    switch (_fase) {
      case _Fase.memuat:
        isi = const _SkeletonDetail();
        break;
      case _Fase.gagal:
        isi = _KeadaanGagal(
          pesan: _pesanMuat ?? 'Data kunjungan belum dapat dimuat.',
          tidakDitemukan: _tidakDitemukan,
          saatCobaLagi: _muat,
          saatKembali: () => context.go(AppRoutes.stafKunjungan),
        );
        break;
      case _Fase.siap:
        isi = _bangunDetail(context);
        break;
    }

    return RefreshIndicator(
      onRefresh: () => _muat(diam: _data != null),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(data: _data, saatKembali: _kembali),
              const SizedBox(height: AppSpacing.s6),
              isi,
            ],
          ),
        ),
      ),
    );
  }

  Widget _bangunDetail(BuildContext context) {
    final vm = context.watch<KunjunganViewModel>();
    final _DataKunjungan d = _data!;

    final Map<String, String> namaLayanan = {
      for (final x in vm.daftarLayanan) x.id.toString(): x.namaLayanan,
    };
    final List<_DataLayanan> layanan = [
      for (final l in vm.daftarLayananKunjungan)
        _DataLayanan.dari(l, nama: namaLayanan[l.layananId.toString()]),
    ];
    double total = 0;
    for (final l in layanan) {
      total += l.harga;
    }

    _DataKehamilan? kehamilan;
    if (d.kehamilanId != null) {
      for (final k in vm.daftarKehamilan) {
        if (k.id.toString() == d.kehamilanId) {
          kehamilan = _DataKehamilan.dari(k);
          break;
        }
      }
    }

    final Widget kpi = _BarisKpi(
      noAntrian: d.noAntrian,
      jamDipanggil: _formatJam(d.waktuDipanggil),
      jumlahLayanan: _layananMemuat || _layananGagal ? '-' : '${layanan.length}',
      totalTagihan: _layananMemuat || _layananGagal ? '-' : _rupiah(total),
    );

    final Widget aksi = _KartuAksi(
      data: d,
      sedangBatal: _sedangBatal,
      saatUbah: _ubah,
      saatKelolaLayanan: _kelolaLayanan,
      saatLihatTagihan: _lihatTagihan,
      saatLihatPasien: _lihatPasien,
      saatBatalkan: _batalkan,
    );

    final Widget informasi = _KartuInformasi(data: d);

    final Widget kartuLayanan = _KartuLayanan(
      memuat: _layananMemuat,
      gagal: _layananGagal,
      daftar: layanan,
      total: total,
      bisaKelola: d.bisaKelolaLayanan,
      saatCobaLagi: _muatUlangLayanan,
      saatKelola: _kelolaLayanan,
      saatTambah: _tambahLayanan,
    );

    final Widget alur = _KartuAlur(data: d);

    final Widget kartuPasien = _KartuPasien(
      nama: d.namaPasien,
      pasien: _pasien,
      memuat: _pasienMemuat,
      saatCobaLagi: _muatUlangPasien,
      saatLihat: _lihatPasien,
    );

    final Widget kartuKehamilan = _KartuKehamilan(
      terkait: d.kehamilanId != null,
      memuat: _kehamilanMemuat,
      kehamilan: kehamilan,
      saatLihat: d.kehamilanId == null
          ? null
          : () => _lihatKehamilan(d.kehamilanId!),
    );

    const SizedBox jarak = SizedBox(height: AppSpacing.s4);

    // ---- Desktop: 2 kolom (isi utama kiri, samping kanan)
    if (context.isDesktop) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          kpi,
          const SizedBox(height: AppSpacing.s6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [informasi, jarak, kartuLayanan, jarak, kartuKehamilan],
                ),
              ),
              const SizedBox(width: AppSpacing.s6),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [aksi, jarak, alur, jarak, kartuPasien],
                ),
              ),
            ],
          ),
        ],
      );
    }

    // ---- Mobile / tablet: 1 kolom, aksi dekat atas
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        kpi,
        const SizedBox(height: AppSpacing.s4),
        aksi,
        jarak,
        informasi,
        jarak,
        kartuLayanan,
        jarak,
        alur,
        jarak,
        kartuPasien,
        jarak,
        kartuKehamilan,
      ],
    );
  }
}

// =============================================================================
// HEADER
// =============================================================================

class _Header extends StatelessWidget {
  final _DataKunjungan? data;
  final VoidCallback saatKembali;

  const _Header({required this.data, required this.saatKembali});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final _DataKunjungan? d = data;

    final Widget judul = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Detail Kunjungan', style: tema.textTheme.headlineMedium),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          d == null
              ? 'Memuat data kunjungan...'
              : 'Antrian No. ${d.noAntrian} • ${d.namaPasien}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        IconButton(
          tooltip: 'Kembali',
          onPressed: saatKembali,
          icon: const Icon(Icons.arrow_back),
        ),
        const SizedBox(width: AppSpacing.s2),
        Expanded(child: judul),
        if (d != null) ...[
          const SizedBox(width: AppSpacing.s3),
          _LencanaStatus(status: d.status),
        ],
      ],
    );
  }
}

class _LencanaStatus extends StatelessWidget {
  final String status;
  const _LencanaStatus({required this.status});

  @override
  Widget build(BuildContext context) {
    final _InfoStatus info = _infoStatus(status);

    return Semantics(
      label: 'Status ${info.label}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s2 + 2,
          vertical: AppSpacing.s1,
        ),
        decoration: BoxDecoration(
          color: info.latar,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(info.ikon, size: 14, color: info.teks),
            const SizedBox(width: AppSpacing.s1),
            Text(
              info.label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: info.teks,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// KARTU RINGKASAN (KPI): ikon di kiri, warna pastel
// =============================================================================

class _DataKpi {
  final String label;
  final String nilai;
  final IconData ikon;
  final Color latar;
  final Color warna;
  const _DataKpi({
    required this.label,
    required this.nilai,
    required this.ikon,
    required this.latar,
    required this.warna,
  });
}

class _BarisKpi extends StatelessWidget {
  final int noAntrian;
  final String jamDipanggil;
  final String jumlahLayanan;
  final String totalTagihan;

  const _BarisKpi({
    required this.noAntrian,
    required this.jamDipanggil,
    required this.jumlahLayanan,
    required this.totalTagihan,
  });

  @override
  Widget build(BuildContext context) {
    final List<_DataKpi> kartu = [
      _DataKpi(
        label: 'No. Antrian',
        nilai: '$noAntrian',
        ikon: Icons.format_list_numbered,
        latar: const Color(0xFFE0F2FE), // sky-100
        warna: const Color(0xFF0284C7), // sky-600
      ),
      _DataKpi(
        label: 'Jumlah Layanan',
        nilai: jumlahLayanan,
        ikon: Icons.playlist_add_check_outlined,
        latar: const Color(0xFFD1FAE5), // emerald-100
        warna: const Color(0xFF059669), // emerald-600
      ),
      _DataKpi(
        label: 'Dipanggil Pukul',
        nilai: jamDipanggil,
        ikon: Icons.campaign_outlined,
        latar: const Color(0xFFFEF3C7), // amber-100
        warna: const Color(0xFFD97706), // amber-600
      ),
      _DataKpi(
        label: 'Total Tagihan',
        nilai: totalTagihan,
        ikon: Icons.request_quote_outlined,
        latar: AppColors.pink[100]!,
        warna: AppColors.pink[600]!,
      ),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        final int kolom = c.maxWidth >= 900 ? 4 : (c.maxWidth >= 480 ? 2 : 1);
        const double jarak = AppSpacing.s4;
        final double lebar = (c.maxWidth - jarak * (kolom - 1)) / kolom;

        return Wrap(
          spacing: jarak,
          runSpacing: jarak,
          children: [
            for (final k in kartu) SizedBox(width: lebar, child: _KartuKpi(data: k)),
          ],
        );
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

    return Semantics(
      label: '${data.label}: ${data.nilai}',
      excludeSemantics: true,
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
                color: data.latar,
                borderRadius: AppRadius.lgAll,
              ),
              child: Icon(data.ikon, color: data.warna),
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
// KARTU PEMBUNGKUS (dipakai semua seksi)
// =============================================================================

class _Kartu extends StatelessWidget {
  final String judul;
  final IconData ikon;
  final Widget? aksi; // di kanan judul (opsional)
  final Widget child;

  const _Kartu({
    required this.judul,
    required this.ikon,
    required this.child,
    this.aksi,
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
              Icon(ikon, size: 20, color: tema.colorScheme.primary),
              const SizedBox(width: AppSpacing.s2),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(judul, style: tema.textTheme.titleMedium),
                ),
              ),
              if (aksi != null) aksi!,
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.s3),
            child: Divider(),
          ),
          child,
        ],
      ),
    );
  }
}

/// Satu pasang label + nilai.
class _Info {
  final String label;
  final String? nilai;
  final Widget? widget; // dipakai bila nilai berupa lencana, dll.
  const _Info(this.label, {this.nilai, this.widget});
}

/// Grid label-nilai: 2 kolom bila lebar cukup, 1 kolom bila sempit.
class _GridInfo extends StatelessWidget {
  final List<_Info> item;
  const _GridInfo({required this.item});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return LayoutBuilder(
      builder: (context, c) {
        final int kolom = c.maxWidth >= 420 ? 2 : 1;
        const double jarak = AppSpacing.s4;
        final double lebar = (c.maxWidth - jarak * (kolom - 1)) / kolom;

        return Wrap(
          spacing: jarak,
          runSpacing: jarak,
          children: [
            for (final i in item)
              SizedBox(
                width: lebar,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(i.label, style: tema.textTheme.bodySmall),
                    const SizedBox(height: AppSpacing.s1),
                    i.widget ??
                        Text(
                          i.nilai ?? '-',
                          style: tema.textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

// =============================================================================
// KARTU AKSI
// =============================================================================

class _KartuAksi extends StatelessWidget {
  final _DataKunjungan data;
  final bool sedangBatal;
  final VoidCallback saatUbah;
  final VoidCallback saatKelolaLayanan;
  final VoidCallback saatLihatTagihan;
  final VoidCallback saatLihatPasien;
  final VoidCallback saatBatalkan;

  const _KartuAksi({
    required this.data,
    required this.sedangBatal,
    required this.saatUbah,
    required this.saatKelolaLayanan,
    required this.saatLihatTagihan,
    required this.saatLihatPasien,
    required this.saatBatalkan,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final String namaStatus = _infoStatus(data.status).label.toLowerCase();
    const Size ukuran = Size(0, 48); // target sentuh >= 48 dp

    final List<Widget> tombol = [
      FilledButton.icon(
        onPressed: data.bisaUbah ? saatUbah : null,
        style: FilledButton.styleFrom(minimumSize: ukuran),
        icon: const Icon(Icons.edit_outlined, size: 18),
        label: const Text('Ubah Kunjungan'),
      ),
      if (data.bisaKelolaLayanan)
        OutlinedButton.icon(
          onPressed: saatKelolaLayanan,
          style: OutlinedButton.styleFrom(minimumSize: ukuran),
          icon: const Icon(Icons.playlist_add_check_outlined, size: 18),
          label: const Text('Kelola Layanan'),
        ),
      if (data.bisaLihatTagihan)
        OutlinedButton.icon(
          onPressed: saatLihatTagihan,
          style: OutlinedButton.styleFrom(minimumSize: ukuran),
          icon: const Icon(Icons.request_quote_outlined, size: 18),
          label: const Text('Lihat Tagihan'),
        ),
      OutlinedButton.icon(
        onPressed: saatLihatPasien,
        style: OutlinedButton.styleFrom(minimumSize: ukuran),
        icon: const Icon(Icons.person_outline, size: 18),
        label: const Text('Data Pasien'),
      ),
      if (data.bisaBatal)
        OutlinedButton.icon(
          onPressed: sedangBatal ? null : saatBatalkan,
          style: OutlinedButton.styleFrom(
            minimumSize: ukuran,
            foregroundColor: AppColors.danger,
            side: const BorderSide(color: AppColors.danger),
          ),
          icon: sedangBatal
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.block, size: 18),
          label: Text(sedangBatal ? 'Membatalkan...' : 'Batalkan Kunjungan'),
        ),
    ];

    return _Kartu(
      judul: 'Aksi',
      ikon: Icons.bolt_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int i = 0; i < tombol.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.s2),
            tombol[i],
          ],
          // Alasan tombol terkunci: pengguna tidak perlu menebak.
          if (!data.bisaUbah) ...[
            const SizedBox(height: AppSpacing.s3),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline,
                    size: 16, color: tema.colorScheme.onSurfaceVariant),
                const SizedBox(width: AppSpacing.s2),
                Expanded(
                  child: Text(
                    data.status == 'batal'
                        ? 'Kunjungan ini sudah dibatalkan, jadi tidak dapat diubah.'
                        : 'Kunjungan yang berstatus $namaStatus tidak dapat '
                            'diubah atau dibatalkan.',
                    style: tema.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// =============================================================================
// KARTU INFORMASI KUNJUNGAN
// =============================================================================

class _KartuInformasi extends StatelessWidget {
  final _DataKunjungan data;
  const _KartuInformasi({required this.data});

  @override
  Widget build(BuildContext context) {
    return _Kartu(
      judul: 'Informasi Kunjungan',
      ikon: Icons.event_note_outlined,
      child: _GridInfo(
        item: [
          _Info('Tanggal kunjungan', nilai: _formatTanggalPanjang(data.tanggal)),
          _Info('Nomor antrian', nilai: 'No. ${data.noAntrian}'),
          _Info('Status', widget: _LencanaStatus(status: data.status)),
          _Info('Didaftarkan oleh', nilai: data.didaftarkanOleh),
          _Info('Waktu dipanggil', nilai: _formatWaktu(data.waktuDipanggil)),
          _Info('Waktu selesai', nilai: _formatWaktu(data.waktuSelesai)),
        ],
      ),
    );
  }
}

// =============================================================================
// KARTU LAYANAN
// =============================================================================

class _KartuLayanan extends StatelessWidget {
  final bool memuat;
  final bool gagal;
  final List<_DataLayanan> daftar;
  final double total;
  final bool bisaKelola;
  final VoidCallback saatCobaLagi;
  final VoidCallback saatKelola;
  final VoidCallback saatTambah;

  const _KartuLayanan({
    required this.memuat,
    required this.gagal,
    required this.daftar,
    required this.total,
    required this.bisaKelola,
    required this.saatCobaLagi,
    required this.saatKelola,
    required this.saatTambah,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    Widget isi;
    if (memuat) {
      isi = const _BarisMemuat(jumlah: 3, label: 'Memuat layanan kunjungan');
    } else if (gagal) {
      isi = _PesanKartu(
        ikon: Icons.cloud_off_outlined,
        pesan: 'Daftar layanan belum dapat dimuat.',
        teksTombol: 'Coba lagi',
        ikonTombol: Icons.refresh,
        saatTombol: saatCobaLagi,
      );
    } else if (daftar.isEmpty) {
      isi = _PesanKartu(
        ikon: Icons.playlist_add_outlined,
        pesan: bisaKelola
            ? 'Belum ada layanan pada kunjungan ini.'
            : 'Tidak ada layanan pada kunjungan ini.',
        teksTombol: bisaKelola ? 'Tambah layanan' : null,
        ikonTombol: Icons.add,
        saatTombol: saatTambah,
      );
    } else {
      isi = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Kepala kolom
          Row(
            children: [
              Expanded(child: Text('LAYANAN', style: tema.textTheme.labelMedium)),
              Text('HARGA', style: tema.textTheme.labelMedium),
            ],
          ),
          const SizedBox(height: AppSpacing.s2),
          for (final l in daftar) ...[
            const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.s3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(l.nama, style: tema.textTheme.bodyMedium),
                  ),
                  const SizedBox(width: AppSpacing.s3),
                  Text(_rupiah(l.harga), style: tema.textTheme.bodyMedium),
                ],
              ),
            ),
          ],
          const Divider(),
          Container(
            margin: const EdgeInsets.only(top: AppSpacing.s2),
            padding: const EdgeInsets.all(AppSpacing.s3),
            decoration: BoxDecoration(
              color: tema.colorScheme.surfaceContainerLow,
              borderRadius: AppRadius.lgAll,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Total (${daftar.length} layanan)',
                    style: tema.textTheme.titleSmall,
                  ),
                ),
                Text(
                  _rupiah(total),
                  style: tema.textTheme.titleMedium
                      ?.copyWith(color: tema.colorScheme.primary),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return _Kartu(
      judul: 'Layanan Kunjungan',
      ikon: Icons.medical_services_outlined,
      aksi: bisaKelola && !memuat && !gagal && daftar.isNotEmpty
          ? TextButton(onPressed: saatKelola, child: const Text('Kelola'))
          : null,
      child: isi,
    );
  }
}

// =============================================================================
// KARTU ALUR STATUS
// =============================================================================

enum _Keadaan { selesai, sekarang, menunggu, batal }

class _Langkah {
  final String label;
  final IconData ikon;
  final String keterangan;
  final _Keadaan keadaan;

  const _Langkah({
    required this.label,
    required this.ikon,
    required this.keterangan,
    required this.keadaan,
  });
}

List<_Langkah> _susunLangkah(_DataKunjungan d) {
  // Kunjungan batal: alur berhenti di "Dibatalkan".
  if (d.status == 'batal') {
    return [
      _Langkah(
        label: 'Terdaftar',
        ikon: Icons.how_to_reg_outlined,
        keterangan: _formatTanggal(d.tanggal),
        keadaan: _Keadaan.selesai,
      ),
      const _Langkah(
        label: 'Dibatalkan',
        ikon: Icons.cancel_outlined,
        keterangan: 'Kunjungan dibatalkan',
        keadaan: _Keadaan.batal,
      ),
    ];
  }

  const List<String> urutan = ['menunggu', 'dipanggil', 'diperiksa', 'selesai'];
  final int posisi = urutan.indexOf(d.status);
  final bool tuntas = d.status == 'selesai';

  _Keadaan keadaan(int i) {
    if (tuntas || i < posisi) {
      return _Keadaan.selesai;
    }
    if (i == posisi) {
      return _Keadaan.sekarang;
    }
    return _Keadaan.menunggu;
  }

  String ket(int i, String waktu) {
    switch (keadaan(i)) {
      case _Keadaan.selesai:
        return waktu;
      case _Keadaan.sekarang:
        return 'Tahap saat ini';
      case _Keadaan.menunggu:
      case _Keadaan.batal:
        return 'Belum';
    }
  }

  return [
    _Langkah(
      label: 'Terdaftar',
      ikon: Icons.how_to_reg_outlined,
      keterangan: ket(0, _formatTanggal(d.tanggal)),
      keadaan: keadaan(0),
    ),
    _Langkah(
      label: 'Dipanggil',
      ikon: Icons.campaign_outlined,
      keterangan: ket(1, _formatWaktu(d.waktuDipanggil)),
      keadaan: keadaan(1),
    ),
    _Langkah(
      label: 'Diperiksa',
      ikon: Icons.medical_services_outlined,
      keterangan: ket(2, 'Sudah diperiksa'),
      keadaan: keadaan(2),
    ),
    _Langkah(
      label: 'Selesai',
      ikon: Icons.check_circle_outline,
      keterangan: ket(3, _formatWaktu(d.waktuSelesai)),
      keadaan: keadaan(3),
    ),
  ];
}

class _KartuAlur extends StatelessWidget {
  final _DataKunjungan data;
  const _KartuAlur({required this.data});

  @override
  Widget build(BuildContext context) {
    final List<_Langkah> langkah = _susunLangkah(data);

    return _Kartu(
      judul: 'Alur Status',
      ikon: Icons.timeline_outlined,
      child: Semantics(
        container: true,
        label: 'Alur status kunjungan, saat ini ${_infoStatus(data.status).label}',
        child: Column(
          children: [
            for (int i = 0; i < langkah.length; i++)
              _BarisLangkah(
                langkah: langkah[i],
                terakhir: i == langkah.length - 1,
                // Garis penghubung "terisi" bila tahap berikutnya sudah dicapai.
                garisTerisi: i + 1 < langkah.length &&
                    langkah[i + 1].keadaan != _Keadaan.menunggu &&
                    langkah[i + 1].keadaan != _Keadaan.sekarang,
              ),
          ],
        ),
      ),
    );
  }
}

class _BarisLangkah extends StatelessWidget {
  final _Langkah langkah;
  final bool terakhir;
  final bool garisTerisi;

  const _BarisLangkah({
    required this.langkah,
    required this.terakhir,
    required this.garisTerisi,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final skema = tema.colorScheme;

    Color latar;
    Color isiIkon;
    Color tepi;
    IconData ikon = langkah.ikon;
    String penanda;

    switch (langkah.keadaan) {
      case _Keadaan.selesai:
        latar = AppColors.success;
        isiIkon = Colors.white;
        tepi = AppColors.success;
        ikon = Icons.check;
        penanda = 'Selesai';
        break;
      case _Keadaan.sekarang:
        latar = skema.primary;
        isiIkon = skema.onPrimary;
        tepi = skema.primary;
        penanda = 'Saat ini';
        break;
      case _Keadaan.batal:
        latar = AppColors.danger;
        isiIkon = Colors.white;
        tepi = AppColors.danger;
        penanda = 'Dibatalkan';
        break;
      case _Keadaan.menunggu:
        latar = skema.surface;
        isiIkon = skema.onSurfaceVariant;
        tepi = skema.outline;
        penanda = 'Belum';
        break;
    }

    final bool aktif = langkah.keadaan == _Keadaan.sekarang;

    return Semantics(
      label: '${langkah.label}: $penanda. ${langkah.keterangan}',
      excludeSemantics: true,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 32,
              child: Column(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: latar,
                      shape: BoxShape.circle,
                      border: Border.all(color: tepi, width: 2),
                    ),
                    child: Icon(ikon, size: 16, color: isiIkon),
                  ),
                  if (!terakhir)
                    Expanded(
                      child: Container(
                        width: 2,
                        color: garisTerisi ? AppColors.success : skema.outlineVariant,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: terakhir ? 0 : AppSpacing.s4,
                  top: AppSpacing.s1,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      langkah.label,
                      style: tema.textTheme.titleSmall?.copyWith(
                        fontWeight: aktif ? FontWeight.w700 : FontWeight.w600,
                      ),
                    ),
                    Text(langkah.keterangan, style: tema.textTheme.bodySmall),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// KARTU PASIEN & KEHAMILAN
// =============================================================================

class _KartuPasien extends StatelessWidget {
  final String nama;
  final _DataPasien? pasien;
  final bool memuat;
  final VoidCallback saatCobaLagi;
  final VoidCallback saatLihat;

  const _KartuPasien({
    required this.nama,
    required this.pasien,
    required this.memuat,
    required this.saatCobaLagi,
    required this.saatLihat,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    Widget isi;
    if (memuat) {
      isi = const _BarisMemuat(jumlah: 2, label: 'Memuat data pasien');
    } else if (pasien == null) {
      // Nama tetap tampil dari data kunjungan; detail lain bisa dicoba lagi.
      isi = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(nama,
              style: tema.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: AppSpacing.s3),
          _PesanKartu(
            ikon: Icons.cloud_off_outlined,
            pesan: 'Umur dan no. HP belum dapat dimuat.',
            teksTombol: 'Coba lagi',
            ikonTombol: Icons.refresh,
            saatTombol: saatCobaLagi,
          ),
        ],
      );
    } else {
      isi = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: tema.colorScheme.primaryContainer,
                foregroundColor: tema.colorScheme.onPrimaryContainer,
                child: const Icon(Icons.person_outline),
              ),
              const SizedBox(width: AppSpacing.s3),
              Expanded(
                child: Text(
                  pasien!.nama,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: tema.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s4),
          _GridInfo(
            item: [
              _Info('Umur', nilai: pasien!.umur),
              _Info('Tanggal lahir', nilai: _formatTanggal(pasien!.tanggalLahir)),
              _Info('No. HP', nilai: pasien!.noHp.isEmpty ? '-' : pasien!.noHp),
            ],
          ),
        ],
      );
    }

    return _Kartu(
      judul: 'Pasien',
      ikon: Icons.person_outline,
      aksi: TextButton(onPressed: saatLihat, child: const Text('Lihat')),
      child: isi,
    );
  }
}

class _KartuKehamilan extends StatelessWidget {
  final bool terkait;
  final bool memuat;
  final _DataKehamilan? kehamilan;
  final VoidCallback? saatLihat;

  const _KartuKehamilan({
    required this.terkait,
    required this.memuat,
    required this.kehamilan,
    required this.saatLihat,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    Widget isi;
    if (!terkait) {
      isi = Text(
        'Kunjungan ini tidak terkait dengan kehamilan.',
        style: tema.textTheme.bodyMedium
            ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
      );
    } else if (memuat) {
      isi = const _BarisMemuat(jumlah: 2, label: 'Memuat data kehamilan');
    } else if (kehamilan == null) {
      isi = Text(
        'Data kehamilan yang terkait belum dapat ditampilkan. '
        'Tarik layar ke bawah untuk memuat ulang.',
        style: tema.textTheme.bodyMedium
            ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
      );
    } else {
      final _DataKehamilan k = kehamilan!;
      isi = _GridInfo(
        item: [
          _Info('Kehamilan ke', nilai: '${k.kehamilanKe}'),
          _Info('HPHT', nilai: _formatTanggal(k.hpht)),
          _Info(
            'Status kehamilan',
            nilai: k.aktif ? 'Sedang berjalan' : 'Sudah berakhir',
          ),
          _Info(
            k.aktif ? 'Perkiraan usia' : 'Tanggal berakhir',
            nilai: k.aktif ? (k.usia ?? '-') : _formatTanggal(k.tanggalBerakhir),
          ),
        ],
      );
    }

    return _Kartu(
      judul: 'Kehamilan Terkait',
      ikon: Icons.pregnant_woman_outlined,
      aksi: saatLihat == null
          ? null
          : TextButton(onPressed: saatLihat, child: const Text('Lihat')),
      child: isi,
    );
  }
}

// =============================================================================
// KOMPONEN KECIL: pesan dalam kartu & baris memuat
// =============================================================================

class _PesanKartu extends StatelessWidget {
  final IconData ikon;
  final String pesan;
  final String? teksTombol;
  final IconData ikonTombol;
  final VoidCallback saatTombol;

  const _PesanKartu({
    required this.ikon,
    required this.pesan,
    required this.saatTombol,
    this.teksTombol,
    this.ikonTombol = Icons.refresh,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.s4),
        child: Column(
          children: [
            Icon(ikon, size: 32, color: tema.colorScheme.onSurfaceVariant),
            const SizedBox(height: AppSpacing.s2),
            Text(pesan,
                textAlign: TextAlign.center, style: tema.textTheme.bodyMedium),
            if (teksTombol != null) ...[
              const SizedBox(height: AppSpacing.s3),
              OutlinedButton.icon(
                onPressed: saatTombol,
                icon: Icon(ikonTombol, size: 18),
                label: Text(teksTombol!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Kerangka loading kecil untuk dalam kartu.
class _BarisMemuat extends StatefulWidget {
  final int jumlah;
  final String label;
  const _BarisMemuat({required this.jumlah, required this.label});

  @override
  State<_BarisMemuat> createState() => _BarisMemuatState();
}

class _BarisMemuatState extends State<_BarisMemuat>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color warna = Theme.of(context).colorScheme.surfaceContainerHighest;
    final bool diam = MediaQuery.disableAnimationsOf(context);

    final Widget isi = Column(
      children: [
        for (int i = 0; i < widget.jumlah; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.s2),
            child: Container(
              height: 16,
              decoration: BoxDecoration(color: warna, borderRadius: AppRadius.smAll),
            ),
          ),
      ],
    );

    return Semantics(
      label: widget.label,
      liveRegion: true,
      child: ExcludeSemantics(
        child: diam
            ? isi
            : FadeTransition(
                opacity: Tween<double>(begin: 0.4, end: 1).animate(_anim),
                child: isi,
              ),
      ),
    );
  }
}

// =============================================================================
// KEADAAN: GAGAL MEMUAT
// =============================================================================

class _KeadaanGagal extends StatelessWidget {
  final String pesan;
  final bool tidakDitemukan;
  final VoidCallback saatCobaLagi;
  final VoidCallback saatKembali;

  const _KeadaanGagal({
    required this.pesan,
    required this.tidakDitemukan,
    required this.saatCobaLagi,
    required this.saatKembali,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.s8),
        decoration: BoxDecoration(
          color: tema.colorScheme.surface,
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: tema.colorScheme.outlineVariant),
          boxShadow: AppShadows.sm,
        ),
        child: Column(
          children: [
            Icon(
              tidakDitemukan ? Icons.search_off_outlined : Icons.cloud_off_outlined,
              size: 48,
              color: tema.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: AppSpacing.s3),
            Text(
              tidakDitemukan
                  ? 'Kunjungan tidak ditemukan'
                  : 'Data belum dapat dimuat',
              style: tema.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: AppSpacing.s1),
            Text(pesan,
                textAlign: TextAlign.center, style: tema.textTheme.bodyMedium),
            const SizedBox(height: AppSpacing.s4),
            Wrap(
              spacing: AppSpacing.s3,
              runSpacing: AppSpacing.s2,
              alignment: WrapAlignment.center,
              children: [
                OutlinedButton(
                  onPressed: saatKembali,
                  child: const Text('Ke daftar kunjungan'),
                ),
                if (!tidakDitemukan)
                  FilledButton.icon(
                    onPressed: saatCobaLagi,
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('Coba lagi'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// SKELETON (bentuk sama dengan halaman, lebar penuh)
// =============================================================================

class _SkeletonDetail extends StatefulWidget {
  const _SkeletonDetail();

  @override
  State<_SkeletonDetail> createState() => _SkeletonDetailState();
}

class _SkeletonDetailState extends State<_SkeletonDetail>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Widget _blok(Color warna, double tinggi) {
    return Container(
      height: tinggi,
      decoration: BoxDecoration(color: warna, borderRadius: AppRadius.lgAll),
    );
  }

  Widget _kartu(BuildContext context, Color warna, double tinggiIsi) {
    final tema = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s4),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 160, child: _blok(warna, 18)),
          const SizedBox(height: AppSpacing.s4),
          _blok(warna, tinggiIsi),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Color warna = Theme.of(context).colorScheme.surfaceContainerHighest;
    final bool diam = MediaQuery.disableAnimationsOf(context);

    const SizedBox jarak = SizedBox(height: AppSpacing.s4);

    final Widget isi = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _blok(warna, 80), // baris kartu ringkasan
        jarak,
        _kartu(context, warna, 72),
        jarak,
        _kartu(context, warna, 96),
        jarak,
        _kartu(context, warna, 72),
      ],
    );

    return Semantics(
      label: 'Memuat data kunjungan',
      liveRegion: true,
      child: ExcludeSemantics(
        child: diam
            ? isi
            : FadeTransition(
                opacity: Tween<double>(begin: 0.4, end: 1).animate(_anim),
                child: isi,
              ),
      ),
    );
  }
}