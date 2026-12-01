import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/kehamilan_model.dart';
import '../../../models/kunjungan_model.dart';
import '../../../models/pasien_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/staf/kunjungan_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman Ubah Kunjungan (peran Staf).
///
/// Dipakai router:
///   StafKunjunganEdit(id: state.pathParameters['id']!)
///
/// Mengikuti CRUD_DESIGN.md: kartu form FULL-WIDTH, grid multi-kolom,
/// tombol Simpan/Batal di kanan bawah. Pola halaman sama dengan create.dart
/// supaya pengguna tidak perlu belajar ulang.
///
/// APA YANG BOLEH DIUBAH (sesuai PUT /staf/kunjungan/{id}):
///  - Tanggal kunjungan
///  - Kehamilan terkait
/// Tidak bisa diubah di sini:
///  - Pasien           -> salah pasien = batalkan lalu daftarkan ulang.
///  - No. antrian      -> dibuat server.
///  - Status           -> lewat alur antrian / tombol batal di daftar.
///  - Layanan          -> dikelola di halaman "Layanan Kunjungan" (tarif disalin
///                        ke kunjungan_layanan.harga saat ditambahkan).
/// Kunjungan hanya boleh diubah saat status 'menunggu' atau 'dipanggil'.
/// Di luar itu halaman tampil MODE BACA SAJA dengan penjelasan.
///
/// Prinsip UI/UX yang diterapkan:
///  - Visibility of system status : skeleton saat memuat, spinner di tombol,
///                                  penanda "Diubah" + ringkasan sebelum/sesudah.
///  - Match real world            : bahasa sehari-hari, "Selasa, 1 Des 2026".
///  - User control & freedom      : Batal, konfirmasi bila ada perubahan belum
///                                  disimpan, pasien/layanan punya jalur sendiri.
///  - Consistency & standards     : struktur, warna, komponen sama dengan create.
///  - Error prevention            : field terkunci bila tidak boleh diubah, tombol
///                                  tidak bisa ditekan dua kali, tanggal dibatasi.
///  - Recognition > recall        : nilai lama selalu terlihat ("Semula: ...").
///  - Help users recover          : gagal muat -> tombol "Coba lagi"; pesan error
///                                  jelas, kesalahan kolom tampil di bawah kolom.
///  - Accessibility               : target sentuh >= 48 dp, Semantics, status tidak
///                                  hanya dengan warna, hormati "kurangi animasi".
///  - Responsif                   : desktop = form + ringkasan, mobile = 1 kolom.
///
/// KONTRAK DATA dari KunjunganViewModel (staf) — sesuaikan view model Anda:
///
///   // --- Detail (GET /staf/kunjungan/{id}) ---
///   // Mengembalikan null bila gagal (isi error di BaseViewModel).
///   Future<KunjunganModel?> ambilDetail(String id);
///
///   // --- Pasien (GET /staf/pasien/{id}) — hanya untuk umur & no. HP ---
///   Future<PasienModel?> ambilPasien(String id);
///
///   // --- Kehamilan pasien (GET /staf/kehamilan?pasien_id=) ---
///   List<KehamilanModel> daftarKehamilan;
///   bool sedangMemuatKehamilan;
///   Future<void> muatKehamilan(String pasienId);
///
///   // --- Ubah (PUT /staf/kunjungan/{id}) ---
///   // body: { tanggal 'yyyy-MM-dd', kehamilan_id: <id> atau null }
///   Future<bool> ubah(String id, Map<String, dynamic> data);
///
///   // + dari BaseViewModel: error, pesanError, kesalahanUntuk('kolom')
///
/// Properti model hanya dibaca di adapter (_DataKunjungan, _OpsiPasien,
/// _OpsiKehamilan). Jika nama properti model berbeda, ubah di sana saja.
class StafKunjunganEdit extends StatelessWidget {
  final String id;

  const StafKunjunganEdit({super.key, required this.id});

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

  const _DataKunjungan({
    required this.id,
    required this.pasienId,
    required this.namaPasien,
    required this.kehamilanId,
    required this.tanggal,
    required this.noAntrian,
    required this.status,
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
      );

  /// Kunjungan hanya boleh diubah sebelum pemeriksaan dimulai.
  bool get bisaUbah => status == 'menunggu' || status == 'dipanggil';
}

class _OpsiPasien {
  final String nama;
  final dynamic tanggalLahir;
  final String noHp;

  const _OpsiPasien({
    required this.nama,
    required this.tanggalLahir,
    required this.noHp,
  });

  factory _OpsiPasien.dari(PasienModel p) {
    return _OpsiPasien(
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
    return '$tahun th';
  }
}

class _OpsiKehamilan {
  final String id;
  final int kehamilanKe;
  final dynamic hpht;
  final dynamic tanggalBerakhir;

  const _OpsiKehamilan({
    required this.id,
    required this.kehamilanKe,
    required this.hpht,
    required this.tanggalBerakhir,
  });

  factory _OpsiKehamilan.dari(KehamilanModel k) {
    return _OpsiKehamilan(
      id: k.id.toString(),
      kehamilanKe: k.kehamilanKe,
      hpht: k.hpht,
      tanggalBerakhir: k.tanggalBerakhir,
    );
  }

  /// Kehamilan masih berjalan bila belum ada tanggal berakhir.
  bool get aktif => _keTanggal(tanggalBerakhir) == null;

  String get label =>
      'Kehamilan ke-$kehamilanKe  •  HPHT ${_formatTanggal(hpht)}';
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

/// Membuang jam/menit supaya perbandingan tanggal akurat.
DateTime _hanyaTanggal(DateTime t) => DateTime(t.year, t.month, t.day);

bool _samaHari(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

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
String _formatTanggalPanjang(DateTime t) {
  return '${_hari[t.weekday - 1]}, ${_formatTanggal(t)}';
}

String _tanggalApi(DateTime t) => '${t.year}-${_dua(t.month)}-${_dua(t.day)}';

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
  // ---- Data dari server
  _Fase _fase = _Fase.memuat;
  String? _pesanMuat;
  bool _tidakDitemukan = false;
  _DataKunjungan? _data;
  _OpsiPasien? _pasien;

  // ---- Nilai awal (untuk mendeteksi perubahan)
  DateTime _tanggalAwal = _hanyaTanggal(DateTime.now());
  String? _kehamilanAwal;

  // ---- Isian form
  DateTime _tanggal = _hanyaTanggal(DateTime.now());
  String? _kehamilanId;

  // ---- Status tampilan
  bool _sedangSimpan = false; // pengaman klik ganda
  String? _pesanSimpan;

  bool get _bisaUbah => _data?.bisaUbah ?? false;

  bool get _tanggalBerubah => !_samaHari(_tanggal, _tanggalAwal);
  bool get _kehamilanBerubah => _kehamilanId != _kehamilanAwal;

  int get _jumlahPerubahan =>
      (_tanggalBerubah ? 1 : 0) + (_kehamilanBerubah ? 1 : 0);

  /// true bila ada perubahan yang belum disimpan.
  bool get _kotor => _fase == _Fase.siap && _bisaUbah && _jumlahPerubahan > 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _muat());
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _muat() async {
    setState(() {
      _fase = _Fase.memuat;
      _pesanMuat = null;
      _tidakDitemukan = false;
    });

    final vm = context.read<KunjunganViewModel>();
    final KunjunganModel? model = await vm.ambilDetail(widget.id);
    if (!mounted) {
      return;
    }

    if (model == null) {
      setState(() {
        _fase = _Fase.gagal;
        _tidakDitemukan = vm.error?.tidakDitemukan ?? false;
        _pesanMuat = vm.pesanError ?? 'Data kunjungan belum dapat dimuat.';
      });
      return;
    }

    final _DataKunjungan d = _DataKunjungan.dari(model);
    final DateTime tgl = _hanyaTanggal(_keTanggal(d.tanggal) ?? DateTime.now());

    setState(() {
      _data = d;
      _tanggalAwal = tgl;
      _tanggal = tgl;
      _kehamilanAwal = d.kehamilanId;
      _kehamilanId = d.kehamilanId;
      _fase = _Fase.siap;
    });

    // Data pendukung dimuat di belakang layar: formulir sudah bisa dipakai.
    unawaited(_muatPendukung(d));
  }

  Future<void> _muatPendukung(_DataKunjungan d) async {
    final vm = context.read<KunjunganViewModel>();
    final Future<PasienModel?> pasien = vm.ambilPasien(d.pasienId);
    final Future<void> kehamilan = vm.muatKehamilan(d.pasienId);

    final PasienModel? p = await pasien;
    await kehamilan;
    if (!mounted) {
      return;
    }
    if (p != null) {
      setState(() {
        _pasien = _OpsiPasien.dari(p);
        _data = _data?.denganNama(p.nama);
      });
    }
  }

  Future<void> _muatUlangKehamilan() async {
    final _DataKunjungan? d = _data;
    if (d == null) {
      return;
    }
    await context.read<KunjunganViewModel>().muatKehamilan(d.pasienId);
  }

  Future<void> _pilihTanggal() async {
    final DateTime hariIni = _hanyaTanggal(DateTime.now());

    // Jika tanggal asli sudah lewat, tetap boleh dipilih (tidak memaksa maju).
    final DateTime awal =
        _tanggalAwal.isBefore(hariIni) ? _tanggalAwal : hariIni;
    DateTime akhir = hariIni.add(const Duration(days: 90));
    if (_tanggalAwal.isAfter(akhir)) {
      akhir = _tanggalAwal;
    }

    final DateTime? hasil = await showDatePicker(
      context: context,
      initialDate: _tanggal,
      firstDate: awal,
      lastDate: akhir,
      helpText: 'Pilih tanggal kunjungan',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (hasil != null) {
      setState(() => _tanggal = _hanyaTanggal(hasil));
    }
  }

  void _kembali() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.toStafKunjunganShow(widget.id));
    }
  }

  Future<bool> _bolehKeluar() async {
    if (!_kotor) {
      return true;
    }
    return Notifier.konfirmasi(
      context,
      judul: 'Buang perubahan?',
      pesan: 'Perubahan yang belum disimpan akan hilang.',
      teksYa: 'Ya, buang',
      teksTidak: 'Lanjut mengubah',
      warnaYa: AppColors.danger,
    );
  }

  Future<void> _batal() async {
    if (await _bolehKeluar() && mounted) {
      _kembali();
    }
  }

  Future<void> _kelolaLayanan() async {
    if (await _bolehKeluar() && mounted) {
      context.go(AppRoutes.toStafKunjunganLayanan(kunjunganId: widget.id));
    }
  }

  void _batalkanPerubahan() {
    setState(() {
      _tanggal = _tanggalAwal;
      _kehamilanId = _kehamilanAwal;
      _pesanSimpan = null;
    });
    context.read<KunjunganViewModel>().bersihkanError();
  }

  Future<void> _simpan() async {
    if (_sedangSimpan || !_bisaUbah) {
      return;
    }

    if (_jumlahPerubahan == 0) {
      Notifier.info(context, 'Belum ada perubahan untuk disimpan.');
      return;
    }

    final vm = context.read<KunjunganViewModel>();
    setState(() {
      _sedangSimpan = true;
      _pesanSimpan = null;
    });

    // kehamilan_id dikirim apa adanya: null berarti "lepas kaitan kehamilan".
    final Map<String, dynamic> data = {
      'tanggal': _tanggalApi(_tanggal),
      'kehamilan_id': _kehamilanId,
    };

    final bool ok = await vm.ubah(widget.id, data);
    if (!mounted) {
      return;
    }
    setState(() => _sedangSimpan = false);

    if (ok) {
      final int? no = _data?.noAntrian;
      Notifier.sukses(
        context,
        no == null
            ? 'Kunjungan berhasil diperbarui.'
            : 'Kunjungan antrian No. $no berhasil diperbarui.',
      );
      context.go(AppRoutes.toStafKunjunganShow(widget.id));
      return;
    }

    // Gagal: kesalahan kolom tampil di bawah kolomnya; pesan umum di atas tombol.
    final bool validasi = vm.error?.validasiGagal ?? false;
    setState(() {
      _pesanSimpan = validasi
          ? 'Periksa kembali isian yang ditandai.'
          : (vm.pesanError ?? 'Perubahan belum dapat disimpan.');
    });
    if (!validasi) {
      Notifier.gagal(context, _pesanSimpan!);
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
        isi = const _SkeletonForm();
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
        isi = _bangunForm(context);
        break;
    }

    return PopScope(
      canPop: !_kotor,
      onPopInvokedWithResult: (berhasilPop, _) async {
        if (berhasilPop) {
          return;
        }
        if (await _bolehKeluar() && mounted) {
          _kembali();
        }
      },
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(
                data: _data,
                saatKembali: _fase == _Fase.siap
                    ? _batal
                    : () => context.go(AppRoutes.stafKunjungan),
              ),
              const SizedBox(height: AppSpacing.s6),
              isi,
            ],
          ),
        ),
      ),
    );
  }

  Widget _bangunForm(BuildContext context) {
    final vm = context.watch<KunjunganViewModel>();
    final _DataKunjungan d = _data!;

    // Daftar kehamilan: yang aktif + kehamilan yang sedang terpasang di kunjungan
    // ini (agar pilihan awal tetap tampil walau kehamilannya sudah berakhir).
    final List<_OpsiKehamilan> kehamilan = vm.daftarKehamilan
        .map(_OpsiKehamilan.dari)
        .where((k) => k.aktif || k.id == _kehamilanAwal)
        .toList();

    String labelKehamilan(String? id) {
      if (id == null) {
        return 'Tidak terkait kehamilan';
      }
      for (final k in kehamilan) {
        if (k.id == id) {
          return k.label;
        }
      }
      return 'Terkait kehamilan';
    }

    final Widget formulir = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!_bisaUbah) ...[
          _BannerTerkunci(
            status: d.status,
            saatLihatDetail: () =>
                context.go(AppRoutes.toStafKunjunganShow(widget.id)),
          ),
          const SizedBox(height: AppSpacing.s4),
        ],
        _SeksiPasien(nama: d.namaPasien, pasien: _pasien),
        const SizedBox(height: AppSpacing.s4),
        _SeksiDetail(
          bisaUbah: _bisaUbah,
          tanggal: _tanggal,
          tanggalAwal: _tanggalAwal,
          tanggalBerubah: _tanggalBerubah,
          saatPilihTanggal: _pilihTanggal,
          errorTanggal: vm.kesalahanUntuk('tanggal'),
          sedangMemuatKehamilan: vm.sedangMemuatKehamilan,
          kehamilan: kehamilan,
          kehamilanId: _kehamilanId,
          kehamilanAwalLabel: labelKehamilan(_kehamilanAwal),
          kehamilanBerubah: _kehamilanBerubah,
          errorKehamilan: vm.kesalahanUntuk('kehamilan_id'),
          saatGantiKehamilan: (v) => setState(() => _kehamilanId = v),
          saatMuatUlangKehamilan: _muatUlangKehamilan,
          saatTambahKehamilan: () => context.go(
            AppRoutes.toStafKehamilanCreate(pasienId: d.pasienId),
          ),
        ),
        const SizedBox(height: AppSpacing.s4),
        _SeksiLayanan(
          bisaKelola: d.status != 'batal',
          saatKelola: _kelolaLayanan,
        ),
        const SizedBox(height: AppSpacing.s4),
        _BarAksi(
          bisaUbah: _bisaUbah,
          jumlahPerubahan: _jumlahPerubahan,
          pesanError: _pesanSimpan,
          sedangSimpan: _sedangSimpan,
          saatSimpan: _simpan,
          saatBatal: _batal,
          saatKembaliKeDetail: () =>
              context.go(AppRoutes.toStafKunjunganShow(widget.id)),
        ),
      ],
    );

    final Widget ringkasan = _KartuRingkasan(
      data: d,
      tanggalAwal: _tanggalAwal,
      tanggalBaru: _tanggal,
      tanggalBerubah: _tanggalBerubah,
      kehamilanAwal: labelKehamilan(_kehamilanAwal),
      kehamilanBaru: labelKehamilan(_kehamilanId),
      kehamilanBerubah: _kehamilanBerubah,
      bisaUbah: _bisaUbah,
      saatBatalkanPerubahan: _batalkanPerubahan,
    );

    if (context.isDesktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 3, child: formulir),
          const SizedBox(width: AppSpacing.s6),
          Expanded(flex: 1, child: ringkasan),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ringkasan,
        const SizedBox(height: AppSpacing.s4),
        formulir,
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

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        IconButton(
          tooltip: 'Kembali',
          onPressed: saatKembali,
          icon: const Icon(Icons.arrow_back),
        ),
        const SizedBox(width: AppSpacing.s2),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text('Ubah Kunjungan',
                    style: tema.textTheme.headlineMedium),
              ),
              const SizedBox(height: AppSpacing.s1),
              if (d == null)
                Text(
                  'Memperbarui tanggal dan kehamilan terkait kunjungan.',
                  style: tema.textTheme.bodyMedium
                      ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                )
              else
                Wrap(
                  spacing: AppSpacing.s2,
                  runSpacing: AppSpacing.s1,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Antrian No. ${d.noAntrian}  •  ${d.namaPasien}',
                      style: tema.textTheme.bodyMedium
                          ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                    ),
                    _LencanaStatus(status: d.status),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Lencana status: ikon + teks + warna (tidak bergantung pada warna saja).
class _LencanaStatus extends StatelessWidget {
  final String status;
  const _LencanaStatus({required this.status});

  @override
  Widget build(BuildContext context) {
    final _InfoStatus s = _infoStatus(status);

    return Semantics(
      label: 'Status ${s.label}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s2,
          vertical: AppSpacing.s1,
        ),
        decoration: BoxDecoration(
          color: s.latar,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(s.ikon, size: 14, color: s.teks),
            const SizedBox(width: AppSpacing.s1),
            Text(
              s.label,
              style: TextStyle(
                color: s.teks,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// BANNER MODE BACA SAJA
// =============================================================================

class _BannerTerkunci extends StatelessWidget {
  final String status;
  final VoidCallback saatLihatDetail;

  const _BannerTerkunci({
    required this.status,
    required this.saatLihatDetail,
  });

  @override
  Widget build(BuildContext context) {
    final _InfoStatus s = _infoStatus(status);

    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.s4),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF3C7),
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: const Color(0xFFF59E0B)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.lock_outline, color: Color(0xFF92400E)),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Kunjungan ini tidak dapat diubah',
                    style: TextStyle(
                      color: Color(0xFF92400E),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s1),
                  Text(
                    'Statusnya sudah "${s.label}". Kunjungan hanya bisa diubah '
                    'saat berstatus Menunggu atau Dipanggil.',
                    style: const TextStyle(
                      color: Color(0xFF92400E),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  TextButton.icon(
                    onPressed: saatLihatDetail,
                    icon: const Icon(Icons.visibility_outlined, size: 18),
                    label: const Text('Lihat detail kunjungan'),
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
// KARTU SEKSI (pembungkus bernomor)
// =============================================================================

class _Seksi extends StatelessWidget {
  final int nomor;
  final String judul;
  final String? deskripsi;
  final String? tag; // mis. "dapat diubah" / "tidak dapat diubah"
  final IconData? ikonTag;
  final Widget isi;

  const _Seksi({
    required this.nomor,
    required this.judul,
    required this.isi,
    this.deskripsi,
    this.tag,
    this.ikonTag,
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 14,
                backgroundColor: tema.colorScheme.primaryContainer,
                foregroundColor: tema.colorScheme.onPrimaryContainer,
                child: Text('$nomor',
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: AppSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Wrap(
                        spacing: AppSpacing.s2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            judul,
                            style: tema.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          if (tag != null)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (ikonTag != null)
                                  Icon(ikonTag,
                                      size: 14,
                                      color: tema.colorScheme.onSurfaceVariant),
                                if (ikonTag != null)
                                  const SizedBox(width: AppSpacing.s1),
                                Text(
                                  tag!,
                                  style: tema.textTheme.bodySmall?.copyWith(
                                    color: tema.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    if (deskripsi != null)
                      Text(
                        deskripsi!,
                        style: tema.textTheme.bodySmall?.copyWith(
                            color: tema.colorScheme.onSurfaceVariant),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s4),
          isi,
        ],
      ),
    );
  }
}

/// Teks kesalahan di bawah kolom: ikon + teks (tidak hanya warna merah).
class _TeksError extends StatelessWidget {
  final String pesan;
  const _TeksError(this.pesan);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.s2),
      child: Semantics(
        liveRegion: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.error_outline, size: 16, color: AppColors.danger),
            const SizedBox(width: AppSpacing.s1),
            Expanded(
              child: Text(
                pesan,
                style: const TextStyle(color: AppColors.danger, fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// SEKSI 1: PASIEN (hanya baca)
// =============================================================================

class _SeksiPasien extends StatelessWidget {
  final String nama;
  final _OpsiPasien? pasien;

  const _SeksiPasien({required this.nama, required this.pasien});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final String? info =
        pasien == null ? null : '${pasien!.umur}  •  ${pasien!.noHp}';

    return _Seksi(
      nomor: 1,
      judul: 'Pasien',
      tag: 'tidak dapat diubah',
      ikonTag: Icons.lock_outline,
      deskripsi:
          'Salah pasien? Batalkan kunjungan ini di daftar, lalu daftarkan ulang.',
      isi: Semantics(
        container: true,
        label: 'Pasien $nama${info == null ? '' : ', $info'}. Tidak dapat diubah.',
        excludeSemantics: true,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.all(AppSpacing.s3),
          decoration: BoxDecoration(
            color: tema.colorScheme.surfaceContainerLow,
            borderRadius: AppRadius.lgAll,
            border: Border.all(color: tema.colorScheme.outlineVariant),
          ),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: tema.colorScheme.secondaryContainer,
                foregroundColor: tema.colorScheme.onSecondaryContainer,
                child: const Icon(Icons.person_outline),
              ),
              const SizedBox(width: AppSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(nama,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    if (info != null)
                      Text(info, style: tema.textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// SEKSI 2: DETAIL KUNJUNGAN (tanggal + kehamilan) — grid 2 kolom
// =============================================================================

class _SeksiDetail extends StatelessWidget {
  final bool bisaUbah;
  final DateTime tanggal;
  final DateTime tanggalAwal;
  final bool tanggalBerubah;
  final VoidCallback saatPilihTanggal;
  final String? errorTanggal;
  final bool sedangMemuatKehamilan;
  final List<_OpsiKehamilan> kehamilan;
  final String? kehamilanId;
  final String kehamilanAwalLabel;
  final bool kehamilanBerubah;
  final String? errorKehamilan;
  final ValueChanged<String?> saatGantiKehamilan;
  final VoidCallback saatMuatUlangKehamilan;
  final VoidCallback saatTambahKehamilan;

  const _SeksiDetail({
    required this.bisaUbah,
    required this.tanggal,
    required this.tanggalAwal,
    required this.tanggalBerubah,
    required this.saatPilihTanggal,
    required this.errorTanggal,
    required this.sedangMemuatKehamilan,
    required this.kehamilan,
    required this.kehamilanId,
    required this.kehamilanAwalLabel,
    required this.kehamilanBerubah,
    required this.errorKehamilan,
    required this.saatGantiKehamilan,
    required this.saatMuatUlangKehamilan,
    required this.saatTambahKehamilan,
  });

  @override
  Widget build(BuildContext context) {
    // ---- Kolom tanggal
    final Widget kolomTanggal = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          borderRadius: AppRadius.lgAll,
          onTap: bisaUbah ? saatPilihTanggal : null,
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: 'Tanggal kunjungan',
              prefixIcon: const Icon(Icons.calendar_today_outlined),
              suffixIcon: bisaUbah ? const Icon(Icons.arrow_drop_down) : null,
              enabled: bisaUbah,
              helperText: tanggalBerubah
                  ? 'Diubah. Semula: ${_formatTanggalPanjang(tanggalAwal)}'
                  : null,
            ),
            child: Text(_formatTanggalPanjang(tanggal)),
          ),
        ),
        if (errorTanggal != null) _TeksError(errorTanggal!),
      ],
    );

    // ---- Kolom kehamilan
    Widget kolomKehamilan;

    if (sedangMemuatKehamilan) {
      kolomKehamilan = const InputDecorator(
        decoration: InputDecoration(
          labelText: 'Kehamilan terkait',
          prefixIcon: Icon(Icons.pregnant_woman_outlined),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: AppSpacing.s2),
            Text('Memuat kehamilan...'),
          ],
        ),
      );
    } else if (kehamilan.isEmpty && kehamilanId != null) {
      // Kunjungan terkait kehamilan, tetapi daftarnya tidak berhasil dimuat.
      kolomKehamilan = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const InputDecorator(
            decoration: InputDecoration(
              labelText: 'Kehamilan terkait',
              prefixIcon: Icon(Icons.pregnant_woman_outlined),
              helperText: 'Daftar kehamilan belum termuat.',
            ),
            child: Text('Terkait kehamilan'),
          ),
          if (bisaUbah)
            TextButton.icon(
              onPressed: saatMuatUlangKehamilan,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Muat ulang'),
            ),
        ],
      );
    } else if (kehamilan.isEmpty) {
      kolomKehamilan = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const InputDecorator(
            decoration: InputDecoration(
              labelText: 'Kehamilan terkait',
              prefixIcon: Icon(Icons.pregnant_woman_outlined),
              helperText: 'Pasien tidak punya kehamilan aktif.',
            ),
            child: Text('Tidak ada'),
          ),
          if (bisaUbah)
            TextButton.icon(
              onPressed: saatTambahKehamilan,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Catat kehamilan baru'),
            ),
        ],
      );
    } else {
      // Nilai dropdown harus ada di daftar item, jika tidak Flutter melempar error.
      final bool ada = kehamilan.any((k) => k.id == kehamilanId);
      kolomKehamilan = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String?>(
            // ignore: deprecated_member_use
            value: ada ? kehamilanId : null,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: 'Kehamilan terkait',
              prefixIcon: const Icon(Icons.pregnant_woman_outlined),
              helperText: kehamilanBerubah
                  ? 'Diubah. Semula: $kehamilanAwalLabel'
                  : 'Pilih "Tidak terkait" bila bukan pemeriksaan kehamilan.',
              helperMaxLines: 2,
            ),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('Tidak terkait kehamilan'),
              ),
              for (final k in kehamilan)
                DropdownMenuItem<String?>(
                  value: k.id,
                  child: Text(k.label, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: bisaUbah ? saatGantiKehamilan : null,
          ),
          if (errorKehamilan != null) _TeksError(errorKehamilan!),
        ],
      );
    }

    return _Seksi(
      nomor: 2,
      judul: 'Detail kunjungan',
      tag: bisaUbah ? 'dapat diubah' : 'tidak dapat diubah',
      ikonTag: bisaUbah ? Icons.edit_outlined : Icons.lock_outline,
      deskripsi: 'Ubah tanggal bila pasien datang di hari lain.',
      isi: LayoutBuilder(
        builder: (context, c) {
          if (c.maxWidth >= 600) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: kolomTanggal),
                const SizedBox(width: AppSpacing.s4),
                Expanded(child: kolomKehamilan),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              kolomTanggal,
              const SizedBox(height: AppSpacing.s4),
              kolomKehamilan,
            ],
          );
        },
      ),
    );
  }
}

// =============================================================================
// SEKSI 3: LAYANAN (diarahkan ke halaman khusus)
// =============================================================================

class _SeksiLayanan extends StatelessWidget {
  final bool bisaKelola;
  final VoidCallback saatKelola;

  const _SeksiLayanan({required this.bisaKelola, required this.saatKelola});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return _Seksi(
      nomor: 3,
      judul: 'Layanan',
      tag: 'dikelola terpisah',
      ikonTag: Icons.open_in_new,
      deskripsi:
          'Tarif layanan disalin saat ditambahkan, jadi dikelola di halaman sendiri.',
      isi: Container(
        padding: const EdgeInsets.all(AppSpacing.s3),
        decoration: BoxDecoration(
          color: tema.colorScheme.surfaceContainerLow,
          borderRadius: AppRadius.lgAll,
        ),
        child: LayoutBuilder(
          builder: (context, c) {
            final Widget teks = Row(
              children: [
                Icon(Icons.playlist_add_check_outlined,
                    color: tema.colorScheme.onSurfaceVariant),
                const SizedBox(width: AppSpacing.s3),
                Expanded(
                  child: Text(
                    'Tambah atau hapus layanan untuk kunjungan ini.',
                    style: tema.textTheme.bodyMedium,
                  ),
                ),
              ],
            );

            final Widget tombol = OutlinedButton.icon(
              onPressed: bisaKelola ? saatKelola : null,
              icon: const Icon(Icons.tune, size: 18),
              label: const Text('Kelola layanan'),
            );

            if (c.maxWidth >= 600) {
              return Row(
                children: [
                  Expanded(child: teks),
                  const SizedBox(width: AppSpacing.s3),
                  tombol,
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [teks, const SizedBox(height: AppSpacing.s3), tombol],
            );
          },
        ),
      ),
    );
  }
}

// =============================================================================
// KARTU RINGKASAN (sebelum -> sesudah)
// =============================================================================

class _KartuRingkasan extends StatelessWidget {
  final _DataKunjungan data;
  final DateTime tanggalAwal;
  final DateTime tanggalBaru;
  final bool tanggalBerubah;
  final String kehamilanAwal;
  final String kehamilanBaru;
  final bool kehamilanBerubah;
  final bool bisaUbah;
  final VoidCallback saatBatalkanPerubahan;

  const _KartuRingkasan({
    required this.data,
    required this.tanggalAwal,
    required this.tanggalBaru,
    required this.tanggalBerubah,
    required this.kehamilanAwal,
    required this.kehamilanBaru,
    required this.kehamilanBerubah,
    required this.bisaUbah,
    required this.saatBatalkanPerubahan,
  });

  /// Baris tetap (tidak bisa berubah).
  Widget _barisTetap(
      BuildContext context, IconData ikon, String label, String nilai) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s3),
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
                Text(nilai,
                    style: tema.textTheme.bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Baris yang bisa berubah: tampilkan lama (dicoret) -> baru + lencana "Diubah".
  Widget _barisUbah(BuildContext context, IconData ikon, String label,
      String lama, String baru, bool berubah) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s3),
      child: Semantics(
        container: true,
        label: berubah
            ? '$label diubah dari $lama menjadi $baru'
            : '$label: $baru, tidak berubah',
        excludeSemantics: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(ikon, size: 20, color: tema.colorScheme.onSurfaceVariant),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: AppSpacing.s2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(label, style: tema.textTheme.bodySmall),
                      if (berubah)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.s2,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE0F2FE),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.edit,
                                  size: 11, color: Color(0xFF075985)),
                              SizedBox(width: 3),
                              Text(
                                'Diubah',
                                style: TextStyle(
                                  color: Color(0xFF075985),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  if (berubah) ...[
                    Text(
                      lama,
                      style: tema.textTheme.bodySmall?.copyWith(
                        decoration: TextDecoration.lineThrough,
                        color: tema.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.subdirectory_arrow_right,
                            size: 16, color: tema.colorScheme.primary),
                        const SizedBox(width: AppSpacing.s1),
                        Expanded(
                          child: Text(
                            baru,
                            style: tema.textTheme.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ] else
                    Text(baru,
                        style: tema.textTheme.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final int jumlah = (tanggalBerubah ? 1 : 0) + (kehamilanBerubah ? 1 : 0);

    return Semantics(
      container: true,
      label: 'Ringkasan perubahan kunjungan',
      child: Container(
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
            Text('Ringkasan',
                style: tema.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: AppSpacing.s4),
            _barisTetap(context, Icons.person_outline, 'Pasien',
                data.namaPasien),
            _barisTetap(context, Icons.format_list_numbered, 'No. antrian',
                '${data.noAntrian} (tetap)'),
            _barisUbah(context, Icons.event_outlined, 'Tanggal',
                _formatTanggalPanjang(tanggalAwal),
                _formatTanggalPanjang(tanggalBaru), tanggalBerubah),
            _barisUbah(context, Icons.pregnant_woman_outlined, 'Kehamilan',
                kehamilanAwal, kehamilanBaru, kehamilanBerubah),
            const Divider(),
            const SizedBox(height: AppSpacing.s2),
            if (!bisaUbah)
              Row(
                children: [
                  const Icon(Icons.lock_outline, size: 18),
                  const SizedBox(width: AppSpacing.s2),
                  Expanded(
                    child: Text('Mode baca saja',
                        style: tema.textTheme.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w600)),
                  ),
                ],
              )
            else if (jumlah == 0)
              Row(
                children: [
                  Icon(Icons.check_circle_outline,
                      size: 18, color: tema.colorScheme.onSurfaceVariant),
                  const SizedBox(width: AppSpacing.s2),
                  Expanded(
                    child: Text('Belum ada perubahan',
                        style: tema.textTheme.bodyMedium),
                  ),
                ],
              )
            else ...[
              Semantics(
                liveRegion: true,
                child: Row(
                  children: [
                    const Icon(Icons.edit_note,
                        size: 20, color: Color(0xFF075985)),
                    const SizedBox(width: AppSpacing.s2),
                    Expanded(
                      child: Text(
                        '$jumlah perubahan belum disimpan',
                        style: tema.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF075985),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s2),
              TextButton.icon(
                onPressed: saatBatalkanPerubahan,
                icon: const Icon(Icons.undo, size: 18),
                label: const Text('Kembalikan ke semula'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// BAR AKSI (Batal / Simpan) — kanan bawah
// =============================================================================

class _BarAksi extends StatelessWidget {
  final bool bisaUbah;
  final int jumlahPerubahan;
  final String? pesanError;
  final bool sedangSimpan;
  final VoidCallback saatSimpan;
  final VoidCallback saatBatal;
  final VoidCallback saatKembaliKeDetail;

  const _BarAksi({
    required this.bisaUbah,
    required this.jumlahPerubahan,
    required this.pesanError,
    required this.sedangSimpan,
    required this.saatSimpan,
    required this.saatBatal,
    required this.saatKembaliKeDetail,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    Widget aksi;

    if (!bisaUbah) {
      aksi = Align(
        alignment: Alignment.centerRight,
        child: FilledButton.icon(
          onPressed: saatKembaliKeDetail,
          icon: const Icon(Icons.visibility_outlined),
          label: const Text('Kembali ke detail'),
        ),
      );
    } else {
      final Widget batal = OutlinedButton(
        onPressed: sedangSimpan ? null : saatBatal,
        child: const Text('Batal'),
      );

      final Widget simpan = FilledButton.icon(
        onPressed: sedangSimpan ? null : saatSimpan,
        icon: sedangSimpan
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.save_outlined),
        label: Text(
          sedangSimpan
              ? 'Menyimpan...'
              : (jumlahPerubahan > 0
                  ? 'Simpan Perubahan ($jumlahPerubahan)'
                  : 'Simpan Perubahan'),
        ),
      );

      aksi = context.isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [simpan, const SizedBox(height: AppSpacing.s2), batal],
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [batal, const SizedBox(width: AppSpacing.s3), simpan],
            );
    }

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s4),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (pesanError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.s3),
              child: Semantics(
                liveRegion: true,
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.s3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEE2E2),
                    borderRadius: AppRadius.lgAll,
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline,
                          size: 18, color: Color(0xFF991B1B)),
                      const SizedBox(width: AppSpacing.s2),
                      Expanded(
                        child: Text(
                          pesanError!,
                          style: const TextStyle(
                              color: Color(0xFF991B1B), fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          aksi,
        ],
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
// SKELETON (bentuk sama dengan form, lebar penuh)
// =============================================================================

class _SkeletonForm extends StatefulWidget {
  const _SkeletonForm();

  @override
  State<_SkeletonForm> createState() => _SkeletonFormState();
}

class _SkeletonFormState extends State<_SkeletonForm>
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
      margin: const EdgeInsets.only(bottom: AppSpacing.s4),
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

    final Widget isi = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _kartu(context, warna, 56),
        _kartu(context, warna, 56),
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