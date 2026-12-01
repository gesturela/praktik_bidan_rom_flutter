import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/kehamilan_model.dart';
import '../../../models/layanan_model.dart';
import '../../../models/pasien_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/staf/kunjungan_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman Daftarkan Kunjungan baru (peran Staf).
///
/// Dipakai router:
///   StafKunjunganCreate(pasienId: state.uri.queryParameters['pasien_id'])
/// Bila [pasienId] diisi (mis. dari halaman Pasien), pasien langsung terpilih.
///
/// Mengikuti CRUD_DESIGN.md: kartu form FULL-WIDTH, grid multi-kolom,
/// tombol Simpan/Batal di kanan bawah.
///
/// Prinsip UI/UX yang diterapkan:
///  - Visibility of system status : spinner di tombol, skeleton, pesan "memuat".
///  - Match real world            : bahasa sehari-hari, tanggal "Selasa, 1 Des 2026".
///  - User control & freedom      : tombol Batal, konfirmasi bila ada isian belum
///                                  disimpan, pasien bisa diganti kapan saja.
///  - Error prevention            : tombol tidak bisa ditekan dua kali, tanggal
///                                  dibatasi, kehamilan hanya yang masih aktif.
///  - Recognition > recall        : pasien dicari lewat nama/HP, layanan dipilih
///                                  dari daftar bertarif.
///  - Accessibility               : target sentuh >= 48 dp, Semantics, status tidak
///                                  hanya dengan warna, hormati "kurangi animasi".
///  - Responsif                   : desktop = form + kartu ringkasan, mobile = 1 kolom.
///
/// KONTRAK DATA dari KunjunganViewModel (staf) — sesuaikan view model Anda:
///
///   // --- Referensi (GET /staf/referensi/layanan) ---
///   List<LayananModel> daftarLayanan;
///   Future<bool> muatLayanan();
///
///   // --- Pencarian pasien (GET /staf/pasien?cari=&page=1) ---
///   List<PasienModel> hasilPasien;
///   bool sedangMencariPasien;
///   Future<void> cariPasien(String kata);
///   Future<PasienModel?> ambilPasien(String id);   // GET /staf/pasien/{id}
///
///   // --- Kehamilan pasien (GET /staf/kehamilan?pasien_id=) ---
///   List<KehamilanModel> daftarKehamilan;
///   bool sedangMemuatKehamilan;
///   Future<void> muatKehamilan(String pasienId);
///
///   // --- Simpan (POST /staf/kunjungan) ---
///   // body: { pasien_id, kehamilan_id?, tanggal 'yyyy-MM-dd', layanan_ids: [..] }
///   // no_antrian, status, didaftarkan_oleh diisi SERVER.
///   Future<bool> simpan(Map<String, dynamic> data);
///   String? idKunjunganBaru;   // untuk pindah ke halaman detail
///   int? noAntrianBaru;        // untuk pesan sukses
///
///   // + dari BaseViewModel: sedangMemuat, sedangMenyimpan, error,
///   //   pesanError, kesalahanUntuk('kolom')
///
/// Properti model hanya dibaca di tiga adapter (_OpsiPasien, _OpsiKehamilan,
/// _OpsiLayanan). Jika nama properti model berbeda, ubah di sana saja.
class StafKunjunganCreate extends StatelessWidget {
  final String? pasienId;

  const StafKunjunganCreate({super.key, this.pasienId});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<KunjunganViewModel>(
      create: (_) => KunjunganViewModel(),
      child: _IsiHalaman(pasienIdAwal: pasienId),
    );
  }
}

// =============================================================================
// ADAPTER (model -> tampilan)
// =============================================================================

class _OpsiPasien {
  final String id;
  final String nama;
  final dynamic tanggalLahir; // String 'yyyy-MM-dd' atau DateTime
  final String noHp;

  const _OpsiPasien({
    required this.id,
    required this.nama,
    required this.tanggalLahir,
    required this.noHp,
  });

  factory _OpsiPasien.dari(PasienModel p) {
    return _OpsiPasien(
      id: p.id.toString(),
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

  String get label => 'Kehamilan ke-$kehamilanKe  •  HPHT ${_formatTanggal(hpht)}';
}

class _OpsiLayanan {
  final String id;
  final String nama;
  final double tarif;

  const _OpsiLayanan({
    required this.id,
    required this.nama,
    required this.tarif,
  });

  factory _OpsiLayanan.dari(LayananModel l) {
    return _OpsiLayanan(
      id: l.id.toString(),
      nama: l.namaLayanan,
      tarif: _keDouble(l.tarif),
    );
  }
}

// =============================================================================
// FORMAT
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

double _keDouble(dynamic nilai) {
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
String _formatTanggalPanjang(DateTime t) {
  return '${_hari[t.weekday - 1]}, ${_formatTanggal(t)}';
}

String _tanggalApi(DateTime t) => '${t.year}-${_dua(t.month)}-${_dua(t.day)}';

/// 150000 -> "Rp 150.000"
String _rupiah(double angka) {
  final String teks = angka.round().toString();
  final StringBuffer hasil = StringBuffer();
  for (int i = 0; i < teks.length; i++) {
    if (i > 0 && (teks.length - i) % 3 == 0) {
      hasil.write('.');
    }
    hasil.write(teks[i]);
  }
  return 'Rp $hasil';
}

// =============================================================================
// ISI HALAMAN
// =============================================================================

class _IsiHalaman extends StatefulWidget {
  final String? pasienIdAwal;
  const _IsiHalaman({this.pasienIdAwal});

  @override
  State<_IsiHalaman> createState() => _IsiHalamanState();
}

class _IsiHalamanState extends State<_IsiHalaman> {
  final TextEditingController _cariPasien = TextEditingController();
  final TextEditingController _cariLayanan = TextEditingController();
  Timer? _tunda;

  // ---- Isian form
  _OpsiPasien? _pasien;
  String? _kehamilanId;
  DateTime _tanggal = DateTime.now();
  final Set<String> _layananDipilih = <String>{};

  // ---- Status tampilan
  bool _sudahCoba = false; // true setelah Simpan ditekan (untuk menampilkan error)
  bool _gagalMuatLayanan = false;
  bool _sedangSimpan = false; // pengaman klik ganda
  String? _pesanSimpan;

  /// true bila ada isian yang belum disimpan.
  bool get _kotor =>
      _pasien != null || _layananDipilih.isNotEmpty || _kehamilanId != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _mulai());
  }

  @override
  void dispose() {
    _tunda?.cancel();
    _cariPasien.dispose();
    _cariLayanan.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _mulai() async {
    final vm = context.read<KunjunganViewModel>();

    final Future<bool> muatLayanan = vm.muatLayanan();

    final String? awal = widget.pasienIdAwal;
    if (awal != null && awal.isNotEmpty) {
      final PasienModel? p = await vm.ambilPasien(awal);
      if (!mounted) {
        return;
      }
      if (p != null) {
        await _pilihPasien(_OpsiPasien.dari(p));
      }
    }

    final bool ok = await muatLayanan;
    if (mounted) {
      setState(() => _gagalMuatLayanan = !ok);
    }
  }

  Future<void> _muatUlangLayanan() async {
    setState(() => _gagalMuatLayanan = false);
    final bool ok = await context.read<KunjunganViewModel>().muatLayanan();
    if (mounted) {
      setState(() => _gagalMuatLayanan = !ok);
    }
  }

  /// Menunggu pengguna selesai mengetik (400 ms) sebelum memanggil API.
  void _saatMengetikPasien(String teks) {
    setState(() {});
    _tunda?.cancel();
    if (teks.trim().length < 2) {
      return;
    }
    _tunda = Timer(const Duration(milliseconds: 400), () {
      context.read<KunjunganViewModel>().cariPasien(teks.trim());
    });
  }

  Future<void> _pilihPasien(_OpsiPasien p) async {
    setState(() {
      _pasien = p;
      _kehamilanId = null;
    });
    _cariPasien.clear();
    await context.read<KunjunganViewModel>().muatKehamilan(p.id);
  }

  void _gantiPasien() {
    setState(() {
      _pasien = null;
      _kehamilanId = null;
    });
  }

  Future<void> _pilihTanggal() async {
    final DateTime hariIni = DateTime.now();
    final DateTime awal = DateTime(hariIni.year, hariIni.month, hariIni.day);

    final DateTime? hasil = await showDatePicker(
      context: context,
      initialDate: _tanggal.isBefore(awal) ? awal : _tanggal,
      firstDate: awal, // kunjungan tidak boleh di masa lalu
      lastDate: awal.add(const Duration(days: 90)),
      helpText: 'Pilih tanggal kunjungan',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (hasil != null) {
      setState(() => _tanggal = hasil);
    }
  }

  void _kembali() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.stafKunjungan);
    }
  }

  Future<bool> _bolehKeluar() async {
    if (!_kotor) {
      return true;
    }
    return Notifier.konfirmasi(
      context,
      judul: 'Batalkan pendaftaran?',
      pesan: 'Isian yang belum disimpan akan hilang.',
      teksYa: 'Ya, batalkan',
      teksTidak: 'Lanjut mengisi',
      warnaYa: AppColors.danger,
    );
  }

  Future<void> _batal() async {
    if (await _bolehKeluar() && mounted) {
      _kembali();
    }
  }

  Future<void> _simpan() async {
    if (_sedangSimpan) {
      return;
    }
    setState(() {
      _sudahCoba = true;
      _pesanSimpan = null;
    });

    if (_pasien == null) {
      setState(() {
        _pesanSimpan = 'Pilih pasien terlebih dahulu.';
      });
      return;
    }

    final vm = context.read<KunjunganViewModel>();
    setState(() => _sedangSimpan = true);

    final Map<String, dynamic> data = {
      'pasien_id': _pasien!.id,
      'tanggal': _tanggalApi(_tanggal),
      'layanan_ids': _layananDipilih.toList(),
    };
    if (_kehamilanId != null) {
      data['kehamilan_id'] = _kehamilanId;
    }

    final bool ok = await vm.simpan(data);
    if (!mounted) {
      return;
    }
    setState(() => _sedangSimpan = false);

    if (ok) {
      final int? no = vm.noAntrianBaru;
      Notifier.sukses(
        context,
        no == null
            ? 'Kunjungan berhasil didaftarkan.'
            : 'Kunjungan didaftarkan. Nomor antrian: $no.',
      );
      final String? id = vm.idKunjunganBaru;
      if (id != null) {
        context.go(AppRoutes.toStafKunjunganShow(id));
      } else {
        context.go(AppRoutes.stafKunjungan);
      }
      return;
    }

    // Gagal: kesalahan kolom tampil di bawah kolomnya; pesan umum di atas tombol.
    final bool validasi = vm.error?.validasiGagal ?? false;
    setState(() {
      _pesanSimpan = validasi
          ? 'Periksa kembali isian yang ditandai.'
          : (vm.pesanError ?? 'Kunjungan belum dapat disimpan.');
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
    final vm = context.watch<KunjunganViewModel>();

    final List<_OpsiLayanan> layanan =
        vm.daftarLayanan.map(_OpsiLayanan.dari).toList();

    final List<_OpsiKehamilan> kehamilan = vm.daftarKehamilan
        .map(_OpsiKehamilan.dari)
        .where((k) => k.aktif)
        .toList();

    double total = 0;
    for (final l in layanan) {
      if (_layananDipilih.contains(l.id)) {
        total += l.tarif;
      }
    }

    final Widget formulir = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SeksiPasien(
          pasien: _pasien,
          kontrolCari: _cariPasien,
          hasil: vm.hasilPasien.map(_OpsiPasien.dari).toList(),
          sedangMencari: vm.sedangMencariPasien,
          sudahMengetik: _cariPasien.text.trim().length >= 2,
          errorTeks: (_sudahCoba && _pasien == null)
              ? 'Pasien wajib dipilih.'
              : vm.kesalahanUntuk('pasien_id'),
          saatMengetik: _saatMengetikPasien,
          saatPilih: _pilihPasien,
          saatGanti: _gantiPasien,
          saatRegistrasi: () => context.go(AppRoutes.stafPasienCreate),
        ),
        const SizedBox(height: AppSpacing.s4),
        _SeksiDetail(
          tanggal: _tanggal,
          saatPilihTanggal: _pilihTanggal,
          errorTanggal: vm.kesalahanUntuk('tanggal'),
          pasienTerpilih: _pasien != null,
          sedangMemuatKehamilan: vm.sedangMemuatKehamilan,
          kehamilan: kehamilan,
          kehamilanId: _kehamilanId,
          errorKehamilan: vm.kesalahanUntuk('kehamilan_id'),
          saatGantiKehamilan: (v) => setState(() => _kehamilanId = v),
          saatTambahKehamilan: () => context.go(
            AppRoutes.toStafKehamilanCreate(pasienId: _pasien?.id),
          ),
        ),
        const SizedBox(height: AppSpacing.s4),
        _SeksiLayanan(
          layanan: layanan,
          dipilih: _layananDipilih,
          kontrolCari: _cariLayanan,
          sedangMemuat: vm.sedangMemuat && layanan.isEmpty,
          gagalMuat: _gagalMuatLayanan,
          errorTeks: vm.kesalahanUntuk('layanan_ids'),
          saatCari: (_) => setState(() {}),
          saatUbah: (id, pilih) => setState(() {
            if (pilih) {
              _layananDipilih.add(id);
            } else {
              _layananDipilih.remove(id);
            }
          }),
          saatMuatUlang: _muatUlangLayanan,
        ),
        const SizedBox(height: AppSpacing.s4),
        _BarAksi(
          pesanError: _pesanSimpan,
          sedangSimpan: _sedangSimpan,
          saatSimpan: _simpan,
          saatBatal: _batal,
        ),
      ],
    );

    final Widget ringkasan = _KartuRingkasan(
      pasien: _pasien,
      tanggal: _tanggal,
      jumlahLayanan: _layananDipilih.length,
      total: total,
      adaKehamilan: _kehamilanId != null,
    );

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
              _Header(saatKembali: _batal),
              const SizedBox(height: AppSpacing.s6),
              if (context.isDesktop)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: formulir),
                    const SizedBox(width: AppSpacing.s6),
                    Expanded(flex: 1, child: ringkasan),
                  ],
                )
              else ...[
                ringkasan,
                const SizedBox(height: AppSpacing.s4),
                formulir,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// HEADER
// =============================================================================

class _Header extends StatelessWidget {
  final VoidCallback saatKembali;
  const _Header({required this.saatKembali});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        IconButton(
          tooltip: 'Kembali ke daftar kunjungan',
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
                child: Text('Daftarkan Kunjungan',
                    style: tema.textTheme.headlineMedium),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Pilih pasien, tentukan tanggal, lalu pilih layanan. '
                'Nomor antrian dibuat otomatis.',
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
// KARTU SEKSI (pembungkus bernomor)
// =============================================================================

class _Seksi extends StatelessWidget {
  final int nomor;
  final String judul;
  final String? deskripsi;
  final bool wajib;
  final Widget isi;

  const _Seksi({
    required this.nomor,
    required this.judul,
    required this.isi,
    this.deskripsi,
    this.wajib = false,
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
                      child: Text.rich(
                        TextSpan(
                          text: judul,
                          style: tema.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                          children: [
                            if (wajib)
                              TextSpan(
                                text: '  wajib',
                                style: tema.textTheme.bodySmall?.copyWith(
                                  color: AppColors.danger,
                                  fontWeight: FontWeight.w600,
                                ),
                              )
                            else
                              TextSpan(
                                text: '  opsional',
                                style: tema.textTheme.bodySmall?.copyWith(
                                  color: tema.colorScheme.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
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
// SEKSI 1: PASIEN
// =============================================================================

class _SeksiPasien extends StatelessWidget {
  final _OpsiPasien? pasien;
  final TextEditingController kontrolCari;
  final List<_OpsiPasien> hasil;
  final bool sedangMencari;
  final bool sudahMengetik;
  final String? errorTeks;
  final ValueChanged<String> saatMengetik;
  final ValueChanged<_OpsiPasien> saatPilih;
  final VoidCallback saatGanti;
  final VoidCallback saatRegistrasi;

  const _SeksiPasien({
    required this.pasien,
    required this.kontrolCari,
    required this.hasil,
    required this.sedangMencari,
    required this.sudahMengetik,
    required this.errorTeks,
    required this.saatMengetik,
    required this.saatPilih,
    required this.saatGanti,
    required this.saatRegistrasi,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    Widget isi;

    if (pasien != null) {
      // ---- Pasien sudah dipilih: tampilkan ringkasan + tombol ganti
      isi = Container(
        padding: const EdgeInsets.all(AppSpacing.s3),
        decoration: BoxDecoration(
          color: tema.colorScheme.primaryContainer.withValues(alpha: 0.4),
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: tema.colorScheme.primary),
        ),
        child: Row(
          children: [
            Icon(Icons.check_circle, color: tema.colorScheme.primary),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(pasien!.nama,
                      style: tema.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700)),
                  Text('${pasien!.umur}  •  ${pasien!.noHp}',
                      style: tema.textTheme.bodySmall),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: saatGanti,
              icon: const Icon(Icons.swap_horiz, size: 18),
              label: const Text('Ganti'),
            ),
          ],
        ),
      );
    } else {
      // ---- Belum dipilih: kolom cari + hasil
      final List<Widget> hasilWidget = [];

      if (sedangMencari) {
        hasilWidget.add(const Padding(
          padding: EdgeInsets.all(AppSpacing.s4),
          child: Center(child: CircularProgressIndicator()),
        ));
      } else if (sudahMengetik && hasil.isEmpty) {
        hasilWidget.add(
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.s3),
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.s4),
              decoration: BoxDecoration(
                color: tema.colorScheme.surfaceContainerLow,
                borderRadius: AppRadius.lgAll,
              ),
              child: Row(
                children: [
                  const Icon(Icons.person_search_outlined),
                  const SizedBox(width: AppSpacing.s3),
                  const Expanded(
                    child: Text('Pasien tidak ditemukan. Belum terdaftar?'),
                  ),
                  TextButton(
                    onPressed: saatRegistrasi,
                    child: const Text('Registrasi pasien'),
                  ),
                ],
              ),
            ),
          ),
        );
      } else {
        for (final p in hasil) {
          hasilWidget.add(
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s2),
              child: Semantics(
                button: true,
                label: 'Pilih pasien ${p.nama}, ${p.umur}, ${p.noHp}',
                excludeSemantics: true,
                child: InkWell(
                  borderRadius: AppRadius.lgAll,
                  onTap: () => saatPilih(p),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 56),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.s3,
                      vertical: AppSpacing.s2,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: AppRadius.lgAll,
                      border:
                          Border.all(color: tema.colorScheme.outlineVariant),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: tema.colorScheme.secondaryContainer,
                          foregroundColor:
                              tema.colorScheme.onSecondaryContainer,
                          child: const Icon(Icons.person_outline),
                        ),
                        const SizedBox(width: AppSpacing.s3),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(p.nama,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: tema.textTheme.titleSmall),
                              Text('${p.umur}  •  ${p.noHp}',
                                  style: tema.textTheme.bodySmall),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }
      }

      isi = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: kontrolCari,
            onChanged: saatMengetik,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              labelText: 'Cari pasien',
              hintText: 'Ketik nama atau nomor HP (min. 2 huruf)',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: kontrolCari.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Hapus pencarian',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        kontrolCari.clear();
                        saatMengetik('');
                      },
                    ),
            ),
          ),
          ...hasilWidget,
        ],
      );
    }

    return _Seksi(
      nomor: 1,
      judul: 'Pasien',
      deskripsi: 'Cari pasien yang akan berkunjung.',
      wajib: true,
      isi: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          isi,
          if (errorTeks != null) _TeksError(errorTeks!),
        ],
      ),
    );
  }
}

// =============================================================================
// SEKSI 2: DETAIL KUNJUNGAN (tanggal + kehamilan) — grid 2 kolom
// =============================================================================

class _SeksiDetail extends StatelessWidget {
  final DateTime tanggal;
  final VoidCallback saatPilihTanggal;
  final String? errorTanggal;
  final bool pasienTerpilih;
  final bool sedangMemuatKehamilan;
  final List<_OpsiKehamilan> kehamilan;
  final String? kehamilanId;
  final String? errorKehamilan;
  final ValueChanged<String?> saatGantiKehamilan;
  final VoidCallback saatTambahKehamilan;

  const _SeksiDetail({
    required this.tanggal,
    required this.saatPilihTanggal,
    required this.errorTanggal,
    required this.pasienTerpilih,
    required this.sedangMemuatKehamilan,
    required this.kehamilan,
    required this.kehamilanId,
    required this.errorKehamilan,
    required this.saatGantiKehamilan,
    required this.saatTambahKehamilan,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget kolomTanggal = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          borderRadius: AppRadius.lgAll,
          onTap: saatPilihTanggal,
          child: InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Tanggal kunjungan',
              prefixIcon: Icon(Icons.calendar_today_outlined),
              suffixIcon: Icon(Icons.arrow_drop_down),
            ),
            child: Text(_formatTanggalPanjang(tanggal)),
          ),
        ),
        if (errorTanggal != null) _TeksError(errorTanggal!),
      ],
    );

    Widget kolomKehamilan;
    if (!pasienTerpilih) {
      kolomKehamilan = const InputDecorator(
        decoration: InputDecoration(
          labelText: 'Kehamilan terkait',
          prefixIcon: Icon(Icons.pregnant_woman_outlined),
          helperText: 'Pilih pasien dulu untuk melihat kehamilannya.',
          enabled: false,
        ),
        child: Text('-'),
      );
    } else if (sedangMemuatKehamilan) {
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
          TextButton.icon(
            onPressed: saatTambahKehamilan,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Catat kehamilan baru'),
          ),
        ],
      );
    } else {
      kolomKehamilan = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String?>(
            // ignore: deprecated_member_use
            value: kehamilanId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Kehamilan terkait',
              prefixIcon: Icon(Icons.pregnant_woman_outlined),
              helperText: 'Kosongkan bila bukan pemeriksaan kehamilan.',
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
            onChanged: saatGantiKehamilan,
          ),
          if (errorKehamilan != null) _TeksError(errorKehamilan!),
        ],
      );
    }

    return _Seksi(
      nomor: 2,
      judul: 'Detail kunjungan',
      deskripsi: 'Tanggal bawaan adalah hari ini.',
      wajib: true,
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
// SEKSI 3: LAYANAN (pilih banyak)
// =============================================================================

class _SeksiLayanan extends StatelessWidget {
  final List<_OpsiLayanan> layanan;
  final Set<String> dipilih;
  final TextEditingController kontrolCari;
  final bool sedangMemuat;
  final bool gagalMuat;
  final String? errorTeks;
  final ValueChanged<String> saatCari;
  final void Function(String id, bool pilih) saatUbah;
  final VoidCallback saatMuatUlang;

  const _SeksiLayanan({
    required this.layanan,
    required this.dipilih,
    required this.kontrolCari,
    required this.sedangMemuat,
    required this.gagalMuat,
    required this.errorTeks,
    required this.saatCari,
    required this.saatUbah,
    required this.saatMuatUlang,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    Widget isi;

    if (sedangMemuat) {
      isi = const _SkeletonLayanan();
    } else if (gagalMuat) {
      isi = Column(
        children: [
          const Icon(Icons.cloud_off_outlined, size: 32),
          const SizedBox(height: AppSpacing.s2),
          const Text('Daftar layanan gagal dimuat.'),
          const SizedBox(height: AppSpacing.s2),
          OutlinedButton.icon(
            onPressed: saatMuatUlang,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Coba lagi'),
          ),
        ],
      );
    } else if (layanan.isEmpty) {
      isi = const Padding(
        padding: EdgeInsets.all(AppSpacing.s4),
        child: Center(child: Text('Belum ada layanan aktif.')),
      );
    } else {
      final String kata = kontrolCari.text.trim().toLowerCase();
      final List<_OpsiLayanan> tampil = kata.isEmpty
          ? layanan
          : layanan.where((l) => l.nama.toLowerCase().contains(kata)).toList();

      isi = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (layanan.length > 6) ...[
            TextField(
              controller: kontrolCari,
              onChanged: saatCari,
              decoration: const InputDecoration(
                labelText: 'Cari layanan',
                prefixIcon: Icon(Icons.search),
              ),
            ),
            const SizedBox(height: AppSpacing.s3),
          ],
          if (tampil.isEmpty)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.s4),
              child: Center(child: Text('Layanan tidak ditemukan.')),
            )
          else
            LayoutBuilder(
              builder: (context, c) {
                final int kolom = c.maxWidth >= 700 ? 2 : 1;
                final double lebar =
                    (c.maxWidth - (kolom - 1) * AppSpacing.s3) / kolom;

                return Wrap(
                  spacing: AppSpacing.s3,
                  runSpacing: AppSpacing.s2,
                  children: [
                    for (final l in tampil)
                      SizedBox(
                        width: lebar,
                        child: _KartuLayanan(
                          layanan: l,
                          terpilih: dipilih.contains(l.id),
                          saatUbah: (v) => saatUbah(l.id, v),
                        ),
                      ),
                  ],
                );
              },
            ),
        ],
      );
    }

    return _Seksi(
      nomor: 3,
      judul: 'Layanan',
      deskripsi:
          'Tarif disalin saat disimpan. Layanan juga bisa ditambah nanti dari halaman detail.',
      isi: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          isi,
          if (errorTeks != null) _TeksError(errorTeks!),
          if (dipilih.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s3),
              child: Text(
                '${dipilih.length} layanan dipilih',
                style: tema.textTheme.bodySmall
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
        ],
      ),
    );
  }
}

class _KartuLayanan extends StatelessWidget {
  final _OpsiLayanan layanan;
  final bool terpilih;
  final ValueChanged<bool> saatUbah;

  const _KartuLayanan({
    required this.layanan,
    required this.terpilih,
    required this.saatUbah,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: terpilih
            ? tema.colorScheme.primaryContainer.withValues(alpha: 0.4)
            : null,
        borderRadius: AppRadius.lgAll,
        border: Border.all(
          color: terpilih
              ? tema.colorScheme.primary
              : tema.colorScheme.outlineVariant,
          width: terpilih ? 1.5 : 1,
        ),
      ),
      // CheckboxListTile = target sentuh >= 48 dp + semantics bawaan.
      child: CheckboxListTile(
        value: terpilih,
        onChanged: (v) => saatUbah(v ?? false),
        controlAffinity: ListTileControlAffinity.leading,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.lgAll),
        title: Text(layanan.nama, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(_rupiah(layanan.tarif)),
      ),
    );
  }
}

class _SkeletonLayanan extends StatefulWidget {
  const _SkeletonLayanan();

  @override
  State<_SkeletonLayanan> createState() => _SkeletonLayananState();
}

class _SkeletonLayananState extends State<_SkeletonLayanan>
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
        for (int i = 0; i < 3; i++)
          Container(
            height: 56,
            margin: const EdgeInsets.only(bottom: AppSpacing.s2),
            decoration: BoxDecoration(color: warna, borderRadius: AppRadius.lgAll),
          ),
      ],
    );

    return Semantics(
      label: 'Memuat daftar layanan',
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
// KARTU RINGKASAN
// =============================================================================

class _KartuRingkasan extends StatelessWidget {
  final _OpsiPasien? pasien;
  final DateTime tanggal;
  final int jumlahLayanan;
  final double total;
  final bool adaKehamilan;

  const _KartuRingkasan({
    required this.pasien,
    required this.tanggal,
    required this.jumlahLayanan,
    required this.total,
    required this.adaKehamilan,
  });

  Widget _baris(BuildContext context, IconData ikon, String label, String nilai) {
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

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      container: true,
      label: 'Ringkasan pendaftaran kunjungan',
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
            _baris(context, Icons.person_outline, 'Pasien',
                pasien?.nama ?? 'Belum dipilih'),
            _baris(context, Icons.event_outlined, 'Tanggal',
                _formatTanggalPanjang(tanggal)),
            _baris(context, Icons.pregnant_woman_outlined, 'Kehamilan',
                adaKehamilan ? 'Terkait' : 'Tidak terkait'),
            _baris(context, Icons.playlist_add_check_outlined, 'Layanan',
                '$jumlahLayanan dipilih'),
            const Divider(),
            const SizedBox(height: AppSpacing.s2),
            Text('Estimasi biaya', style: tema.textTheme.bodySmall),
            Text(
              _rupiah(total),
              style: tema.textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.s3),
            Container(
              padding: const EdgeInsets.all(AppSpacing.s3),
              decoration: BoxDecoration(
                color: const Color(0xFFE0F2FE),
                borderRadius: AppRadius.lgAll,
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, size: 18, color: Color(0xFF075985)),
                  SizedBox(width: AppSpacing.s2),
                  Expanded(
                    child: Text(
                      'Nomor antrian dan status "Menunggu" dibuat otomatis '
                      'setelah disimpan.',
                      style: TextStyle(color: Color(0xFF075985), fontSize: 13),
                    ),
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
// BAR AKSI (Batal / Simpan) — kanan bawah
// =============================================================================

class _BarAksi extends StatelessWidget {
  final String? pesanError;
  final bool sedangSimpan;
  final VoidCallback saatSimpan;
  final VoidCallback saatBatal;

  const _BarAksi({
    required this.pesanError,
    required this.sedangSimpan,
    required this.saatSimpan,
    required this.saatBatal,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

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
      label: Text(sedangSimpan ? 'Menyimpan...' : 'Simpan Kunjungan'),
    );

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
          if (context.isMobile)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [simpan, const SizedBox(height: AppSpacing.s2), batal],
            )
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [batal, const SizedBox(width: AppSpacing.s3), simpan],
            ),
        ],
      ),
    );
  }
}