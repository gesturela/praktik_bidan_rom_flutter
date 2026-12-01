import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/penyesuaian_stok_view_model.dart';

/// Halaman daftar Penyesuaian Stok (Admin, read-only).
///
/// Route : AppRoutes.adminPenyesuaianStok  ->  /admin/penyesuaian-stok
///
/// Mengikuti CRUD_DESIGN.md:
///   Zona 1 Header (judul + deskripsi; TANPA tombol tambah karena admin hanya
///          mengawasi, staf yang mencatat)
///   Zona 2 Kartu KPI (ikon pastel di kiri)
///   Zona 3 Pencarian
///   Zona 4 Tabel full-width (di layar sempit berubah menjadi daftar kartu)
///   Zona 5 Footer: info jumlah data + paginasi
///
/// Prinsip UI/UX:
///  - Full width, responsif (tabel >= 640 dp, kartu di bawahnya).
///  - Perubahan stok ditandai ikon + tanda +/- + warna (tidak hanya warna).
///  - Pencarian dengan debounce 400 ms agar tidak membanjiri server.
///  - State lengkap: memuat (skeleton), error + coba lagi, kosong (beda
///    pesan saat sedang mencari), tombol paginasi redup di batas halaman.
///  - Baris bisa disentuh seluruhnya (target >= 48 dp) + tarik untuk segarkan.
///
/// Kontrak ViewModel & Model: lihat penyesuaian_stok_view_model.dart dan
/// komentar di show.dart. Semua pembacaan model ada di [_petakan].
class AdminPenyesuaianStokIndex extends StatelessWidget {
  const AdminPenyesuaianStokIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PenyesuaianStokViewModel>(
      create: (_) => PenyesuaianStokViewModel()..muat(),
      child: const _Isi(),
    );
  }
}

// =============================================================================
// PEMETAAN MODEL -> DATA TAMPILAN
// =============================================================================

class _Baris {
  final String id;
  final String namaObat;
  final String namaPencatat;
  final int jumlah;
  final String alasan;
  final DateTime? waktu;

  const _Baris({
    required this.id,
    required this.namaObat,
    required this.namaPencatat,
    required this.jumlah,
    required this.alasan,
    required this.waktu,
  });
}

_Baris _petakan(dynamic m) {
  final String? namaObat = m.namaObat as String?;
  final String? namaPencatat = m.namaPencatat as String?;

  return _Baris(
    id: m.id.toString(),
    namaObat: (namaObat == null || namaObat.isEmpty)
        ? 'Obat #${m.obatId}'
        : namaObat,
    namaPencatat: (namaPencatat == null || namaPencatat.isEmpty)
        ? 'Pengguna #${m.dicatatOleh}'
        : namaPencatat,
    jumlah: m.jumlah as int,
    alasan: m.alasan as String,
    waktu: m.waktu as DateTime?,
  );
}

// =============================================================================
// FUNGSI BANTU FORMAT
// =============================================================================

const List<String> _bulanSingkat = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

String _dua(int n) => n.toString().padLeft(2, '0');

String _formatWaktu(DateTime? w) {
  if (w == null) {
    return '-';
  }
  return '${w.day} ${_bulanSingkat[w.month - 1]} ${w.year}, ${_dua(w.hour)}:${_dua(w.minute)}';
}

/// 1500 -> "1.500" (tanpa tanda)
String _ribuan(int n) {
  final String s = n.abs().toString();
  final StringBuffer buf = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) {
      buf.write('.');
    }
    buf.write(s[i]);
  }
  return buf.toString();
}

/// 5 -> "+5", -5 -> "-5", 0 -> "0"
String _bertanda(int n) {
  if (n > 0) {
    return '+${_ribuan(n)}';
  }
  if (n < 0) {
    return '-${_ribuan(n)}';
  }
  return '0';
}

// =============================================================================
// ISI HALAMAN
// =============================================================================

class _Isi extends StatefulWidget {
  const _Isi();

  @override
  State<_Isi> createState() => _IsiState();
}

class _IsiState extends State<_Isi> {
  final TextEditingController _cari = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _cari.dispose();
    super.dispose();
  }

  void _saatMengetik(String teks) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) {
        context.read<PenyesuaianStokViewModel>().cari(teks);
      }
    });
    setState(() {}); // memperbarui tombol hapus teks
  }

  void _hapusPencarian() {
    _cari.clear();
    _debounce?.cancel();
    context.read<PenyesuaianStokViewModel>().cari('');
    setState(() {});
  }

  void _bukaDetail(String id) {
    context.go(AppRoutes.toAdminPenyesuaianStokShow(id));
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PenyesuaianStokViewModel>();
    final List<_Baris> baris = [for (final m in vm.daftar) _petakan(m)];

    return RefreshIndicator(
      onRefresh: () => context.read<PenyesuaianStokViewModel>().segarkan(),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Header(
                  sibuk: vm.sibuk,
                  onMuatUlang: () =>
                      context.read<PenyesuaianStokViewModel>().segarkan(),
                ),
                const SizedBox(height: AppSpacing.s6),
                _BarisKpi(vm: vm, baris: baris),
                const SizedBox(height: AppSpacing.s6),
                _BarPencarian(
                  controller: _cari,
                  onChanged: _saatMengetik,
                  onHapus: _hapusPencarian,
                ),
                const SizedBox(height: AppSpacing.s4),
                _KartuDaftar(
                  vm: vm,
                  baris: baris,
                  onBuka: _bukaDetail,
                  onCobaLagi: () =>
                      context.read<PenyesuaianStokViewModel>().segarkan(),
                ),
                const SizedBox(height: AppSpacing.s4),
                _Footer(vm: vm),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// ZONA 1 - HEADER
// =============================================================================

class _Header extends StatelessWidget {
  final bool sibuk;
  final VoidCallback onMuatUlang;

  const _Header({required this.sibuk, required this.onMuatUlang});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text('Penyesuaian Stok',
                    style: tema.textTheme.headlineSmall),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Pantau log perubahan stok obat manual: rusak, kedaluwarsa, stok opname.',
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.s3),
        IconButton.outlined(
          tooltip: 'Muat ulang',
          onPressed: sibuk ? null : onMuatUlang,
          icon: const Icon(Icons.refresh),
        ),
      ],
    );
  }
}

// =============================================================================
// ZONA 2 - KARTU KPI
// =============================================================================

class _BarisKpi extends StatelessWidget {
  final PenyesuaianStokViewModel vm;
  final List<_Baris> baris;

  const _BarisKpi({required this.vm, required this.baris});

  @override
  Widget build(BuildContext context) {
    int masuk = 0;
    int keluar = 0;
    for (final b in baris) {
      if (b.jumlah > 0) {
        masuk += b.jumlah;
      } else if (b.jumlah < 0) {
        keluar += b.jumlah.abs();
      }
    }
    final int selisih = masuk - keluar;
    final bool punyaData = baris.isNotEmpty;

    final List<Widget> kartu = [
      _KartuKpi(
        ikon: Icons.tune_outlined,
        warna: AppColors.info,
        label: 'Total Penyesuaian',
        nilai: _ribuan(vm.total),
      ),
      _KartuKpi(
        ikon: Icons.add_circle_outline,
        warna: AppColors.success,
        label: 'Penambahan (halaman ini)',
        nilai: punyaData ? _ribuan(masuk) : '-',
      ),
      _KartuKpi(
        ikon: Icons.remove_circle_outline,
        warna: AppColors.warning,
        label: 'Pengurangan (halaman ini)',
        nilai: punyaData ? _ribuan(keluar) : '-',
      ),
      _KartuKpi(
        ikon: Icons.balance_outlined,
        warna: AppColors.pink[600]!,
        label: 'Selisih Bersih (halaman ini)',
        nilai: punyaData ? _bertanda(selisih) : '-',
      ),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        final int kolom = c.maxWidth >= Breakpoints.lg
            ? 4
            : (c.maxWidth >= Breakpoints.sm ? 2 : 1);
        final double lebar =
            (c.maxWidth - AppSpacing.s4 * (kolom - 1)) / kolom;

        return Wrap(
          spacing: AppSpacing.s4,
          runSpacing: AppSpacing.s4,
          children: [
            for (final k in kartu) SizedBox(width: lebar, child: k),
          ],
        );
      },
    );
  }
}

class _KartuKpi extends StatelessWidget {
  final IconData ikon;
  final Color warna;
  final String label;
  final String nilai;

  const _KartuKpi({
    required this.ikon,
    required this.warna,
    required this.label,
    required this.nilai,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      container: true,
      label: '$label: $nilai',
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.s4),
        decoration: BoxDecoration(
          color: tema.colorScheme.surface,
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: tema.colorScheme.outlineVariant),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: warna.withValues(alpha: 0.12),
                borderRadius: AppRadius.lgAll,
              ),
              child: Icon(ikon, color: warna, size: 22),
            ),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.bodySmall),
                  const SizedBox(height: 2),
                  Text(
                    nilai,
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
// ZONA 3 - PENCARIAN
// =============================================================================

class _BarPencarian extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onHapus;

  const _BarPencarian({
    required this.controller,
    required this.onChanged,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari nama obat atau alasan...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Hapus pencarian',
                onPressed: onHapus,
                icon: const Icon(Icons.close),
              ),
      ),
    );
  }
}

// =============================================================================
// ZONA 4 - TABEL / KARTU
// =============================================================================

class _KartuDaftar extends StatelessWidget {
  final PenyesuaianStokViewModel vm;
  final List<_Baris> baris;
  final ValueChanged<String> onBuka;
  final VoidCallback onCobaLagi;

  const _KartuDaftar({
    required this.vm,
    required this.baris,
    required this.onBuka,
    required this.onCobaLagi,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    Widget isi;
    if (vm.sedangMemuat && baris.isEmpty) {
      isi = const _SkeletonDaftar();
    } else if (vm.adaError && baris.isEmpty) {
      isi = _Pesan(
        ikon: Icons.cloud_off_outlined,
        judul: 'Gagal memuat data',
        pesan: vm.pesanError ?? 'Terjadi kesalahan.',
        teksTombol: 'Coba lagi',
        onTombol: onCobaLagi,
      );
    } else if (baris.isEmpty) {
      final bool mencari = vm.kataCari.isNotEmpty;
      isi = _Pesan(
        ikon: mencari ? Icons.search_off_outlined : Icons.inbox_outlined,
        judul: mencari ? 'Tidak ada hasil' : 'Belum ada penyesuaian stok',
        pesan: mencari
            ? 'Tidak ada data yang cocok dengan "${vm.kataCari}".'
            : 'Penyesuaian stok yang dicatat staf akan muncul di sini.',
      );
    } else {
      isi = LayoutBuilder(
        builder: (context, c) {
          if (c.maxWidth >= 640) {
            return _Tabel(baris: baris, onBuka: onBuka);
          }
          return _DaftarKartu(baris: baris, onBuka: onBuka);
        },
      );
    }

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (vm.sedangMemuat && baris.isNotEmpty)
            const LinearProgressIndicator(minHeight: 3),
          if (vm.adaError && baris.isNotEmpty)
            _BannerError(pesan: vm.pesanError ?? 'Terjadi kesalahan.'),
          isi,
        ],
      ),
    );
  }
}

class _BannerError extends StatelessWidget {
  final String pesan;

  const _BannerError({required this.pesan});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s3),
      color: AppColors.danger.withValues(alpha: 0.08),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.danger, size: 20),
          const SizedBox(width: AppSpacing.s2),
          Expanded(
            child: Text(pesan, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}

// ---- Tabel (layar >= 640 dp) ------------------------------------------------

class _Tabel extends StatelessWidget {
  final List<_Baris> baris;
  final ValueChanged<String> onBuka;

  const _Tabel({required this.baris, required this.onBuka});

  static const int _fObat = 3;
  static const int _fPerubahan = 2;
  static const int _fAlasan = 3;
  static const int _fPencatat = 2;
  static const int _fWaktu = 2;
  static const double _lebarAksi = 64;

  Widget _judul(BuildContext context, String teks, int flex,
      {TextAlign align = TextAlign.start}) {
    return Expanded(
      flex: flex,
      child: Text(
        teks.toUpperCase(),
        textAlign: align,
        style: Theme.of(context)
            .textTheme
            .labelMedium
            ?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final List<Widget> anak = [
      // ---- Kepala tabel
      Container(
        color: tema.colorScheme.surfaceContainerLow,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s4,
          vertical: AppSpacing.s3,
        ),
        child: Row(
          children: [
            _judul(context, 'Obat', _fObat),
            _judul(context, 'Perubahan', _fPerubahan),
            _judul(context, 'Alasan', _fAlasan),
            _judul(context, 'Dicatat oleh', _fPencatat),
            _judul(context, 'Waktu', _fWaktu),
            SizedBox(
              width: _lebarAksi,
              child: Text(
                'AKSI',
                textAlign: TextAlign.end,
                style: tema.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600, letterSpacing: 0.5),
              ),
            ),
          ],
        ),
      ),
      const Divider(height: 1),
    ];

    for (int i = 0; i < baris.length; i++) {
      final _Baris b = baris[i];

      anak.add(
        InkWell(
          onTap: () => onBuka(b.id),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s4,
                vertical: AppSpacing.s3,
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: _fObat,
                    child: Text(
                      b.namaObat,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.titleSmall,
                    ),
                  ),
                  Expanded(
                    flex: _fPerubahan,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _BadgeJumlah(jumlah: b.jumlah),
                    ),
                  ),
                  Expanded(
                    flex: _fAlasan,
                    child: Text(
                      b.alasan,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.bodyMedium,
                    ),
                  ),
                  Expanded(
                    flex: _fPencatat,
                    child: Text(
                      b.namaPencatat,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.bodyMedium,
                    ),
                  ),
                  Expanded(
                    flex: _fWaktu,
                    child: Text(
                      _formatWaktu(b.waktu),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.bodyMedium,
                    ),
                  ),
                  SizedBox(
                    width: _lebarAksi,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: IconButton(
                        tooltip: 'Lihat detail',
                        onPressed: () => onBuka(b.id),
                        icon: const Icon(Icons.visibility_outlined),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      if (i < baris.length - 1) {
        anak.add(const Divider(height: 1));
      }
    }

    return Column(children: anak);
  }
}

// ---- Daftar kartu (layar < 640 dp) -----------------------------------------

class _DaftarKartu extends StatelessWidget {
  final List<_Baris> baris;
  final ValueChanged<String> onBuka;

  const _DaftarKartu({required this.baris, required this.onBuka});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final List<Widget> anak = [];

    for (int i = 0; i < baris.length; i++) {
      final _Baris b = baris[i];

      anak.add(
        InkWell(
          onTap: () => onBuka(b.id),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        b.namaObat,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.titleSmall,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s2),
                    _BadgeJumlah(jumlah: b.jumlah),
                  ],
                ),
                const SizedBox(height: AppSpacing.s2),
                Text(
                  b.alasan,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: tema.textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.s2),
                Row(
                  children: [
                    Icon(Icons.person_outline,
                        size: 16, color: tema.colorScheme.onSurfaceVariant),
                    const SizedBox(width: AppSpacing.s1),
                    Expanded(
                      child: Text(
                        b.namaPencatat,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.bodySmall,
                      ),
                    ),
                    Text(_formatWaktu(b.waktu), style: tema.textTheme.bodySmall),
                  ],
                ),
              ],
            ),
          ),
        ),
      );

      if (i < baris.length - 1) {
        anak.add(const Divider(height: 1));
      }
    }

    return Column(children: anak);
  }
}

/// Badge perubahan stok: ikon + tanda + angka (tidak hanya warna).
class _BadgeJumlah extends StatelessWidget {
  final int jumlah;

  const _BadgeJumlah({required this.jumlah});

  @override
  Widget build(BuildContext context) {
    final bool tambah = jumlah > 0;
    final bool kurang = jumlah < 0;

    final Color warna = tambah
        ? AppColors.success
        : (kurang ? AppColors.danger : AppColors.slate[500]!);
    final IconData ikon = tambah
        ? Icons.arrow_upward
        : (kurang ? Icons.arrow_downward : Icons.remove);
    final String arah =
        tambah ? 'Penambahan' : (kurang ? 'Pengurangan' : 'Tanpa perubahan');

    return Semantics(
      label: '$arah ${_ribuan(jumlah)}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s2,
          vertical: AppSpacing.s1,
        ),
        decoration: BoxDecoration(
          color: warna.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(ikon, size: 14, color: warna),
            const SizedBox(width: AppSpacing.s1),
            Text(
              _bertanda(jumlah),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: warna,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---- Skeleton & pesan kosong/error -----------------------------------------

class _SkeletonDaftar extends StatelessWidget {
  const _SkeletonDaftar();

  Widget _batang(BuildContext context, double lebarFraksi) {
    return FractionallySizedBox(
      widthFactor: lebarFraksi,
      alignment: Alignment.centerLeft,
      child: Container(
        height: 14,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: AppRadius.smAll,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Memuat data',
      child: Column(
        children: [
          for (int i = 0; i < 6; i++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s4,
                vertical: AppSpacing.s4,
              ),
              child: Row(
                children: [
                  Expanded(flex: 3, child: _batang(context, 0.8)),
                  const SizedBox(width: AppSpacing.s4),
                  Expanded(flex: 2, child: _batang(context, 0.5)),
                  const SizedBox(width: AppSpacing.s4),
                  Expanded(flex: 3, child: _batang(context, 0.9)),
                  const SizedBox(width: AppSpacing.s4),
                  Expanded(flex: 2, child: _batang(context, 0.6)),
                ],
              ),
            ),
            if (i < 5) const Divider(height: 1),
          ],
        ],
      ),
    );
  }
}

class _Pesan extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String? teksTombol;
  final VoidCallback? onTombol;

  const _Pesan({
    required this.ikon,
    required this.judul,
    required this.pesan,
    this.teksTombol,
    this.onTombol,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s6,
        vertical: AppSpacing.s12,
      ),
      child: Column(
        children: [
          Icon(ikon, size: 48, color: tema.colorScheme.onSurfaceVariant),
          const SizedBox(height: AppSpacing.s3),
          Text(judul, style: tema.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.s1),
          Text(pesan,
              textAlign: TextAlign.center, style: tema.textTheme.bodyMedium),
          if (teksTombol != null && onTombol != null) ...[
            const SizedBox(height: AppSpacing.s4),
            FilledButton(onPressed: onTombol, child: Text(teksTombol!)),
          ],
        ],
      ),
    );
  }
}

// =============================================================================
// ZONA 5 - FOOTER & PAGINASI
// =============================================================================

class _Footer extends StatelessWidget {
  final PenyesuaianStokViewModel vm;

  const _Footer({required this.vm});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final String info = vm.total == 0
        ? 'Tidak ada data'
        : 'Halaman ${vm.halamanSekarang} dari ${vm.halamanTerakhir} - Total ${_ribuan(vm.total)} data';

    final bool bisaMundur = vm.adaHalamanSebelumnya && !vm.sibuk;
    final bool bisaMaju = vm.adaHalamanBerikutnya && !vm.sibuk;

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.s4,
      runSpacing: AppSpacing.s2,
      children: [
        Text(info, style: tema.textTheme.bodyMedium),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton.outlined(
              tooltip: 'Halaman sebelumnya',
              onPressed: bisaMundur
                  ? () => context
                      .read<PenyesuaianStokViewModel>()
                      .halamanSebelumnya()
                  : null,
              icon: const Icon(Icons.chevron_left),
            ),
            const SizedBox(width: AppSpacing.s2),
            IconButton.outlined(
              tooltip: 'Halaman berikutnya',
              onPressed: bisaMaju
                  ? () => context
                      .read<PenyesuaianStokViewModel>()
                      .halamanBerikutnya()
                  : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ],
    );
  }
}