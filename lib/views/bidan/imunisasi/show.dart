import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/pemberian_imunisasi_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/bidan/imunisasi_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman Detail Pemberian Imunisasi (peran Bidan).
///
/// Route : AppRoutes.bidanImunisasiShow
///         -> /bidan/imunisasi/detail?pemeriksaan_id=&jenis_imunisasi_id=
/// Dipakai oleh app_router.dart:
///   BidanImunisasiShow(pemeriksaanId: ..., jenisImunisasiId: ...)
///
/// Mengikuti CRUD_DESIGN.md bagian 4.B (Halaman Detail):
///   1. Header (tombol kembali + judul di kiri, aksi Ubah & Hapus di kanan)
///   2. Kartu ringkasan profil (ikon, nama imunisasi, lencana dosis)
///   3. Grid informasi 3 kolom (Pasien, Pemeriksaan, Jenis Imunisasi)
///   4. Grid rincian 3 kolom (Dosis, Harga, Tanggal)
///   Seluruhnya full-width; menumpuk di layar sempit.
///
/// Kontrak dari BidanImunisasiViewModel yang dipakai halaman ini:
///   detail                                   : PemberianImunisasiModel?
///   muatDetail({required String pemeriksaanId,
///               required String jenisImunisasiId})   : Future<void>
///   hapus(PemberianImunisasiModel item)      : Future<bool>
///   + dari BaseViewModel: sedangMemuat, sedangMenyimpan, adaError,
///     pesanError, error
///
/// Field model yang dibaca: pemeriksaanId, jenisImunisasiId, namaPasien,
///   namaImunisasi, dosisKe, harga, tanggal (DateTime?)
class BidanImunisasiShow extends StatelessWidget {
  final String pemeriksaanId;
  final String jenisImunisasiId;

  const BidanImunisasiShow({
    super.key,
    required this.pemeriksaanId,
    required this.jenisImunisasiId,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<BidanImunisasiViewModel>(
      create: (_) => BidanImunisasiViewModel(),
      child: _IsiDetail(
        pemeriksaanId: pemeriksaanId,
        jenisImunisasiId: jenisImunisasiId,
      ),
    );
  }
}

// =============================================================================
// WARNA PASTEL (sesuai CRUD_DESIGN.md bagian 3.B)
// =============================================================================
class _Pastel {
  _Pastel._();

  static const Color skyBg = Color(0xFFE0F2FE); // sky-100
  static const Color skyIkon = Color(0xFF0284C7); // sky-600
  static const Color skyTeks = Color(0xFF075985); // sky-800

  static const Color emeraldBg = Color(0xFFD1FAE5); // emerald-100
  static const Color emeraldIkon = Color(0xFF059669); // emerald-600

  static const Color amberBg = Color(0xFFFEF3C7); // amber-100
  static const Color amberIkon = Color(0xFFD97706); // amber-600

  static const Color pinkBg = Color(0xFFFCE7F3); // pink-100
  static const Color pinkIkon = Color(0xFFDB2777); // pink-600
}

// =============================================================================
// FUNGSI BANTU FORMAT
// =============================================================================

/// 150000 -> "Rp 150.000"  (0 -> "Gratis" ditangani di pemanggil)
String _rupiah(num nilai) {
  final int bulat = nilai.round();
  final String angka = bulat.abs().toString();

  String hasil = '';
  int hitung = 0;
  for (int i = angka.length - 1; i >= 0; i--) {
    hasil = angka[i] + hasil;
    hitung++;
    if (hitung % 3 == 0 && i != 0) {
      hasil = '.$hasil';
    }
  }
  return 'Rp ${bulat < 0 ? '-' : ''}$hasil';
}

const List<String> _namaBulan = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

/// DateTime -> "5 November 2026" (tanda "-" jika kosong)
String _tanggal(DateTime? t) {
  if (t == null) {
    return '-';
  }
  return '${t.day} ${_namaBulan[t.month - 1]} ${t.year}';
}

// =============================================================================
// ISI HALAMAN
// =============================================================================
class _IsiDetail extends StatefulWidget {
  final String pemeriksaanId;
  final String jenisImunisasiId;

  const _IsiDetail({
    required this.pemeriksaanId,
    required this.jenisImunisasiId,
  });

  @override
  State<_IsiDetail> createState() => _IsiDetailState();
}

class _IsiDetailState extends State<_IsiDetail> {
  /// true jika id di URL kosong (halaman dibuka tanpa query lengkap).
  bool _parameterSalah = false;

  @override
  void initState() {
    super.initState();
    // Tunggu frame pertama selesai agar notifyListeners tidak terpanggil saat build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _muat();
      }
    });
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _muat() async {
    if (widget.pemeriksaanId.isEmpty || widget.jenisImunisasiId.isEmpty) {
      setState(() => _parameterSalah = true);
      return;
    }

    await context.read<BidanImunisasiViewModel>().muatDetail(
          pemeriksaanId: widget.pemeriksaanId,
          jenisImunisasiId: widget.jenisImunisasiId,
        );
  }

  void _kembaliKeDaftar() {
    context.go(AppRoutes.toBidanImunisasi());
  }

  void _ubah() {
    context.go(AppRoutes.toBidanImunisasiEdit(
      widget.pemeriksaanId,
      widget.jenisImunisasiId,
    ));
  }

  Future<void> _hapus(PemberianImunisasiModel item) async {
    final bool yakin = await Notifier.konfirmasiHapus(
      context,
      nama: '${item.namaImunisasi} - ${item.namaPasien}',
    );
    if (!yakin || !mounted) {
      return;
    }

    final vm = context.read<BidanImunisasiViewModel>();
    final bool berhasil = await vm.hapus(item);
    if (!mounted) {
      return;
    }

    if (!berhasil) {
      Notifier.gagal(context, vm.pesanError ?? 'Data imunisasi gagal dihapus.');
      return;
    }

    Notifier.sukses(context, 'Data imunisasi berhasil dihapus.');
    _kembaliKeDaftar();
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<BidanImunisasiViewModel>();
    final data = vm.detail;
    final bool menghapus = vm.sedangMenyimpan;

    Widget isi;
    if (_parameterSalah) {
      isi = _KeadaanKosong(
        ikon: Icons.link_off,
        judul: 'Alamat halaman tidak lengkap',
        pesan: 'Data yang akan ditampilkan tidak diketahui. Buka lewat daftar imunisasi.',
        teksTombol: 'Ke Daftar Imunisasi',
        onTombol: _kembaliKeDaftar,
      );
    } else if (data == null && vm.adaError && !vm.sedangMemuat) {
      final bool tidakAda = vm.error?.tidakDitemukan ?? false;
      isi = _KeadaanKosong(
        ikon: tidakAda ? Icons.search_off : Icons.cloud_off_outlined,
        judul: tidakAda ? 'Data tidak ditemukan' : 'Data gagal dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        teksTombol: tidakAda ? 'Ke Daftar Imunisasi' : 'Coba Lagi',
        onTombol: tidakAda ? _kembaliKeDaftar : _muat,
      );
    } else if (data == null) {
      // Memuat, atau frame pertama sebelum pemuatan dimulai.
      isi = const _SkeletonDetail();
    } else {
      isi = _IsiData(data: data);
    }

    return RefreshIndicator(
      onRefresh: _muat,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: SizedBox(
            width: double.infinity, // full width (CRUD_DESIGN bagian 1)
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Header(
                  onKembali: menghapus ? null : _kembaliKeDaftar,
                  // Aksi hanya muncul setelah data ada.
                  onUbah: (data == null || menghapus) ? null : _ubah,
                  onHapus:
                      (data == null || menghapus) ? null : () => _hapus(data),
                  menghapus: menghapus,
                  tampilAksi: data != null,
                ),
                const SizedBox(height: AppSpacing.s6),
                isi,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// 1. HEADER
// =============================================================================
class _Header extends StatelessWidget {
  final VoidCallback? onKembali;
  final VoidCallback? onUbah;
  final VoidCallback? onHapus;
  final bool menghapus;
  final bool tampilAksi;

  const _Header({
    required this.onKembali,
    required this.onUbah,
    required this.onHapus,
    required this.menghapus,
    required this.tampilAksi,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget judul = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton.outlined(
          tooltip: 'Kembali ke daftar imunisasi',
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
                child: Text('Detail Imunisasi', style: tema.textTheme.headlineMedium),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Rincian pemberian imunisasi pada satu pemeriksaan pasien.',
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );

    if (!tampilAksi) {
      return judul;
    }

    final Widget tombolUbah = FilledButton.icon(
      onPressed: onUbah,
      icon: const Icon(Icons.edit_outlined),
      label: const Text('Ubah'),
    );

    final Widget tombolHapus = OutlinedButton.icon(
      onPressed: onHapus,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.danger,
        side: BorderSide(
          color: onHapus == null
              ? tema.colorScheme.outlineVariant
              : AppColors.danger,
        ),
      ),
      icon: menghapus
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.delete_outline),
      label: Text(menghapus ? 'Menghapus...' : 'Hapus'),
    );

    // Layar sempit: judul di atas, tombol selebar layar agar mudah ditekan.
    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          judul,
          const SizedBox(height: AppSpacing.s4),
          tombolUbah,
          const SizedBox(height: AppSpacing.s2),
          tombolHapus,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: judul),
        const SizedBox(width: AppSpacing.s4),
        tombolHapus,
        const SizedBox(width: AppSpacing.s3),
        tombolUbah,
      ],
    );
  }
}

// =============================================================================
// 2-4. ISI DATA
// =============================================================================
class _IsiData extends StatelessWidget {
  final PemberianImunisasiModel data;

  const _IsiData({required this.data});

  @override
  Widget build(BuildContext context) {
    final String harga = data.harga.round() == 0 ? 'Gratis' : _rupiah(data.harga);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _KartuRingkasan(data: data),
        const SizedBox(height: AppSpacing.s6),
        _KartuBagian(
          judul: 'Informasi Imunisasi',
          keterangan: 'Siapa yang diimunisasi dan pada pemeriksaan yang mana.',
          anak: _Grid3(
            a: _ItemInfo(
              label: 'Pasien',
              nilai: data.namaPasien,
              ikon: Icons.person_outline,
              warnaLatar: _Pastel.skyBg,
              warnaIkon: _Pastel.skyIkon,
            ),
            b: _ItemInfo(
              label: 'Pemeriksaan',
              nilai: '#${data.pemeriksaanId}',
              ikon: Icons.monitor_heart_outlined,
              warnaLatar: _Pastel.emeraldBg,
              warnaIkon: _Pastel.emeraldIkon,
            ),
            c: _ItemInfo(
              label: 'Jenis Imunisasi',
              nilai: data.namaImunisasi,
              ikon: Icons.vaccines_outlined,
              warnaLatar: _Pastel.pinkBg,
              warnaIkon: _Pastel.pinkIkon,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s6),
        _KartuBagian(
          judul: 'Rincian Pemberian',
          keterangan: 'Urutan dosis, biaya yang dibebankan, dan waktu pemberian.',
          anak: _Grid3(
            a: _ItemInfo(
              label: 'Dosis Ke-',
              nilai: 'Dosis ke-${data.dosisKe}',
              ikon: Icons.numbers,
              warnaLatar: _Pastel.skyBg,
              warnaIkon: _Pastel.skyIkon,
            ),
            b: _ItemInfo(
              label: 'Harga',
              nilai: harga,
              ikon: Icons.payments_outlined,
              warnaLatar: _Pastel.amberBg,
              warnaIkon: _Pastel.amberIkon,
            ),
            c: _ItemInfo(
              label: 'Tanggal Pemeriksaan',
              nilai: _tanggal(data.tanggal),
              ikon: Icons.event_available_outlined,
              warnaLatar: _Pastel.emeraldBg,
              warnaIkon: _Pastel.emeraldIkon,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s4),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => context.go(
              AppRoutes.toBidanImunisasi(
                pemeriksaanId: data.pemeriksaanId.toString(),
              ),
            ),
            icon: const Icon(Icons.list_alt_outlined),
            label: const Text('Lihat imunisasi lain pada pemeriksaan ini'),
          ),
        ),
      ],
    );
  }
}

/// Kartu profil ringkas di bagian atas halaman detail.
class _KartuRingkasan extends StatelessWidget {
  final PemberianImunisasiModel data;

  const _KartuRingkasan({required this.data});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget ikon = CircleAvatar(
      radius: 32,
      backgroundColor: tema.colorScheme.primaryContainer,
      foregroundColor: tema.colorScheme.onPrimaryContainer,
      child: const Icon(Icons.vaccines_outlined, size: 32),
    );

    final Widget teks = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          data.namaImunisasi,
          style: tema.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Diberikan kepada ${data.namaPasien}',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacing.s3),
        Wrap(
          spacing: AppSpacing.s2,
          runSpacing: AppSpacing.s1,
          children: [
            _Lencana(
              teks: 'Dosis ke-${data.dosisKe}',
              latar: _Pastel.skyBg,
              tulisan: _Pastel.skyTeks,
            ),
            _Lencana(
              teks: 'Pemeriksaan #${data.pemeriksaanId}',
              latar: _Pastel.pinkBg,
              tulisan: AppColors.pink[800]!,
            ),
          ],
        ),
      ],
    );

    return Semantics(
      container: true,
      label: '${data.namaImunisasi}, ${data.namaPasien}, dosis ke-${data.dosisKe}',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.s6),
        decoration: BoxDecoration(
          color: tema.colorScheme.surface,
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: tema.colorScheme.outlineVariant),
          boxShadow: AppShadows.sm,
        ),
        child: context.isMobile
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [ikon, const SizedBox(height: AppSpacing.s4), teks],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  ikon,
                  const SizedBox(width: AppSpacing.s6),
                  Expanded(child: teks),
                ],
              ),
      ),
    );
  }
}

/// Kartu pembungkus satu bagian (judul + keterangan + isi).
class _KartuBagian extends StatelessWidget {
  final String judul;
  final String keterangan;
  final Widget anak;

  const _KartuBagian({
    required this.judul,
    required this.keterangan,
    required this.anak,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.s6),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(judul, style: tema.textTheme.titleMedium),
          ),
          const SizedBox(height: AppSpacing.s1),
          Text(keterangan, style: tema.textTheme.bodySmall),
          const SizedBox(height: AppSpacing.s4),
          anak,
        ],
      ),
    );
  }
}

/// Satu informasi: kotak ikon pastel di kiri, label kecil + nilai tebal di kanan
/// (pola sama dengan kartu KPI di CRUD_DESIGN.md bagian 3.B).
class _ItemInfo extends StatelessWidget {
  final String label;
  final String nilai;
  final IconData ikon;
  final Color warnaLatar;
  final Color warnaIkon;

  const _ItemInfo({
    required this.label,
    required this.nilai,
    required this.ikon,
    required this.warnaLatar,
    required this.warnaIkon,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    // Pembaca layar membaca satu kalimat utuh: "Pasien: Siti Aminah".
    return Semantics(
      container: true,
      label: '$label: $nilai',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.s4),
        decoration: BoxDecoration(
          color: tema.colorScheme.surfaceContainerLow,
          borderRadius: AppRadius.lgAll,
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: warnaLatar,
                borderRadius: AppRadius.lgAll,
              ),
              child: Icon(ikon, color: warnaIkon, size: 24),
            ),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    nilai,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.titleMedium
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

/// 3 kolom sama lebar di layar >= 720 px, menumpuk di layar sempit.
class _Grid3 extends StatelessWidget {
  final Widget a;
  final Widget b;
  final Widget c;

  const _Grid3({required this.a, required this.b, required this.c});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 720) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: a),
              const SizedBox(width: AppSpacing.s4),
              Expanded(child: b),
              const SizedBox(width: AppSpacing.s4),
              Expanded(child: c),
            ],
          );
        }
        return Column(
          children: [
            a,
            const SizedBox(height: AppSpacing.s3),
            b,
            const SizedBox(height: AppSpacing.s3),
            c,
          ],
        );
      },
    );
  }
}

/// Lencana (badge). Selalu berisi teks, tidak hanya warna.
class _Lencana extends StatelessWidget {
  final String teks;
  final Color latar;
  final Color tulisan;

  const _Lencana({
    required this.teks,
    required this.latar,
    required this.tulisan,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s3,
        vertical: AppSpacing.s1,
      ),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        teks,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: tulisan,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// =============================================================================
// KEADAAN KOSONG / ERROR
// =============================================================================
class _KeadaanKosong extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String teksTombol;
  final VoidCallback onTombol;

  const _KeadaanKosong({
    required this.ikon,
    required this.judul,
    required this.pesan,
    required this.teksTombol,
    required this.onTombol,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s6,
        vertical: AppSpacing.s12,
      ),
      child: Center(
        child: Semantics(
          liveRegion: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 32,
                backgroundColor: tema.colorScheme.primaryContainer,
                foregroundColor: tema.colorScheme.onPrimaryContainer,
                child: Icon(ikon, size: 32),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(judul, style: tema.textTheme.titleMedium, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.s1),
              Text(pesan, style: tema.textTheme.bodyMedium, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.s4),
              FilledButton(onPressed: onTombol, child: Text(teksTombol)),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// SKELETON LOADER: bentuknya sama dengan halaman (ringkasan + 2 bagian x 3 kolom)
// =============================================================================
class _SkeletonDetail extends StatefulWidget {
  const _SkeletonDetail();

  @override
  State<_SkeletonDetail> createState() => _SkeletonDetailState();
}

class _SkeletonDetailState extends State<_SkeletonDetail>
    with SingleTickerProviderStateMixin {
  late final AnimationController _kontrol;

  @override
  void initState() {
    super.initState();
    _kontrol = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _kontrol.dispose();
    super.dispose();
  }

  Widget _batang({double? lebar, double tinggi = 14, BorderRadius? sudut}) {
    return Container(
      width: lebar,
      height: tinggi,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: sudut ?? AppRadius.lgAll,
      ),
    );
  }

  Widget _kartu(Widget anak) {
    final tema = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.s6),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: anak,
    );
  }

  Widget _bagian() {
    return _kartu(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _batang(lebar: 160, tinggi: 18),
          const SizedBox(height: AppSpacing.s4),
          _Grid3(
            a: _batang(tinggi: 80),
            b: _batang(tinggi: 80),
            c: _batang(tinggi: 80),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Memuat data',
      child: FadeTransition(
        opacity: Tween<double>(begin: 0.4, end: 1).animate(_kontrol),
        child: Column(
          children: [
            _kartu(
              Row(
                children: [
                  _batang(
                    lebar: 64,
                    tinggi: 64,
                    sudut: BorderRadius.circular(32),
                  ),
                  const SizedBox(width: AppSpacing.s6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _batang(lebar: 200, tinggi: 20),
                        const SizedBox(height: AppSpacing.s2),
                        _batang(lebar: 260),
                        const SizedBox(height: AppSpacing.s3),
                        _batang(lebar: 120, tinggi: 24),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s6),
            _bagian(),
            const SizedBox(height: AppSpacing.s6),
            _bagian(),
          ],
        ),
      ),
    );
  }
}