import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/layanan_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/layanan_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// KONTRAK DENGAN VIEW MODEL & MODEL
// =============================================================================
// Halaman ini mengharapkan:
//
//   LayananModel      : int id, String namaLayanan, double tarif, bool aktif
//
//   LayananViewModel  : extends BaseViewModel
//     LayananModel? detail
//     Future<void> muatDetail(int id)                 // dibungkus jalankan()
//     Future<bool> setAktif(int id, bool aktif)       // dibungkus kirim()
//     Future<bool> hapus(int id)                      // dibungkus kirim()
//
// Error 404 -> vm.error.tidakDitemukan, 409 -> vm.error.konflik.
// Bila nama anggota berbeda, ubah di "PEMETAAN DATA" dan di State di bawah.
// =============================================================================

// =============================================================================
// PEMETAAN DATA
// =============================================================================

int _idDari(LayananModel l) => l.id;
String _namaDari(LayananModel l) => l.namaLayanan;
double _tarifDari(LayananModel l) => l.tarif.toDouble();
bool _aktifDari(LayananModel l) => l.aktif;

// =============================================================================
// FUNGSI BANTU
// =============================================================================

/// 1500000 -> "Rp 1.500.000"
String _rupiah(double nilai) {
  final bool adaDesimal = nilai != nilai.truncateToDouble();
  final String teks = nilai.toStringAsFixed(adaDesimal ? 2 : 0);
  final List<String> bagian = teks.split('.');
  final String bulat = bagian[0];

  final StringBuffer hasil = StringBuffer();
  for (int i = 0; i < bulat.length; i++) {
    final int sisa = bulat.length - i;
    hasil.write(bulat[i]);
    if (sisa > 1 && sisa % 3 == 1) {
      hasil.write('.');
    }
  }

  final String belakang = adaDesimal ? ',${bagian[1]}' : '';
  return 'Rp $hasil$belakang';
}

class _Pastel {
  final Color latar;
  final Color ikon;
  const _Pastel(this.latar, this.ikon);

  static const biru = _Pastel(Color(0xFFE0F2FE), Color(0xFF0284C7));
  static const hijau = _Pastel(Color(0xFFD1FAE5), Color(0xFF059669));
  static const merah = _Pastel(Color(0xFFFEE2E2), Color(0xFFDC2626));
  static const kuning = _Pastel(Color(0xFFFEF3C7), Color(0xFFD97706));
}

// =============================================================================
// HALAMAN
// =============================================================================

/// Halaman detail layanan (Admin). [id] dari path /admin/layanan/:id.
class AdminLayananShow extends StatelessWidget {
  final String id;

  const AdminLayananShow({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    final int? idAngka = int.tryParse(id);

    return ChangeNotifierProvider<LayananViewModel>(
      create: (_) {
        final vm = LayananViewModel();
        if (idAngka != null) {
          vm.muatDetail(idAngka);
        }
        return vm;
      },
      child: _HalamanDetail(idAngka: idAngka),
    );
  }
}

class _HalamanDetail extends StatefulWidget {
  final int? idAngka;

  const _HalamanDetail({required this.idAngka});

  @override
  State<_HalamanDetail> createState() => _HalamanDetailState();
}

class _HalamanDetailState extends State<_HalamanDetail> {
  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _muat() async {
    final int? id = widget.idAngka;
    if (id == null) {
      return;
    }
    await context.read<LayananViewModel>().muatDetail(id);
  }

  void _kembaliKeDaftar() => context.go(AppRoutes.adminLayanan);

  void _keHalamanUbah(LayananModel l) =>
      context.go(AppRoutes.toAdminLayananEdit('${_idDari(l)}'));

  Future<void> _ubahStatus(LayananModel l) async {
    final vm = context.read<LayananViewModel>();
    final String nama = _namaDari(l);
    final bool aktifBaru = !_aktifDari(l);

    // Menonaktifkan perlu konfirmasi karena memengaruhi pilihan kunjungan baru.
    if (!aktifBaru) {
      final bool yakin = await Notifier.konfirmasi(
        context,
        judul: 'Nonaktifkan layanan?',
        pesan: '"$nama" tidak akan muncul di pilihan kunjungan baru. '
            'Data kunjungan yang sudah ada tidak berubah.',
        teksYa: 'Nonaktifkan',
        warnaYa: AppColors.warning,
      );
      if (!yakin || !mounted) {
        return;
      }
    }

    final bool berhasil = await vm.setAktif(_idDari(l), aktifBaru);
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(
        context,
        aktifBaru ? '"$nama" diaktifkan.' : '"$nama" dinonaktifkan.',
      );
      await _muat();
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Status gagal diubah.');
      vm.bersihkanError();
    }
  }

  Future<void> _hapus(LayananModel l) async {
    final vm = context.read<LayananViewModel>();
    final String nama = _namaDari(l);

    final bool yakin = await Notifier.konfirmasiHapus(context, nama: nama);
    if (!yakin || !mounted) {
      return;
    }

    final bool berhasil = await vm.hapus(_idDari(l));
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Layanan "$nama" dihapus.');
      _kembaliKeDaftar();
    } else if (vm.error?.konflik == true) {
      Notifier.peringatan(
        context,
        '"$nama" sudah dipakai pada data kunjungan sehingga tidak bisa dihapus. '
        'Nonaktifkan saja agar tidak muncul di pilihan layanan baru.',
      );
      vm.bersihkanError();
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Layanan gagal dihapus.');
      vm.bersihkanError();
    }
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<LayananViewModel>();
    final LayananModel? layanan = vm.detail;

    // ---- Belum ada data: memuat / tidak ditemukan / gagal
    if (layanan == null) {
      return _KeadaanAwal(
        vm: vm,
        idValid: widget.idAngka != null,
        onKembali: _kembaliKeDaftar,
        onCobaLagi: _muat,
      );
    }

    // ---- Data siap
    return RefreshIndicator(
      onRefresh: _muat,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Kepala(
                sibuk: vm.sibuk,
                onKembali: _kembaliKeDaftar,
                onUbah: () => _keHalamanUbah(layanan),
              ),
              // Muat ulang saat data lama masih tampil -> garis progres tipis.
              SizedBox(
                height: 3,
                child: vm.sedangMemuat
                    ? LinearProgressIndicator(borderRadius: AppRadius.smAll)
                    : null,
              ),
              const SizedBox(height: AppSpacing.s3),
              _KartuProfil(layanan: layanan),
              const SizedBox(height: AppSpacing.s6),
              _GridRincian(layanan: layanan),
              const SizedBox(height: AppSpacing.s6),
              _KartuStatus(
                layanan: layanan,
                sibuk: vm.sibuk,
                menyimpan: vm.sedangMenyimpan,
                onUbahStatus: () => _ubahStatus(layanan),
              ),
              const SizedBox(height: AppSpacing.s4),
              _KartuHapus(
                sibuk: vm.sibuk,
                onHapus: () => _hapus(layanan),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// KEPALA HALAMAN
// =============================================================================

class _Kepala extends StatelessWidget {
  final bool sibuk;
  final VoidCallback onKembali;
  final VoidCallback onUbah;

  const _Kepala({
    required this.sibuk,
    required this.onKembali,
    required this.onUbah,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget judul = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Detail Layanan', style: tema.textTheme.headlineMedium),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Ringkasan data, status, dan tarif layanan.',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    final Widget tombolUbah = FilledButton.icon(
      onPressed: sibuk ? null : onUbah,
      icon: const Icon(Icons.edit_outlined),
      label: const Text('Ubah Layanan'),
    );

    final Widget kembali = Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: onKembali,
        icon: const Icon(Icons.arrow_back),
        label: const Text('Kembali ke Daftar'),
      ),
    );

    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          kembali,
          const SizedBox(height: AppSpacing.s2),
          judul,
          const SizedBox(height: AppSpacing.s4),
          tombolUbah,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        kembali,
        const SizedBox(height: AppSpacing.s2),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: judul),
            const SizedBox(width: AppSpacing.s4),
            tombolUbah,
          ],
        ),
      ],
    );
  }
}

// =============================================================================
// KARTU PROFIL (header ringkasan: nama + status + tarif)
// =============================================================================

class _KartuProfil extends StatelessWidget {
  final LayananModel layanan;
  const _KartuProfil({required this.layanan});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget identitas = Row(
      children: [
        CircleAvatar(
          radius: 28,
          backgroundColor: tema.colorScheme.primaryContainer,
          foregroundColor: tema.colorScheme.onPrimaryContainer,
          child: const Icon(Icons.medical_services_outlined, size: 28),
        ),
        const SizedBox(width: AppSpacing.s4),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _namaDari(layanan),
                style: tema.textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.s2),
              _LencanaStatus(aktif: _aktifDari(layanan)),
            ],
          ),
        ),
      ],
    );

    final double tarif = _tarifDari(layanan);
    final Widget tarifBesar = Column(
      crossAxisAlignment:
          context.isMobile ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      children: [
        Text('Tarif', style: tema.textTheme.bodySmall),
        const SizedBox(height: 2),
        tarif <= 0
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.warning_amber_rounded,
                      size: 22, color: Color(0xFFB45309)),
                  const SizedBox(width: AppSpacing.s1),
                  Text(
                    'Belum diatur',
                    style: tema.textTheme.titleLarge
                        ?.copyWith(color: const Color(0xFFB45309)),
                  ),
                ],
              )
            : Text(
                _rupiah(tarif),
                style: tema.textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
      ],
    );

    return Container(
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
              children: [
                identitas,
                const SizedBox(height: AppSpacing.s4),
                const Divider(),
                const SizedBox(height: AppSpacing.s4),
                tarifBesar,
              ],
            )
          : Row(
              children: [
                Expanded(child: identitas),
                const SizedBox(width: AppSpacing.s6),
                tarifBesar,
              ],
            ),
    );
  }
}

// =============================================================================
// GRID RINCIAN (3 kolom lebar / 2 / 1)
// =============================================================================

class _GridRincian extends StatelessWidget {
  final LayananModel layanan;
  const _GridRincian({required this.layanan});

  @override
  Widget build(BuildContext context) {
    final bool aktif = _aktifDari(layanan);
    final double tarif = _tarifDari(layanan);

    final List<_DataRincian> data = [
      _DataRincian(
        label: 'ID Layanan',
        nilai: '#${_idDari(layanan)}',
        ikon: Icons.tag,
        warna: _Pastel.biru,
      ),
      _DataRincian(
        label: 'Tarif per Kunjungan',
        nilai: tarif <= 0 ? 'Belum diatur' : _rupiah(tarif),
        ikon: Icons.payments_outlined,
        warna: tarif <= 0 ? _Pastel.kuning : _Pastel.hijau,
      ),
      _DataRincian(
        label: 'Status',
        nilai: aktif ? 'Aktif' : 'Nonaktif',
        ikon: aktif ? Icons.check_circle_outline : Icons.cancel_outlined,
        warna: aktif ? _Pastel.hijau : _Pastel.merah,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final double w = constraints.maxWidth;
        final int kolom = w >= 900 ? 3 : (w >= 560 ? 2 : 1);
        const double jarak = AppSpacing.s4;
        final double lebar = (w - jarak * (kolom - 1)) / kolom;

        return Wrap(
          spacing: jarak,
          runSpacing: jarak,
          children: [
            for (final d in data)
              SizedBox(width: lebar, child: _KartuRincian(data: d)),
          ],
        );
      },
    );
  }
}

class _DataRincian {
  final String label;
  final String nilai;
  final IconData ikon;
  final _Pastel warna;
  const _DataRincian({
    required this.label,
    required this.nilai,
    required this.ikon,
    required this.warna,
  });
}

class _KartuRincian extends StatelessWidget {
  final _DataRincian data;
  const _KartuRincian({required this.data});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      container: true,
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
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: data.warna.latar,
                borderRadius: AppRadius.lgAll,
              ),
              child: Icon(data.ikon, color: data.warna.ikon, size: 24),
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
                  const SizedBox(height: 2),
                  Text(
                    data.nilai,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.titleMedium,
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
// KARTU PENGATURAN STATUS
// =============================================================================

class _KartuStatus extends StatelessWidget {
  final LayananModel layanan;
  final bool sibuk;
  final bool menyimpan;
  final VoidCallback onUbahStatus;

  const _KartuStatus({
    required this.layanan,
    required this.sibuk,
    required this.menyimpan,
    required this.onUbahStatus,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool aktif = _aktifDari(layanan);

    final Widget teks = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Status layanan', style: tema.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.s1),
        Text(
          aktif
              ? 'Layanan ini aktif dan muncul di pilihan saat mendaftarkan kunjungan. '
                  'Nonaktifkan bila sementara tidak dilayani; data lama tetap aman.'
              : 'Layanan ini nonaktif dan tidak muncul di pilihan kunjungan baru. '
                  'Aktifkan kembali agar bisa dipilih.',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    final Widget tombol = OutlinedButton.icon(
      onPressed: sibuk ? null : onUbahStatus,
      icon: menyimpan
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(aktif ? Icons.toggle_off_outlined : Icons.toggle_on_outlined),
      label: Text(aktif ? 'Nonaktifkan' : 'Aktifkan'),
    );

    return _BingkaiKartu(
      child: context.isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [teks, const SizedBox(height: AppSpacing.s4), tombol],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: teks),
                const SizedBox(width: AppSpacing.s6),
                tombol,
              ],
            ),
    );
  }
}

// =============================================================================
// KARTU HAPUS (aksi berisiko dipisah dari aksi biasa)
// =============================================================================

class _KartuHapus extends StatelessWidget {
  final bool sibuk;
  final VoidCallback onHapus;

  const _KartuHapus({required this.sibuk, required this.onHapus});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget teks = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Hapus layanan', style: tema.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Penghapusan tidak bisa dibatalkan. Layanan yang sudah pernah dipakai '
          'pada kunjungan tidak dapat dihapus; nonaktifkan saja.',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    final Widget tombol = OutlinedButton.icon(
      onPressed: sibuk ? null : onHapus,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.danger,
        side: const BorderSide(color: AppColors.danger),
      ),
      icon: const Icon(Icons.delete_outline),
      label: const Text('Hapus Layanan'),
    );

    return _BingkaiKartu(
      child: context.isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [teks, const SizedBox(height: AppSpacing.s4), tombol],
            )
          : Row(
              children: [
                Expanded(child: teks),
                const SizedBox(width: AppSpacing.s6),
                tombol,
              ],
            ),
    );
  }
}

class _BingkaiKartu extends StatelessWidget {
  final Widget child;
  const _BingkaiKartu({required this.child});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s6),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      child: child,
    );
  }
}

// =============================================================================
// LENCANA STATUS (warna + ikon + teks)
// =============================================================================

class _LencanaStatus extends StatelessWidget {
  final bool aktif;
  const _LencanaStatus({required this.aktif});

  @override
  Widget build(BuildContext context) {
    final Color latar =
        aktif ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2);
    final Color isi =
        aktif ? const Color(0xFF166534) : const Color(0xFF991B1B);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s3,
        vertical: AppSpacing.s1,
      ),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(aktif ? Icons.check_circle : Icons.cancel, size: 14, color: isi),
          const SizedBox(width: AppSpacing.s1),
          Text(
            aktif ? 'Aktif' : 'Nonaktif',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isi,
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// KEADAAN SEBELUM DATA SIAP (memuat / tidak ditemukan / gagal)
// =============================================================================

class _KeadaanAwal extends StatelessWidget {
  final LayananViewModel vm;
  final bool idValid;
  final VoidCallback onKembali;
  final VoidCallback onCobaLagi;

  const _KeadaanAwal({
    required this.vm,
    required this.idValid,
    required this.onKembali,
    required this.onCobaLagi,
  });

  @override
  Widget build(BuildContext context) {
    if (!idValid || vm.error?.tidakDitemukan == true) {
      return _PesanTengah(
        ikon: Icons.search_off,
        judul: 'Layanan tidak ditemukan',
        pesan: 'Data ini mungkin sudah dihapus atau alamatnya salah.',
        teksTombol: 'Kembali ke Daftar',
        ikonTombol: Icons.arrow_back,
        onTombol: onKembali,
      );
    }

    if (vm.adaError && !vm.sedangMemuat) {
      return _PesanTengah(
        ikon: vm.error?.masalahJaringan == true
            ? Icons.wifi_off_outlined
            : Icons.error_outline,
        judul: 'Data layanan belum bisa dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        teksTombol: 'Coba Lagi',
        ikonTombol: Icons.refresh,
        onTombol: onCobaLagi,
      );
    }

    return const _Kerangka();
  }
}

class _PesanTengah extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String teksTombol;
  final IconData ikonTombol;
  final VoidCallback onTombol;

  const _PesanTengah({
    required this.ikon,
    required this.judul,
    required this.pesan,
    required this.teksTombol,
    required this.ikonTombol,
    required this.onTombol,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return SingleChildScrollView(
      child: AppContainer(
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s6,
            vertical: AppSpacing.s12,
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
                child: Icon(ikon, size: 30, color: tema.colorScheme.primary),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(judul, style: tema.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.s1),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Text(
                  pesan,
                  textAlign: TextAlign.center,
                  style: tema.textTheme.bodyMedium
                      ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                ),
              ),
              const SizedBox(height: AppSpacing.s6),
              FilledButton.icon(
                onPressed: onTombol,
                icon: Icon(ikonTombol),
                label: Text(teksTombol),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kerangka (skeleton) yang meniru susunan halaman detail.
class _Kerangka extends StatefulWidget {
  const _Kerangka();

  @override
  State<_Kerangka> createState() => _KerangkaState();
}

class _KerangkaState extends State<_Kerangka>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _anim.stop();
    } else if (!_anim.isAnimating) {
      _anim.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Widget _blok(Color warna, {double? lebar, required double tinggi}) {
    return Container(
      width: lebar,
      height: tinggi,
      decoration: BoxDecoration(color: warna, borderRadius: AppRadius.lgAll),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Color warna = Theme.of(context).colorScheme.surfaceContainerHighest;

    return Semantics(
      label: 'Memuat detail layanan',
      liveRegion: true,
      child: ExcludeSemantics(
        child: SingleChildScrollView(
          child: AppContainer(
            child: FadeTransition(
              opacity: Tween<double>(begin: 0.45, end: 1).animate(_anim),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _blok(warna, lebar: 140, tinggi: 20),
                  const SizedBox(height: AppSpacing.s4),
                  _blok(warna, lebar: 220, tinggi: 28),
                  const SizedBox(height: AppSpacing.s6),
                  _blok(warna, tinggi: 104),
                  const SizedBox(height: AppSpacing.s6),
                  Row(
                    children: [
                      Expanded(child: _blok(warna, tinggi: 76)),
                      const SizedBox(width: AppSpacing.s4),
                      Expanded(child: _blok(warna, tinggi: 76)),
                      const SizedBox(width: AppSpacing.s4),
                      Expanded(child: _blok(warna, tinggi: 76)),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s6),
                  _blok(warna, tinggi: 96),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}