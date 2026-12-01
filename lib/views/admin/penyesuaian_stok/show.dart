import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/penyesuaian_stok_view_model.dart';

/// Halaman detail Penyesuaian Stok (Admin, read-only).
///
/// Route : AppRoutes.adminPenyesuaianStokShow  ->  /admin/penyesuaian-stok/:id
/// API   : GET /admin/penyesuaian-stok/{id}
///
/// KONTRAK VIEW MODEL (sesuaikan nama jika berbeda):
///   class PenyesuaianStokViewModel extends BaseViewModel {
///     PenyesuaianStokModel? detail;
///     Future<void> muatDetail(String id);   // memakai jalankan(...)
///   }
///
/// KONTRAK MODEL (PenyesuaianStokModel) yang dibaca halaman ini:
///   id, obatId, dicatatOleh, jumlah (int, + tambah / - kurang),
///   alasan (String), waktu (DateTime?),
///   namaObat (String?)      <- dari relasi obat di API Resource
///   namaPencatat (String?)  <- dari relasi pengguna di API Resource
/// Semua pembacaan model dikumpulkan di fungsi [_petakan] di bawah, jadi bila
/// nama properti berbeda cukup ubah di satu tempat.
///
/// Prinsip UI/UX yang diterapkan:
///  - Full width (AppContainer tanpa maxWidth) sesuai CRUD_DESIGN.md.
///  - Penanda tambah/kurang TIDAK hanya warna: ada ikon, tanda +/- dan teks.
///  - Semua state ditangani: memuat (skeleton), error + coba lagi,
///    tidak ditemukan, dan data.
///  - Log audit tidak boleh diubah -> tidak ada tombol Edit / Hapus,
///    dijelaskan lewat banner info.
///  - Responsif: grid informasi 2 kolom di layar >= md, 1 kolom di mobile.
///  - Semantics untuk pembaca layar, target sentuh >= 44 dp.
class AdminPenyesuaianStokShow extends StatelessWidget {
  final String id;

  const AdminPenyesuaianStokShow({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PenyesuaianStokViewModel>(
      create: (_) => PenyesuaianStokViewModel()..muatDetail(id),
      child: _Isi(id: id),
    );
  }
}

// =============================================================================
// PEMETAAN MODEL -> DATA TAMPILAN (satu-satunya tempat membaca model)
// =============================================================================

class _Data {
  final String id;
  final String obatId;
  final String namaObat;
  final String namaPencatat;
  final int jumlah;
  final String alasan;
  final DateTime? waktu;

  const _Data({
    required this.id,
    required this.obatId,
    required this.namaObat,
    required this.namaPencatat,
    required this.jumlah,
    required this.alasan,
    required this.waktu,
  });
}

_Data _petakan(dynamic m) {
  final String obatId = m.obatId.toString();
  final String pencatatId = m.dicatatOleh.toString();
  final String? namaObat = m.namaObat as String?;
  final String? namaPencatat = m.namaPencatat as String?;

  return _Data(
    id: m.id.toString(),
    obatId: obatId,
    namaObat: (namaObat == null || namaObat.isEmpty) ? 'Obat #$obatId' : namaObat,
    namaPencatat: (namaPencatat == null || namaPencatat.isEmpty)
        ? 'Pengguna #$pencatatId'
        : namaPencatat,
    jumlah: m.jumlah as int,
    alasan: m.alasan as String,
    waktu: m.waktu as DateTime?,
  );
}

// =============================================================================
// FUNGSI BANTU FORMAT
// =============================================================================

const List<String> _bulan = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

String _dua(int n) => n.toString().padLeft(2, '0');

String _formatWaktu(DateTime? w) {
  if (w == null) {
    return '-';
  }
  return '${w.day} ${_bulan[w.month - 1]} ${w.year}, ${_dua(w.hour)}:${_dua(w.minute)}';
}

/// 1500 -> "1.500"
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

// =============================================================================
// ISI HALAMAN
// =============================================================================

class _Isi extends StatelessWidget {
  final String id;

  const _Isi({required this.id});

  void _kembali(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.adminPenyesuaianStok);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PenyesuaianStokViewModel>();

    Widget isi;
    if (vm.sedangMemuat) {
      isi = const _Skeleton();
    } else if (vm.adaError) {
      final bool tidakAda = vm.error?.tidakDitemukan ?? false;
      isi = _KeadaanKosong(
        ikon: tidakAda ? Icons.search_off_outlined : Icons.cloud_off_outlined,
        judul: tidakAda ? 'Data tidak ditemukan' : 'Gagal memuat data',
        pesan: vm.pesanError ?? 'Terjadi kesalahan.',
        teksTombol: tidakAda ? 'Kembali ke daftar' : 'Coba lagi',
        onTombol: tidakAda
            ? () => context.go(AppRoutes.adminPenyesuaianStok)
            : () => context.read<PenyesuaianStokViewModel>().muatDetail(id),
      );
    } else if (vm.detail == null) {
      isi = _KeadaanKosong(
        ikon: Icons.inbox_outlined,
        judul: 'Data belum tersedia',
        pesan: 'Detail penyesuaian stok tidak dapat ditampilkan.',
        teksTombol: 'Kembali ke daftar',
        onTombol: () => context.go(AppRoutes.adminPenyesuaianStok),
      );
    } else {
      isi = _Detail(data: _petakan(vm.detail));
    }

    return SingleChildScrollView(
      child: AppContainer(
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Header(onKembali: () => _kembali(context)),
              const SizedBox(height: AppSpacing.s6),
              isi,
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
  final VoidCallback onKembali;

  const _Header({required this.onKembali});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton.outlined(
          tooltip: 'Kembali',
          onPressed: onKembali,
          icon: const Icon(Icons.arrow_back),
        ),
        const SizedBox(width: AppSpacing.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'Detail Penyesuaian Stok',
                  style: tema.textTheme.headlineSmall,
                ),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Catatan perubahan stok obat secara manual beserta alasannya.',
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
// DETAIL (data sudah ada)
// =============================================================================

class _Detail extends StatelessWidget {
  final _Data data;

  const _Detail({required this.data});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _KartuRingkasan(data: data),
        const SizedBox(height: AppSpacing.s4),
        _GridInfo(data: data),
        const SizedBox(height: AppSpacing.s4),
        _KartuAlasan(alasan: data.alasan),
        const SizedBox(height: AppSpacing.s4),
        const _BannerAudit(),
      ],
    );
  }
}

/// Kartu utama: ikon + label arah perubahan + angka besar.
class _KartuRingkasan extends StatelessWidget {
  final _Data data;

  const _KartuRingkasan({required this.data});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final bool tambah = data.jumlah > 0;
    final bool kurang = data.jumlah < 0;

    final Color warna = tambah
        ? AppColors.success
        : (kurang ? AppColors.danger : AppColors.slate[500]!);
    final IconData ikon = tambah
        ? Icons.add_circle_outline
        : (kurang ? Icons.remove_circle_outline : Icons.drag_handle);
    final String label = tambah
        ? 'Penambahan stok'
        : (kurang ? 'Pengurangan stok' : 'Tanpa perubahan');
    final String tanda = tambah ? '+' : (kurang ? '-' : '');
    final String angka = '$tanda${_ribuan(data.jumlah)}';

    return Semantics(
      container: true,
      label: '$label ${_ribuan(data.jumlah)} untuk ${data.namaObat}',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.s5),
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
                color: warna.withValues(alpha: 0.12),
                borderRadius: AppRadius.lgAll,
              ),
              child: Icon(ikon, color: warna, size: 30),
            ),
            const SizedBox(width: AppSpacing.s4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: tema.textTheme.bodySmall),
                  const SizedBox(height: AppSpacing.s1),
                  Text(
                    angka,
                    style: tema.textTheme.displayMedium
                        ?.copyWith(color: warna),
                  ),
                  const SizedBox(height: AppSpacing.s1),
                  Text(
                    data.namaObat,
                    maxLines: 2,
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

/// Grid informasi: 2 kolom (>= md) atau 1 kolom (mobile).
class _GridInfo extends StatelessWidget {
  final _Data data;

  const _GridInfo({required this.data});

  @override
  Widget build(BuildContext context) {
    final List<Widget> kartu = [
      _KartuInfo(
        ikon: Icons.medication_outlined,
        warna: AppColors.info,
        label: 'Obat',
        nilai: data.namaObat,
        aksiLabel: 'Lihat obat',
        onAksi: () => context.go(AppRoutes.toAdminObatShow(data.obatId)),
      ),
      _KartuInfo(
        ikon: Icons.person_outline,
        warna: AppColors.success,
        label: 'Dicatat oleh',
        nilai: data.namaPencatat,
      ),
      _KartuInfo(
        ikon: Icons.schedule_outlined,
        warna: AppColors.warning,
        label: 'Waktu pencatatan',
        nilai: _formatWaktu(data.waktu),
      ),
      _KartuInfo(
        ikon: Icons.tag,
        warna: AppColors.pink[600]!,
        label: 'ID penyesuaian',
        nilai: '#${data.id}',
      ),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        final bool duaKolom = c.maxWidth >= Breakpoints.md;
        final double lebar = duaKolom
            ? (c.maxWidth - AppSpacing.s4) / 2
            : c.maxWidth;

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

/// Satu kartu info: kotak ikon pastel di kiri, label + nilai di kanan.
class _KartuInfo extends StatelessWidget {
  final IconData ikon;
  final Color warna;
  final String label;
  final String nilai;
  final String? aksiLabel;
  final VoidCallback? onAksi;

  const _KartuInfo({
    required this.ikon,
    required this.warna,
    required this.label,
    required this.nilai,
    this.aksiLabel,
    this.onAksi,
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
                Text(label, style: tema.textTheme.bodySmall),
                const SizedBox(height: 2),
                Text(
                  nilai,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: tema.textTheme.titleMedium,
                ),
              ],
            ),
          ),
          if (onAksi != null)
            TextButton(onPressed: onAksi, child: Text(aksiLabel ?? 'Lihat')),
        ],
      ),
    );
  }
}

class _KartuAlasan extends StatelessWidget {
  final String alasan;

  const _KartuAlasan({required this.alasan});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.s5),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Alasan penyesuaian', style: tema.textTheme.bodySmall),
          const SizedBox(height: AppSpacing.s2),
          SelectableText(
            alasan.isEmpty ? '-' : alasan,
            style: tema.textTheme.bodyLarge,
          ),
        ],
      ),
    );
  }
}

/// Menjelaskan mengapa tidak ada tombol Edit / Hapus.
class _BannerAudit extends StatelessWidget {
  const _BannerAudit();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.s4),
      decoration: BoxDecoration(
        color: AppColors.info.withValues(alpha: 0.08),
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.info.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.lock_outline, color: AppColors.info, size: 20),
          const SizedBox(width: AppSpacing.s3),
          Expanded(
            child: Text(
              'Ini adalah log audit stok. Data tidak dapat diubah atau dihapus. '
              'Jika ada kesalahan, staf perlu mencatat penyesuaian baru.',
              style: tema.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// STATE: MEMUAT (SKELETON) & KOSONG / ERROR
// =============================================================================

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  Widget _blok(BuildContext context, double tinggi) {
    return Container(
      height: tinggi,
      width: double.infinity,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: AppRadius.xlAll,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Memuat data',
      child: Column(
        children: [
          _blok(context, 112),
          const SizedBox(height: AppSpacing.s4),
          Row(
            children: [
              Expanded(child: _blok(context, 76)),
              const SizedBox(width: AppSpacing.s4),
              Expanded(child: _blok(context, 76)),
            ],
          ),
          const SizedBox(height: AppSpacing.s4),
          Row(
            children: [
              Expanded(child: _blok(context, 76)),
              const SizedBox(width: AppSpacing.s4),
              Expanded(child: _blok(context, 76)),
            ],
          ),
          const SizedBox(height: AppSpacing.s4),
          _blok(context, 96),
        ],
      ),
    );
  }
}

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
          Icon(ikon, size: 48, color: tema.colorScheme.onSurfaceVariant),
          const SizedBox(height: AppSpacing.s3),
          Text(judul, style: tema.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.s1),
          Text(
            pesan,
            textAlign: TextAlign.center,
            style: tema.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.s4),
          FilledButton(onPressed: onTombol, child: Text(teksTombol)),
        ],
      ),
    );
  }
}