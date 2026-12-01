import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/peran_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman Detail Peran (Admin).  Rute: AppRoutes.adminPeranShow (/admin/peran/:id)
///
/// Mengikuti CRUD_DESIGN.md (bagian Halaman Detail): header ringkasan full-width,
/// lalu grid informasi 2 kolom yang membentang 100% lebar.
///
/// ---------------------------------------------------------------------------
/// KONTRAK PeranViewModel (extends BaseViewModel) YANG DIBUTUHKAN HALAMAN INI
/// ---------------------------------------------------------------------------
///   PeranModel? peran;                          // hasil muatDetail
///   Future<bool> muatDetail(String id);         // pakai jalankan()
///   Future<bool> hapus(int id);                 // pakai kirim() (sama dgn index.dart)
///
/// PeranModel: id, namaPeran, keterangan (String?).
class AdminPeranShow extends StatelessWidget {
  final String id; // dari state.pathParameters['id']

  const AdminPeranShow({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PeranViewModel>(
      create: (_) => PeranViewModel()..muatDetail(id),
      child: _PeranShowBody(id: id),
    );
  }
}

// =============================================================================
// KONSTANTA & FUNGSI BANTU
// =============================================================================

/// Peran bawaan: dilindungi server (tidak boleh dihapus / diganti nama).
const Set<String> _peranBawaan = {'admin', 'bidan', 'staf', 'owner'};

String _kapital(String teks) {
  if (teks.isEmpty) return teks;
  return teks[0].toUpperCase() + teks.substring(1);
}

class _Pastel {
  final Color latar;
  final Color isi;
  const _Pastel(this.latar, this.isi);
}

const _Pastel _sky = _Pastel(Color(0xFFE0F2FE), Color(0xFF0369A1));
const _Pastel _emerald = _Pastel(Color(0xFFD1FAE5), Color(0xFF047857));
const _Pastel _amber = _Pastel(Color(0xFFFEF3C7), Color(0xFFB45309));
final _Pastel _pink = _Pastel(AppColors.pink[100]!, AppColors.pink[700]!);
final _Pastel _abu = _Pastel(AppColors.slate[100]!, AppColors.slate[700]!);

/// Warna ikon tiap peran bawaan; peran kustom memakai abu-abu.
_Pastel _warnaPeran(String nama) {
  switch (nama.toLowerCase()) {
    case 'admin':
      return _pink;
    case 'bidan':
      return _sky;
    case 'staf':
      return _emerald;
    case 'owner':
      return _amber;
    default:
      return _abu;
  }
}

// =============================================================================
// HALAMAN
// =============================================================================

class _PeranShowBody extends StatelessWidget {
  final String id;
  const _PeranShowBody({required this.id});

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _hapus(BuildContext context) async {
    final vm = context.read<PeranViewModel>();
    final peran = vm.peran;
    if (peran == null) return;

    final String nama = _kapital(peran.namaPeran);

    final bool yakin = await Notifier.konfirmasiHapus(context, nama: nama);
    if (!yakin || !context.mounted) return;

    final bool berhasil = await vm.hapus(peran.id);
    if (!context.mounted) return;

    if (berhasil) {
      Notifier.sukses(context, 'Peran "$nama" berhasil dihapus.');
      context.go(AppRoutes.adminPeran);
    } else {
      // 409 (masih dipakai pengguna) / 403 (peran bawaan) -> pesan dari server.
      Notifier.gagal(context, vm.pesanError ?? 'Peran tidak dapat dihapus.');
    }
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PeranViewModel>();
    final tema = Theme.of(context);
    final peran = vm.peran;
    final bool menghapus = vm.sedangMenyimpan;

    final bool bawaan =
        peran != null && _peranBawaan.contains(peran.namaPeran.toLowerCase());

    return SingleChildScrollView(
      child: AppContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(
              tema: tema,
              peran: peran,
              bawaan: bawaan,
              sibuk: menghapus,
              onUbah: () => context.go(AppRoutes.toAdminPeranEdit(id)),
              onHapus: () => _hapus(context),
            ),
            const SizedBox(height: AppSpacing.s6),
            _bangunIsi(context, vm, bawaan, menghapus),
          ],
        ),
      ),
    );
  }

  Widget _bangunIsi(
    BuildContext context,
    PeranViewModel vm,
    bool bawaan,
    bool menghapus,
  ) {
    final tema = Theme.of(context);
    final dekorasi = BoxDecoration(
      color: tema.colorScheme.surface,
      borderRadius: AppRadius.xlAll,
      border: Border.all(color: tema.colorScheme.outlineVariant),
      boxShadow: AppShadows.sm,
    );

    final peran = vm.peran;

    // ---- Belum ada data
    if (peran == null) {
      if (vm.adaError && !vm.sedangMemuat) {
        return Container(
          decoration: dekorasi,
          child: _KeadaanGagal(
            tidakDitemukan: vm.error?.tidakDitemukan ?? false,
            jaringan: vm.error?.masalahJaringan ?? false,
            pesan: vm.pesanError ?? 'Terjadi kesalahan.',
            onCobaLagi: () => vm.muatDetail(id),
            onKembali: () => context.go(AppRoutes.adminPeran),
          ),
        );
      }
      return Container(decoration: dekorasi, child: const _SkeletonDetail());
    }

    // ---- Ada data
    final String ket = (peran.keterangan ?? '').trim();
    final warna = _warnaPeran(peran.namaPeran);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ---- Kartu ringkasan (profil singkat)
        Container(
          decoration: dekorasi,
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 2,
                child: menghapus ? const LinearProgressIndicator() : null,
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.s6),
                child: Row(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: warna.latar,
                        borderRadius: AppRadius.xlAll,
                      ),
                      child: Icon(Icons.badge_outlined, size: 32, color: warna.isi),
                    ),
                    const SizedBox(width: AppSpacing.s4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _kapital(peran.namaPeran),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: tema.textTheme.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: AppSpacing.s2),
                          Wrap(
                            spacing: AppSpacing.s2,
                            runSpacing: AppSpacing.s1,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              _BadgeJenis(bawaan: bawaan),
                              Text('ID #${peran.id}', style: tema.textTheme.bodySmall),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s4),

        // ---- Kartu informasi (grid 2 kolom, 100% lebar)
        Container(
          decoration: dekorasi,
          padding: const EdgeInsets.all(AppSpacing.s6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text('Informasi Peran', style: tema.textTheme.titleMedium),
              ),
              const SizedBox(height: AppSpacing.s4),
              LayoutBuilder(
                builder: (context, kendala) {
                  final item1 = _ItemInfo(
                    ikon: Icons.badge_outlined,
                    label: 'Nama Peran',
                    nilai: _kapital(peran.namaPeran),
                  );
                  final item2 = _ItemInfo(
                    ikon: Icons.tag,
                    label: 'ID Peran',
                    nilai: '${peran.id}',
                  );
                  final item3 = _ItemInfo(
                    ikon: bawaan ? Icons.lock_outline : Icons.edit_outlined,
                    label: 'Jenis Peran',
                    nilai: bawaan ? 'Bawaan sistem' : 'Kustom',
                  );
                  final item4 = _ItemInfo(
                    ikon: Icons.notes_outlined,
                    label: 'Keterangan',
                    nilai: ket.isEmpty ? 'Belum ada keterangan' : ket,
                    redup: ket.isEmpty,
                  );

                  if (kendala.maxWidth >= 720) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: item1),
                            const SizedBox(width: AppSpacing.s4),
                            Expanded(child: item2),
                            const SizedBox(width: AppSpacing.s4),
                            Expanded(child: item3),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.s6),
                        item4, // keterangan memakai lebar penuh
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      item1,
                      const SizedBox(height: AppSpacing.s4),
                      item2,
                      const SizedBox(height: AppSpacing.s4),
                      item3,
                      const SizedBox(height: AppSpacing.s4),
                      item4,
                    ],
                  );
                },
              ),
              if (bawaan) ...[
                const SizedBox(height: AppSpacing.s6),
                const _CatatanBawaan(),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// HEADER (judul + aksi)
// =============================================================================

class _Header extends StatelessWidget {
  final ThemeData tema;
  final dynamic peran; // PeranModel? (null saat belum dimuat)
  final bool bawaan;
  final bool sibuk;
  final VoidCallback onUbah;
  final VoidCallback onHapus;

  const _Header({
    required this.tema,
    required this.peran,
    required this.bawaan,
    required this.sibuk,
    required this.onUbah,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    final bool siap = peran != null;

    final judul = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        IconButton.outlined(
          tooltip: 'Kembali ke daftar peran',
          icon: const Icon(Icons.arrow_back),
          onPressed: sibuk ? null : () => context.go(AppRoutes.adminPeran),
        ),
        const SizedBox(width: AppSpacing.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text('Detail Peran', style: tema.textTheme.headlineMedium),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Lihat data lengkap satu peran.',
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );

    final ubah = FilledButton.icon(
      onPressed: (siap && !sibuk) ? onUbah : null,
      icon: const Icon(Icons.edit_outlined),
      label: const Text('Ubah'),
    );

    // Peran bawaan: tombol hapus nonaktif + tooltip yang menjelaskan alasannya.
    final hapus = Tooltip(
      message: bawaan ? 'Peran bawaan dilindungi dan tidak dapat dihapus' : 'Hapus peran ini',
      child: OutlinedButton.icon(
        onPressed: (siap && !bawaan && !sibuk) ? onHapus : null,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.danger,
          side: BorderSide(
            color: (siap && !bawaan && !sibuk)
                ? AppColors.danger
                : tema.colorScheme.outlineVariant,
          ),
        ),
        icon: Icon(bawaan ? Icons.lock_outline : Icons.delete_outline),
        label: Text(sibuk ? 'Menghapus...' : 'Hapus'),
      ),
    );

    return LayoutBuilder(
      builder: (context, kendala) {
        if (kendala.maxWidth >= 720) {
          return Row(
            children: [
              Expanded(child: judul),
              const SizedBox(width: AppSpacing.s4),
              hapus,
              const SizedBox(width: AppSpacing.s3),
              ubah,
            ],
          );
        }
        // Layar sempit: tombol penuh di bawah judul.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            judul,
            const SizedBox(height: AppSpacing.s4),
            ubah,
            const SizedBox(height: AppSpacing.s2),
            hapus,
          ],
        );
      },
    );
  }
}

// =============================================================================
// KOMPONEN KECIL
// =============================================================================

/// Satu pasang label + nilai dengan ikon.
class _ItemInfo extends StatelessWidget {
  final IconData ikon;
  final String label;
  final String nilai;
  final bool redup;

  const _ItemInfo({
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
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: tema.colorScheme.surfaceContainer,
              borderRadius: AppRadius.lgAll,
            ),
            child: Icon(ikon, size: 20, color: tema.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(width: AppSpacing.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: tema.textTheme.bodySmall),
                const SizedBox(height: 2),
                Text(
                  nilai,
                  style: tema.textTheme.bodyLarge?.copyWith(
                    fontWeight: redup ? FontWeight.w400 : FontWeight.w600,
                    fontStyle: redup ? FontStyle.italic : FontStyle.normal,
                    color: redup ? tema.colorScheme.onSurfaceVariant : null,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Badge jenis peran. Tidak hanya warna: ada ikon + teks (ramah buta warna).
class _BadgeJenis extends StatelessWidget {
  final bool bawaan;
  const _BadgeJenis({required this.bawaan});

  @override
  Widget build(BuildContext context) {
    final warna = bawaan ? _sky : _pink;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s2,
        vertical: AppSpacing.s1,
      ),
      decoration: BoxDecoration(
        color: warna.latar,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            bawaan ? Icons.lock_outline : Icons.edit_outlined,
            size: 14,
            color: warna.isi,
          ),
          const SizedBox(width: AppSpacing.s1),
          Text(
            bawaan ? 'Bawaan' : 'Kustom',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: warna.isi,
            ),
          ),
        ],
      ),
    );
  }
}

/// Penjelasan kenapa peran bawaan tidak bisa dihapus / diganti nama.
class _CatatanBawaan extends StatelessWidget {
  const _CatatanBawaan();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s3),
      decoration: BoxDecoration(
        color: _amber.latar,
        borderRadius: AppRadius.lgAll,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lock_outline, size: 20, color: _amber.isi),
          const SizedBox(width: AppSpacing.s2),
          const Expanded(
            child: Text(
              'Ini peran bawaan sistem. Namanya dipakai untuk hak akses sehingga '
              'tidak dapat diganti atau dihapus; hanya keterangan yang dapat diubah.',
              style: TextStyle(fontSize: 14, color: Color(0xFF78350F)),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// KEADAAN: GAGAL MEMUAT & SKELETON
// =============================================================================

class _KeadaanGagal extends StatelessWidget {
  final bool tidakDitemukan;
  final bool jaringan;
  final String pesan;
  final VoidCallback onCobaLagi;
  final VoidCallback onKembali;

  const _KeadaanGagal({
    required this.tidakDitemukan,
    required this.jaringan,
    required this.pesan,
    required this.onCobaLagi,
    required this.onKembali,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final IconData ikon = tidakDitemukan
        ? Icons.search_off
        : (jaringan ? Icons.wifi_off_outlined : Icons.error_outline);

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.s10),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              ikon,
              size: 48,
              color: tidakDitemukan
                  ? tema.colorScheme.onSurfaceVariant
                  : AppColors.danger,
            ),
            const SizedBox(height: AppSpacing.s3),
            Text(
              tidakDitemukan ? 'Peran tidak ditemukan' : 'Data gagal dimuat',
              style: tema.textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.s1),
            Text(pesan, textAlign: TextAlign.center, style: tema.textTheme.bodyMedium),
            const SizedBox(height: AppSpacing.s4),
            // 404 tidak bisa dicoba ulang -> hanya tombol kembali.
            if (tidakDitemukan)
              FilledButton(onPressed: onKembali, child: const Text('Kembali ke Daftar'))
            else
              Wrap(
                spacing: AppSpacing.s3,
                runSpacing: AppSpacing.s2,
                alignment: WrapAlignment.center,
                children: [
                  OutlinedButton(onPressed: onKembali, child: const Text('Kembali')),
                  FilledButton.icon(
                    onPressed: onCobaLagi,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Coba Lagi'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Skeleton: bentuknya meniru kartu ringkasan + grid info.
class _SkeletonDetail extends StatefulWidget {
  const _SkeletonDetail();

  @override
  State<_SkeletonDetail> createState() => _SkeletonDetailState();
}

class _SkeletonDetailState extends State<_SkeletonDetail>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Widget _batang({double? lebar, required double tinggi}) {
    return Container(
      width: lebar,
      height: tinggi,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: AppRadius.lgAll,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Memuat detail peran',
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.45, end: 1).animate(_ctrl),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    _batang(lebar: 64, tinggi: 64),
                    const SizedBox(width: AppSpacing.s4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _batang(lebar: 160, tinggi: 22),
                          const SizedBox(height: AppSpacing.s2),
                          _batang(lebar: 100, tinggi: 16),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.s8),
                Row(
                  children: [
                    Expanded(child: _batang(tinggi: 40)),
                    const SizedBox(width: AppSpacing.s4),
                    Expanded(child: _batang(tinggi: 40)),
                    const SizedBox(width: AppSpacing.s4),
                    Expanded(child: _batang(tinggi: 40)),
                  ],
                ),
                const SizedBox(height: AppSpacing.s6),
                _batang(tinggi: 64),
              ],
            ),
          ),
        ),
      ),
    );
  }
}