import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/jenis_imunisasi_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/jenis_imunisasi_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman daftar Jenis Imunisasi (Admin).
///
/// Mengikuti CRUD_DESIGN.md: Header -> 4 kartu KPI -> Pencarian -> Tabel
/// -> Footer paginasi. Tabel tampil di tablet/desktop, kartu-daftar di mobile.
///
/// KONTRAK VIEW MODEL (JenisImunisasiViewModel extends BaseViewModel):
///   List<JenisImunisasiModel> daftar
///   int halamanSekarang, halamanTerakhir, perHalaman, total
///   Future<bool> muat({int halaman = 1, String? cari})   // pakai jalankan()
///   Future<bool> hapus(int id)                            // pakai kirim()
/// KONTRAK MODEL (JenisImunisasiModel): int id, String namaImunisasi, double harga
class AdminJenisImunisasiIndex extends StatelessWidget {
  const AdminJenisImunisasiIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<JenisImunisasiViewModel>(
      create: (_) => JenisImunisasiViewModel()..muat(),
      child: const _IsiHalaman(),
    );
  }
}

// =============================================================================
// FUNGSI BANTU
// =============================================================================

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

bool _hargaDiatur(JenisImunisasiModel item) => item.harga > 0;

// =============================================================================
// ISI HALAMAN
// =============================================================================

class _IsiHalaman extends StatefulWidget {
  const _IsiHalaman();

  @override
  State<_IsiHalaman> createState() => _IsiHalamanState();
}

class _IsiHalamanState extends State<_IsiHalaman> {
  final TextEditingController _kontrolCari = TextEditingController();
  Timer? _tunda;
  String _cari = '';
  int _halaman = 1;

  @override
  void dispose() {
    _tunda?.cancel();
    _kontrolCari.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _muat({int? halaman}) async {
    _halaman = halaman ?? _halaman;
    await context.read<JenisImunisasiViewModel>().muat(
          halaman: _halaman,
          cari: _cari.isEmpty ? null : _cari,
        );
  }

  /// Pencarian ditunda 400 ms agar tidak memanggil API di setiap ketukan.
  void _saatCariBerubah(String teks) {
    setState(() {}); // memperbarui tombol hapus-teks
    _tunda?.cancel();
    _tunda = Timer(const Duration(milliseconds: 400), () {
      _cari = teks.trim();
      _muat(halaman: 1);
    });
  }

  void _cariSekarang(String teks) {
    _tunda?.cancel();
    _cari = teks.trim();
    _muat(halaman: 1);
  }

  void _kosongkanCari() {
    _kontrolCari.clear();
    _cariSekarang('');
  }

  Future<void> _hapus(JenisImunisasiModel item) async {
    final vm = context.read<JenisImunisasiViewModel>();

    final bool yakin = await Notifier.konfirmasiHapus(
      context,
      nama: item.namaImunisasi,
    );
    if (!yakin || !mounted) {
      return;
    }

    // Jika yang dihapus item terakhir di halaman > 1, mundur satu halaman.
    final bool mundur = vm.daftar.length == 1 && _halaman > 1;

    final bool berhasil = await vm.hapus(item.id);
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, '"${item.namaImunisasi}" berhasil dihapus.');
      await _muat(halaman: mundur ? _halaman - 1 : _halaman);
    } else {
      // 409 = masih dipakai data lain; pesannya sudah siap dari ApiException.
      Notifier.gagal(
        context,
        vm.pesanError ?? 'Data tidak dapat dihapus. Silakan coba lagi.',
      );
    }
  }

  void _tambah() => context.go(AppRoutes.adminJenisImunisasiCreate);
  void _lihat(JenisImunisasiModel i) =>
      context.go(AppRoutes.toAdminJenisImunisasiShow('${i.id}'));
  void _ubah(JenisImunisasiModel i) =>
      context.go(AppRoutes.toAdminJenisImunisasiEdit('${i.id}'));

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<JenisImunisasiViewModel>();
    final bool pertamaMuat = vm.sedangMemuat && vm.daftar.isEmpty;
    final bool gagalTanpaData = vm.adaError && vm.daftar.isEmpty && !vm.sedangMemuat;

    return RefreshIndicator(
      onRefresh: () => _muat(),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Header(onTambah: _tambah),
              const SizedBox(height: AppSpacing.s6),
              _BarisKpi(vm: vm, memuat: pertamaMuat),
              const SizedBox(height: AppSpacing.s6),
              _KolomCari(
                kontrol: _kontrolCari,
                onChanged: _saatCariBerubah,
                onSubmitted: _cariSekarang,
                onHapusTeks: _kosongkanCari,
              ),
              const SizedBox(height: AppSpacing.s4),
              _KartuData(
                memuat: vm.sedangMemuat,
                child: _buatIsi(vm, pertamaMuat, gagalTanpaData),
                footer: vm.daftar.isEmpty
                    ? null
                    : _Footer(
                        vm: vm,
                        onSebelumnya: () => _muat(halaman: vm.halamanSekarang - 1),
                        onBerikutnya: () => _muat(halaman: vm.halamanSekarang + 1),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buatIsi(JenisImunisasiViewModel vm, bool pertamaMuat, bool gagalTanpaData) {
    if (pertamaMuat) {
      return const _SkeletonDaftar();
    }
    if (gagalTanpaData) {
      return _KeadaanKosong(
        ikon: Icons.cloud_off_outlined,
        judul: 'Data gagal dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        teksTombol: 'Coba Lagi',
        ikonTombol: Icons.refresh,
        onTombol: () => _muat(),
      );
    }
    if (vm.daftar.isEmpty) {
      final bool hasilCari = _cari.isNotEmpty;
      return _KeadaanKosong(
        ikon: hasilCari ? Icons.search_off_outlined : Icons.vaccines_outlined,
        judul: hasilCari ? 'Data tidak ditemukan' : 'Belum ada jenis imunisasi',
        pesan: hasilCari
            ? 'Tidak ada hasil untuk "$_cari". Periksa ejaan atau coba kata kunci lain.'
            : 'Tambahkan jenis imunisasi pertama agar bisa dipilih saat pemeriksaan.',
        teksTombol: hasilCari ? 'Hapus Pencarian' : 'Tambah Jenis Imunisasi',
        ikonTombol: hasilCari ? Icons.close : Icons.add,
        onTombol: hasilCari ? _kosongkanCari : _tambah,
      );
    }

    if (context.isMobile) {
      return _DaftarKartu(
        daftar: vm.daftar,
        onLihat: _lihat,
        onUbah: _ubah,
        onHapus: _hapus,
        sibuk: vm.sedangMenyimpan,
      );
    }
    return _TabelData(
      daftar: vm.daftar,
      nomorAwal: (vm.halamanSekarang - 1) * vm.perHalaman,
      onLihat: _lihat,
      onUbah: _ubah,
      onHapus: _hapus,
      sibuk: vm.sedangMenyimpan,
    );
  }
}

// =============================================================================
// A. HEADER
// =============================================================================

class _Header extends StatelessWidget {
  final VoidCallback onTambah;
  const _Header({required this.onTambah});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final judul = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Jenis Imunisasi', style: tema.textTheme.headlineMedium),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Kelola daftar vaksin beserta harganya untuk layanan imunisasi.',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    final tombol = FilledButton.icon(
      onPressed: onTambah,
      icon: const Icon(Icons.add),
      label: const Text('Tambah Jenis Imunisasi'),
    );

    // Mobile: tombol turun ke bawah judul dan selebar layar.
    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [judul, const SizedBox(height: AppSpacing.s4), tombol],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: judul),
        const SizedBox(width: AppSpacing.s4),
        tombol,
      ],
    );
  }
}

// =============================================================================
// B. KARTU KPI
// =============================================================================

class _BarisKpi extends StatelessWidget {
  final JenisImunisasiViewModel vm;
  final bool memuat;
  const _BarisKpi({required this.vm, required this.memuat});

  @override
  Widget build(BuildContext context) {
    int diatur = 0;
    int belum = 0;
    double tertinggi = 0;
    for (final item in vm.daftar) {
      if (_hargaDiatur(item)) {
        diatur++;
      } else {
        belum++;
      }
      if (item.harga > tertinggi) {
        tertinggi = item.harga;
      }
    }

    // Jika data lebih dari satu halaman, angka 2-4 hanya mencakup halaman ini.
    final String? catatan = vm.halamanTerakhir > 1 ? 'di halaman ini' : null;

    final kartu = <_Kpi>[
      _Kpi(
        label: 'Total Jenis',
        nilai: '${vm.total}',
        ikon: Icons.vaccines_outlined,
        warna: AppColors.info,
      ),
      _Kpi(
        label: 'Harga Sudah Diatur',
        nilai: '$diatur',
        catatan: catatan,
        ikon: Icons.check_circle_outline,
        warna: AppColors.success,
      ),
      _Kpi(
        label: 'Harga Belum Diatur',
        nilai: '$belum',
        catatan: catatan,
        ikon: Icons.error_outline,
        warna: AppColors.warning,
      ),
      _Kpi(
        label: 'Harga Tertinggi',
        nilai: tertinggi > 0 ? _rupiah(tertinggi) : '-',
        catatan: catatan,
        ikon: Icons.payments_outlined,
        warna: AppColors.pink[600]!,
      ),
    ];

    final int kolom = context.responsive(mobile: 2, tablet: 2, desktop: 4);

    return LayoutBuilder(
      builder: (context, c) {
        const double jarak = AppSpacing.s4;
        // dikurangi 0,5 px agar pembulatan tidak membuat kartu turun baris
        final double lebar = (c.maxWidth - jarak * (kolom - 1)) / kolom - 0.5;
        return Wrap(
          spacing: jarak,
          runSpacing: jarak,
          children: [
            for (final k in kartu)
              SizedBox(width: lebar, child: _KartuKpi(data: k, memuat: memuat)),
          ],
        );
      },
    );
  }
}

class _Kpi {
  final String label;
  final String nilai;
  final String? catatan;
  final IconData ikon;
  final Color warna;
  const _Kpi({
    required this.label,
    required this.nilai,
    required this.ikon,
    required this.warna,
    this.catatan,
  });
}

class _KartuKpi extends StatelessWidget {
  final _Kpi data;
  final bool memuat;
  const _KartuKpi({required this.data, required this.memuat});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      container: true,
      label: '${data.label}: ${memuat ? 'memuat' : data.nilai}',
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
                color: data.warna.withValues(alpha: 0.12),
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
                  const SizedBox(height: 2),
                  if (memuat)
                    const _Kerangka(lebar: 56, tinggi: 22)
                  else
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(data.nilai, style: tema.textTheme.titleLarge),
                    ),
                  if (data.catatan != null && !memuat)
                    Text(data.catatan!, style: tema.textTheme.labelSmall),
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
// C. PENCARIAN
// =============================================================================

class _KolomCari extends StatelessWidget {
  final TextEditingController kontrol;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onHapusTeks;

  const _KolomCari({
    required this.kontrol,
    required this.onChanged,
    required this.onSubmitted,
    required this.onHapusTeks,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: kontrol,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari nama imunisasi...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: kontrol.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Hapus pencarian',
                icon: const Icon(Icons.close),
                onPressed: onHapusTeks,
              ),
      ),
    );
  }
}

// =============================================================================
// D. KARTU PEMBUNGKUS DATA
// =============================================================================

class _KartuData extends StatelessWidget {
  final bool memuat;
  final Widget child;
  final Widget? footer;

  const _KartuData({required this.memuat, required this.child, this.footer});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Penanda muat ulang (pencarian / ganti halaman) tanpa menghilangkan data.
          SizedBox(
            height: 3,
            child: memuat ? const LinearProgressIndicator() : null,
          ),
          child,
          if (footer != null) ...[const Divider(height: 1), footer!],
        ],
      ),
    );
  }
}

// =============================================================================
// D. TABEL (tablet & desktop)
// =============================================================================

class _TabelData extends StatelessWidget {
  final List<JenisImunisasiModel> daftar;
  final int nomorAwal;
  final ValueChanged<JenisImunisasiModel> onLihat;
  final ValueChanged<JenisImunisasiModel> onUbah;
  final Future<void> Function(JenisImunisasiModel) onHapus;
  final bool sibuk;

  const _TabelData({
    required this.daftar,
    required this.nomorAwal,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
    required this.sibuk,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final baris = <DataRow>[];
    for (int i = 0; i < daftar.length; i++) {
      final item = daftar[i];
      baris.add(
        DataRow(
          cells: [
            DataCell(Text('${nomorAwal + i + 1}')),
            DataCell(
              Text(
                item.namaImunisasi,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              onTap: () => onLihat(item),
            ),
            DataCell(Text(_rupiah(item.harga))),
            DataCell(_LencanaStatus(diatur: _hargaDiatur(item))),
            DataCell(
              _TombolAksi(
                item: item,
                onLihat: onLihat,
                onUbah: onUbah,
                onHapus: onHapus,
                sibuk: sibuk,
              ),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, c) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: c.maxWidth),
            child: DataTable(
              dataRowMinHeight: 56,
              dataRowMaxHeight: 56,
              headingRowHeight: 48,
              border: TableBorder(
                horizontalInside: BorderSide(color: tema.colorScheme.outlineVariant),
              ),
              columns: const [
                DataColumn(label: Text('NO')),
                DataColumn(label: Text('NAMA IMUNISASI')),
                DataColumn(label: Text('HARGA')),
                DataColumn(label: Text('STATUS')),
                // numeric: true -> kolom AKSI rata kanan, terkunci di tepi kanan tabel.
                DataColumn(label: Text('AKSI'), numeric: true),
              ],
              rows: baris,
            ),
          ),
        );
      },
    );
  }
}

/// Ikon Mata (lihat) + Pensil (ubah) + Titik tiga (hapus).
class _TombolAksi extends StatelessWidget {
  final JenisImunisasiModel item;
  final ValueChanged<JenisImunisasiModel> onLihat;
  final ValueChanged<JenisImunisasiModel> onUbah;
  final Future<void> Function(JenisImunisasiModel) onHapus;
  final bool sibuk;

  const _TombolAksi({
    required this.item,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
    required this.sibuk,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Lihat detail ${item.namaImunisasi}',
          icon: const Icon(Icons.visibility_outlined),
          onPressed: () => onLihat(item),
        ),
        IconButton(
          tooltip: 'Ubah ${item.namaImunisasi}',
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => onUbah(item),
        ),
        PopupMenuButton<String>(
          tooltip: 'Opsi lainnya untuk ${item.namaImunisasi}',
          enabled: !sibuk,
          icon: const Icon(Icons.more_vert),
          shape: RoundedRectangleBorder(borderRadius: AppRadius.lgAll),
          onSelected: (nilai) {
            if (nilai == 'hapus') {
              onHapus(item);
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem<String>(
              value: 'hapus',
              child: Row(
                children: [
                  Icon(Icons.delete_outline, color: AppColors.danger),
                  SizedBox(width: AppSpacing.s2),
                  Text('Hapus', style: TextStyle(color: AppColors.danger)),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// =============================================================================
// D. KARTU-DAFTAR (mobile)
// =============================================================================

class _DaftarKartu extends StatelessWidget {
  final List<JenisImunisasiModel> daftar;
  final ValueChanged<JenisImunisasiModel> onLihat;
  final ValueChanged<JenisImunisasiModel> onUbah;
  final Future<void> Function(JenisImunisasiModel) onHapus;
  final bool sibuk;

  const _DaftarKartu({
    required this.daftar,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
    required this.sibuk,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: daftar.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, i) {
        final item = daftar[i];
        return InkWell(
          onTap: () => onLihat(item),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.s4,
              AppSpacing.s3,
              AppSpacing.s1,
              AppSpacing.s3,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.namaImunisasi, style: tema.textTheme.titleSmall),
                      const SizedBox(height: AppSpacing.s1),
                      Text(_rupiah(item.harga), style: tema.textTheme.bodyMedium),
                      const SizedBox(height: AppSpacing.s2),
                      _LencanaStatus(diatur: _hargaDiatur(item)),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Ubah ${item.namaImunisasi}',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => onUbah(item),
                ),
                IconButton(
                  tooltip: 'Hapus ${item.namaImunisasi}',
                  icon: const Icon(Icons.delete_outline, color: AppColors.danger),
                  onPressed: sibuk ? null : () => onHapus(item),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// =============================================================================
// BADGE STATUS (warna + ikon + teks, tidak hanya warna)
// =============================================================================

class _LencanaStatus extends StatelessWidget {
  final bool diatur;
  const _LencanaStatus({required this.diatur});

  @override
  Widget build(BuildContext context) {
    final Color warna = diatur ? AppColors.success : AppColors.warning;
    final Color teks = diatur ? const Color(0xFF15803D) : const Color(0xFFB45309);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s2, vertical: 3),
      decoration: BoxDecoration(
        color: warna.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            diatur ? Icons.check_circle : Icons.error_outline,
            size: 14,
            color: teks,
          ),
          const SizedBox(width: AppSpacing.s1),
          Text(
            diatur ? 'Harga diatur' : 'Belum diatur',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: teks),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// E. FOOTER PAGINASI
// =============================================================================

class _Footer extends StatelessWidget {
  final JenisImunisasiViewModel vm;
  final VoidCallback onSebelumnya;
  final VoidCallback onBerikutnya;

  const _Footer({
    required this.vm,
    required this.onSebelumnya,
    required this.onBerikutnya,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool bisaMundur = vm.halamanSekarang > 1 && !vm.sedangMemuat;
    final bool bisaMaju = vm.halamanSekarang < vm.halamanTerakhir && !vm.sedangMemuat;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s2,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Halaman ${vm.halamanSekarang} dari ${vm.halamanTerakhir} - Total ${vm.total} data',
              style: tema.textTheme.bodySmall,
            ),
          ),
          // onPressed null = tombol otomatis redup (disabled).
          IconButton(
            tooltip: 'Halaman sebelumnya',
            icon: const Icon(Icons.chevron_left),
            onPressed: bisaMundur ? onSebelumnya : null,
          ),
          IconButton(
            tooltip: 'Halaman berikutnya',
            icon: const Icon(Icons.chevron_right),
            onPressed: bisaMaju ? onBerikutnya : null,
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// STATE KOSONG / ERROR
// =============================================================================

class _KeadaanKosong extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String teksTombol;
  final IconData ikonTombol;
  final VoidCallback onTombol;

  const _KeadaanKosong({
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

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s6,
        vertical: AppSpacing.s10,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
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
              const SizedBox(height: AppSpacing.s2),
              Text(
                pesan,
                textAlign: TextAlign.center,
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.s5),
              OutlinedButton.icon(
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

// =============================================================================
// LOADING: SKELETON
// =============================================================================

class _SkeletonDaftar extends StatelessWidget {
  const _SkeletonDaftar();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Memuat data',
      child: Column(
        children: [
          for (int i = 0; i < 6; i++) ...[
            const Padding(
              padding: EdgeInsets.symmetric(
                horizontal: AppSpacing.s4,
                vertical: AppSpacing.s4,
              ),
              child: Row(
                children: [
                  _Kerangka(lebar: 24, tinggi: 14),
                  SizedBox(width: AppSpacing.s6),
                  Expanded(flex: 3, child: _Kerangka(tinggi: 14)),
                  SizedBox(width: AppSpacing.s6),
                  Expanded(flex: 2, child: _Kerangka(tinggi: 14)),
                  SizedBox(width: AppSpacing.s6),
                  _Kerangka(lebar: 80, tinggi: 14),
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

/// Kotak abu-abu berdenyut sebagai pengganti konten saat memuat.
class _Kerangka extends StatefulWidget {
  final double? lebar;
  final double tinggi;
  const _Kerangka({this.lebar, required this.tinggi});

  @override
  State<_Kerangka> createState() => _KerangkaState();
}

class _KerangkaState extends State<_Kerangka>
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

  @override
  Widget build(BuildContext context) {
    final warna = Theme.of(context).colorScheme.surfaceContainerHighest;

    return FadeTransition(
      opacity: Tween<double>(begin: 0.45, end: 1).animate(_kontrol),
      child: Container(
        width: widget.lebar,
        height: widget.tinggi,
        decoration: BoxDecoration(color: warna, borderRadius: AppRadius.smAll),
      ),
    );
  }
}