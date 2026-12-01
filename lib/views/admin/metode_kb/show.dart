import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/metode_kb_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/metode_kb_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// KONTRAK DENGAN VIEW MODEL (sesuaikan nama bila berbeda)
// =============================================================================
//
// MetodeKbModel: int id, String namaMetode, double harga
//
// MetodeKbViewModel extends BaseViewModel:
//   MetodeKbModel? detail                      // data yang sedang ditampilkan
//   Future<bool> muatDetail(String id)         // pakai jalankan()
//   Future<bool> hapus(int id)                 // pakai kirim(); 409 bila masih dipakai
//
// Dari BaseViewModel dipakai: sedangMemuat, sedangMenyimpan, error, pesanError.
//
// Pola halaman mengikuti CRUD_DESIGN.md bagian 4B (header detail full-width,
// grid informasi 2 kolom).
// =============================================================================

/// Halaman detail Metode KB (peran Admin). [id] berasal dari path router.
class AdminMetodeKbShow extends StatelessWidget {
  final String id;

  const AdminMetodeKbShow({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<MetodeKbViewModel>(
      create: (_) => MetodeKbViewModel()..muatDetail(id),
      child: _IsiDetail(id: id),
    );
  }
}

/// 150000 -> "Rp 150.000"
String _rupiah(double nilai) {
  final String angka = nilai.round().toString();
  final StringBuffer hasil = StringBuffer();
  for (int i = 0; i < angka.length; i++) {
    final int sisa = angka.length - i;
    hasil.write(angka[i]);
    if (sisa > 1 && sisa % 3 == 1) {
      hasil.write('.');
    }
  }
  return 'Rp $hasil';
}

// Warna pastel (selaras dengan kartu KPI di index.dart).
const Color _emeraldBg = Color(0xFFD1FAE5);
const Color _emeraldFg = Color(0xFF047857);
const Color _amberBg = Color(0xFFFEF3C7);
const Color _amberFg = Color(0xFFB45309);

// =============================================================================
// ISI HALAMAN
// =============================================================================

class _IsiDetail extends StatelessWidget {
  final String id;

  const _IsiDetail({required this.id});

  Future<void> _hapus(BuildContext context, MetodeKbViewModel vm) async {
    final MetodeKbModel? data = vm.detail;
    if (data == null) {
      return;
    }

    final bool yakin =
        await Notifier.konfirmasiHapus(context, nama: data.namaMetode);
    if (!yakin || !context.mounted) {
      return;
    }

    final bool berhasil = await vm.hapus(data.id);
    if (!context.mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Metode KB "${data.namaMetode}" dihapus.');
      context.go(AppRoutes.adminMetodeKb);
    } else {
      // 409 = masih dipakai transaksi / pelayanan KB.
      Notifier.gagal(context, vm.pesanError ?? 'Data gagal dihapus.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<MetodeKbViewModel>(
      builder: (context, vm, _) {
        final MetodeKbModel? data = vm.detail;
        final bool memuat = data == null && vm.sedangMemuat;
        final bool gagal = data == null && !vm.sedangMemuat;

        Widget isi;
        if (memuat) {
          isi = const _SkeletonDetail();
        } else if (gagal) {
          isi = _GagalMuat(
            tidakDitemukan: vm.error?.tidakDitemukan ?? false,
            pesan: vm.pesanError ?? 'Data tidak dapat dimuat.',
            saatCobaLagi: () => vm.muatDetail(id),
            saatKembali: () => context.go(AppRoutes.adminMetodeKb),
          );
        } else {
          isi = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _KartuRingkasan(data: data!),
              const SizedBox(height: AppSpacing.s4),
              _KartuInformasi(data: data),
            ],
          );
        }

        return RefreshIndicator(
          onRefresh: () => vm.muatDetail(id),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: AppContainer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Header(
                    data: data,
                    menghapus: vm.sedangMenyimpan,
                    saatUbah: () =>
                        context.go(AppRoutes.toAdminMetodeKbEdit(id)),
                    saatHapus: () => _hapus(context, vm),
                  ),
                  const SizedBox(height: AppSpacing.s6),
                  isi,
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// =============================================================================
// HEADER (kembali, judul, aksi)
// =============================================================================

class _Header extends StatelessWidget {
  final MetodeKbModel? data;
  final bool menghapus;
  final VoidCallback saatUbah;
  final VoidCallback saatHapus;

  const _Header({
    required this.data,
    required this.menghapus,
    required this.saatUbah,
    required this.saatHapus,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool ada = data != null;

    final Widget judul = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton.outlined(
          tooltip: 'Kembali ke daftar Metode KB',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go(AppRoutes.adminMetodeKb),
        ),
        const SizedBox(width: AppSpacing.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'Detail Metode KB',
                  style: tema.textTheme.headlineMedium,
                ),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Informasi lengkap metode kontrasepsi.',
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );

    final Widget tombolUbah = FilledButton.icon(
      onPressed: (ada && !menghapus) ? saatUbah : null,
      icon: const Icon(Icons.edit_outlined),
      label: const Text('Ubah'),
    );

    final Widget tombolHapus = OutlinedButton.icon(
      onPressed: (ada && !menghapus) ? saatHapus : null,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.danger,
        side: BorderSide(
          color: (ada && !menghapus)
              ? AppColors.danger
              : tema.colorScheme.outlineVariant,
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

    // Layar sempit: aksi di bawah judul, dibagi rata selebar layar.
    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          judul,
          const SizedBox(height: AppSpacing.s4),
          Row(
            children: [
              Expanded(child: tombolUbah),
              const SizedBox(width: AppSpacing.s3),
              Expanded(child: tombolHapus),
            ],
          ),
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
// KARTU RINGKASAN (profil singkat)
// =============================================================================

class _KartuRingkasan extends StatelessWidget {
  final MetodeKbModel data;

  const _KartuRingkasan({required this.data});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      padding: EdgeInsets.all(context.isMobile ? AppSpacing.s4 : AppSpacing.s6),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: tema.colorScheme.primaryContainer,
              borderRadius: AppRadius.xlAll,
            ),
            child: Icon(
              Icons.family_restroom_outlined,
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
                  data.namaMetode,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: tema.textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.s2),
                _BadgeHarga(harga: data.harga),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// KARTU INFORMASI (grid 2 kolom)
// =============================================================================

class _KartuInformasi extends StatelessWidget {
  final MetodeKbModel data;

  const _KartuInformasi({required this.data});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool dua = !context.isMobile;
    final bool diatur = data.harga > 0;

    final List<Widget> butir = [
      _Butir(
        ikon: Icons.tag,
        label: 'ID',
        nilai: '${data.id}',
      ),
      _Butir(
        ikon: Icons.family_restroom_outlined,
        label: 'Nama Metode',
        nilai: data.namaMetode,
      ),
      _Butir(
        ikon: Icons.payments_outlined,
        label: 'Harga',
        nilai: diatur ? _rupiah(data.harga) : 'Belum diatur',
        redup: !diatur,
      ),
      _Butir(
        ikon: diatur ? Icons.check_circle_outline : Icons.error_outline,
        label: 'Status Harga',
        nilai: diatur ? 'Sudah diatur' : 'Belum diatur',
      ),
    ];

    Widget grid;
    if (dua) {
      // Dua kolom sejajar, tiap baris berisi dua butir.
      grid = Column(
        children: [
          for (int i = 0; i < butir.length; i += 2) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: butir[i]),
                const SizedBox(width: AppSpacing.s4),
                Expanded(
                  child: i + 1 < butir.length ? butir[i + 1] : const SizedBox(),
                ),
              ],
            ),
            if (i + 2 < butir.length) const SizedBox(height: AppSpacing.s5),
          ],
        ],
      );
    } else {
      grid = Column(
        children: [
          for (int i = 0; i < butir.length; i++) ...[
            butir[i],
            if (i < butir.length - 1) const SizedBox(height: AppSpacing.s4),
          ],
        ],
      );
    }

    return Container(
      padding: EdgeInsets.all(context.isMobile ? AppSpacing.s4 : AppSpacing.s6),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Informasi Metode', style: tema.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.s4),
          const Divider(),
          const SizedBox(height: AppSpacing.s4),
          grid,
        ],
      ),
    );
  }
}

/// Satu pasang label + nilai. Dibaca pembaca layar sebagai satu kesatuan.
class _Butir extends StatelessWidget {
  final IconData ikon;
  final String label;
  final String nilai;
  final bool redup;

  const _Butir({
    required this.ikon,
    required this.label,
    required this.nilai,
    this.redup = false,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      container: true,
      label: '$label: $nilai',
      child: ExcludeSemantics(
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
                  Text(
                    nilai,
                    style: tema.textTheme.titleSmall?.copyWith(
                      color: redup
                          ? tema.colorScheme.onSurfaceVariant
                          : tema.colorScheme.onSurface,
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

/// Badge status harga. Tidak hanya warna: ada ikon dan teks.
class _BadgeHarga extends StatelessWidget {
  final double harga;

  const _BadgeHarga({required this.harga});

  @override
  Widget build(BuildContext context) {
    final bool diatur = harga > 0;
    final Color latar = diatur ? _emeraldBg : _amberBg;
    final Color warna = diatur ? _emeraldFg : _amberFg;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s2,
        vertical: AppSpacing.s1,
      ),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            diatur ? Icons.check_circle : Icons.error_outline,
            size: 14,
            color: warna,
          ),
          const SizedBox(width: AppSpacing.s1),
          Text(
            diatur ? 'Harga sudah diatur' : 'Harga belum diatur',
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
// STATE MEMUAT & GAGAL MEMUAT
// =============================================================================

/// Kerangka halaman detail yang berdenyut pelan selama data diambil.
class _SkeletonDetail extends StatefulWidget {
  const _SkeletonDetail();

  @override
  State<_SkeletonDetail> createState() => _SkeletonDetailState();
}

class _SkeletonDetailState extends State<_SkeletonDetail>
    with SingleTickerProviderStateMixin {
  late final AnimationController _kontrol = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _kontrol.dispose();
    super.dispose();
  }

  Widget _kotak(Color warna, double tinggi, {double? lebar, double radius = 8}) {
    return Container(
      width: lebar,
      height: tinggi,
      decoration: BoxDecoration(
        color: warna,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final Color warna = tema.colorScheme.surfaceContainerHighest;
    final bool dua = !context.isMobile;

    BoxDecoration kartu() => BoxDecoration(
          color: tema.colorScheme.surface,
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: tema.colorScheme.outlineVariant),
        );

    final Widget butir = Row(
      children: [
        _kotak(warna, 20, lebar: 20),
        const SizedBox(width: AppSpacing.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _kotak(warna, 12, lebar: 70),
              const SizedBox(height: AppSpacing.s2),
              _kotak(warna, 16),
            ],
          ),
        ),
      ],
    );

    return Semantics(
      label: 'Memuat detail metode KB',
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.45, end: 1).animate(_kontrol),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Ringkasan
              Container(
                padding: const EdgeInsets.all(AppSpacing.s4),
                decoration: kartu(),
                child: Row(
                  children: [
                    _kotak(warna, 56, lebar: 56, radius: 12),
                    const SizedBox(width: AppSpacing.s4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _kotak(warna, 20, lebar: 180),
                          const SizedBox(height: AppSpacing.s2),
                          _kotak(warna, 22, lebar: 120, radius: 999),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s4),
              // Informasi
              Container(
                padding: const EdgeInsets.all(AppSpacing.s4),
                decoration: kartu(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _kotak(warna, 18, lebar: 150),
                    const SizedBox(height: AppSpacing.s6),
                    if (dua) ...[
                      Row(children: [
                        Expanded(child: butir),
                        const SizedBox(width: AppSpacing.s4),
                        Expanded(child: butir),
                      ]),
                      const SizedBox(height: AppSpacing.s5),
                      Row(children: [
                        Expanded(child: butir),
                        const SizedBox(width: AppSpacing.s4),
                        Expanded(child: butir),
                      ]),
                    ] else ...[
                      butir,
                      const SizedBox(height: AppSpacing.s4),
                      butir,
                      const SizedBox(height: AppSpacing.s4),
                      butir,
                      const SizedBox(height: AppSpacing.s4),
                      butir,
                    ],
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

/// Tampil bila data gagal dimuat (404, jaringan, server).
class _GagalMuat extends StatelessWidget {
  final bool tidakDitemukan;
  final String pesan;
  final VoidCallback saatCobaLagi;
  final VoidCallback saatKembali;

  const _GagalMuat({
    required this.tidakDitemukan,
    required this.pesan,
    required this.saatCobaLagi,
    required this.saatKembali,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s12,
      ),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Semantics(
        liveRegion: true,
        child: Column(
          children: [
            Icon(
              tidakDitemukan ? Icons.search_off_outlined : Icons.cloud_off_outlined,
              size: 48,
              color: tema.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: AppSpacing.s3),
            Text(
              tidakDitemukan ? 'Metode KB tidak ditemukan' : 'Data gagal dimuat',
              style: tema.textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.s1),
            Text(
              pesan,
              textAlign: TextAlign.center,
              style: tema.textTheme.bodyMedium
                  ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpacing.s4),
            Wrap(
              spacing: AppSpacing.s3,
              runSpacing: AppSpacing.s2,
              alignment: WrapAlignment.center,
              children: [
                OutlinedButton(
                  onPressed: saatKembali,
                  child: const Text('Kembali ke daftar'),
                ),
                // Mencoba ulang tidak berguna bila datanya memang tidak ada.
                if (!tidakDitemukan)
                  FilledButton.icon(
                    onPressed: saatCobaLagi,
                    icon: const Icon(Icons.refresh),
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