import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/penyesuaian_stok_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/staf/penyesuaian_stok_view_model.dart';

/// Halaman detail satu Penyesuaian Stok (peran Staf).
///
/// Halaman ini HANYA-BACA: penyesuaian stok adalah log audit yang tidak boleh
/// diubah atau dihapus (lihat routes/api.php), jadi tidak ada tombol edit/hapus.
///
/// ---------------------------------------------------------------------------
/// KONTRAK VIEW MODEL (yang dibaca halaman ini)
/// ---------------------------------------------------------------------------
/// File: lib/view_models/staf/penyesuaian_stok_view_model.dart
/// (view model yang sama dengan index.dart dan create.dart)
///
///   PenyesuaianStokModel? detail;          // data yang sedang ditampilkan
///   Future<void> muatDetail(String id);    // GET /staf/penyesuaian-stok/{id}
///                                          // pakai jalankan(); sebaiknya juga
///                                          // memuat daftar obat & pengguna agar
///                                          // namaObat() / namaPencatat() terisi
///   String namaObat(int obatId);
///   String namaPencatat(int penggunaId);
///
/// Field model yang dipakai: id, obatId, dicatatOleh, jumlah (int),
/// alasan (String), waktu (DateTime atau String).
///
/// Error 404 (data tidak ada) ditampilkan sebagai keadaan "tidak ditemukan"
/// lewat vm.error.tidakDitemukan; error lain tampil dengan tombol "Coba Lagi".
class StafPenyesuaianStokShow extends StatelessWidget {
  /// Dari path /staf/penyesuaian-stok/:id
  final String id;

  const StafPenyesuaianStokShow({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PenyesuaianStokViewModel>(
      create: (_) => PenyesuaianStokViewModel()..muatDetail(id),
      child: _Halaman(id: id),
    );
  }
}

// =============================================================================
// FUNGSI BANTU
// =============================================================================

const List<String> _namaBulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

// Warna pastel (standar CRUD_DESIGN.md) dan teks yang cukup kontras.
const Color _emeraldLatar = Color(0xFFD1FAE5);
const Color _hijauTeks = Color(0xFF15803D);
const Color _merahLatar = Color(0xFFFEE2E2);
const Color _merahTeks = Color(0xFFB91C1C);

DateTime? _keWaktu(dynamic nilai) {
  if (nilai is DateTime) {
    return nilai;
  }
  if (nilai is String) {
    return DateTime.tryParse(nilai);
  }
  return null;
}

String _dua(int angka) => angka.toString().padLeft(2, '0');

/// 2026-12-02 14:30 -> "02 Des 2026, 14:30"
String _formatWaktu(dynamic nilai) {
  final DateTime? w = _keWaktu(nilai);
  if (w == null) {
    return '-';
  }
  return '${_dua(w.day)} ${_namaBulan[w.month - 1]} ${w.year}, '
      '${_dua(w.hour)}:${_dua(w.minute)}';
}

// =============================================================================
// HALAMAN
// =============================================================================

class _Halaman extends StatelessWidget {
  final String id;

  const _Halaman({required this.id});

  /// Kembali ke daftar (aman walau halaman dibuka langsung lewat go).
  void _kembali(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.stafPenyesuaianStok);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PenyesuaianStokViewModel>();
    final PenyesuaianStokModel? item = vm.detail;

    Widget isi;
    if (item != null) {
      isi = _Isi(vm: vm, item: item, onKembali: () => _kembali(context));
    } else if (vm.sedangMemuat || !vm.adaError) {
      isi = const _Skeleton();
    } else if (vm.error != null && vm.error!.tidakDitemukan) {
      isi = _KeadaanKosong(
        ikon: Icons.search_off_outlined,
        judul: 'Data tidak ditemukan',
        pesan: 'Penyesuaian stok dengan ID $id tidak ada atau sudah tidak '
            'tersedia.',
        teksTombol: 'Kembali ke Daftar',
        onTombol: () => _kembali(context),
      );
    } else {
      isi = _KeadaanKosong(
        ikon: vm.error != null && vm.error!.masalahJaringan
            ? Icons.wifi_off_outlined
            : Icons.error_outline,
        judul: 'Data gagal dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        teksTombol: 'Coba Lagi',
        onTombol: () => vm.muatDetail(id),
      );
    }

    return SingleChildScrollView(
      child: AppContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(id: id, onKembali: () => _kembali(context)),
            const SizedBox(height: AppSpacing.s6),
            isi,
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// HEADER
// =============================================================================

class _Header extends StatelessWidget {
  final String id;
  final VoidCallback onKembali;

  const _Header({required this.id, required this.onKembali});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton.outlined(
          tooltip: 'Kembali ke daftar',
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
                child: Text(
                  'Detail Penyesuaian Stok',
                  style: tema.textTheme.headlineMedium,
                ),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Penyesuaian #$id',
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
// ISI (data sudah ada)
// =============================================================================

class _Isi extends StatelessWidget {
  final PenyesuaianStokViewModel vm;
  final PenyesuaianStokModel item;
  final VoidCallback onKembali;

  const _Isi({required this.vm, required this.item, required this.onKembali});

  @override
  Widget build(BuildContext context) {
    final String namaObat = vm.namaObat(item.obatId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ---- Ringkasan utama (header detail, 100% lebar)
        _KartuRingkasan(
          namaObat: namaObat,
          waktu: _formatWaktu(item.waktu),
          jumlah: item.jumlah,
        ),
        const SizedBox(height: AppSpacing.s4),

        // ---- Rincian informasi (grid 2 kolom)
        _KartuRincian(
          kolom: [
            _Info(
              ikon: Icons.medication_outlined,
              label: 'Obat',
              nilai: namaObat,
            ),
            _Info(
              ikon: Icons.person_outline,
              label: 'Dicatat oleh',
              nilai: vm.namaPencatat(item.dicatatOleh),
            ),
            _Info(
              ikon: Icons.schedule_outlined,
              label: 'Waktu pencatatan',
              nilai: _formatWaktu(item.waktu),
            ),
            _Info(
              ikon: Icons.tag,
              label: 'ID penyesuaian',
              nilai: item.id.toString(),
            ),
          ],
          alasan: item.alasan,
        ),
        const SizedBox(height: AppSpacing.s4),

        // ---- Catatan: kenapa tidak ada tombol edit / hapus
        const _CatatanAudit(),
        const SizedBox(height: AppSpacing.s6),

        // ---- Tombol aksi
        _BarisTombol(
          onKembali: onKembali,
          onTambahLagi: () => context.push(
            AppRoutes.toStafPenyesuaianStokCreate(
              obatId: item.obatId.toString(),
            ),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// KARTU RINGKASAN
// =============================================================================

class _KartuRingkasan extends StatelessWidget {
  final String namaObat;
  final String waktu;
  final int jumlah;

  const _KartuRingkasan({
    required this.namaObat,
    required this.waktu,
    required this.jumlah,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    // Ikon + teks + warna (bukan hanya warna) untuk arah perubahan.
    Color latar;
    Color warnaTeks;
    IconData ikon;
    String tanda;
    String kalimat;

    if (jumlah > 0) {
      latar = _emeraldLatar;
      warnaTeks = _hijauTeks;
      ikon = Icons.arrow_upward;
      tanda = '+$jumlah';
      kalimat = 'Penambahan stok';
    } else if (jumlah < 0) {
      latar = _merahLatar;
      warnaTeks = _merahTeks;
      ikon = Icons.arrow_downward;
      tanda = '-${jumlah.abs()}';
      kalimat = 'Pengurangan stok';
    } else {
      latar = tema.colorScheme.surfaceContainer;
      warnaTeks = tema.colorScheme.onSurfaceVariant;
      ikon = Icons.remove;
      tanda = '0';
      kalimat = 'Tidak ada perubahan stok';
    }

    final Widget kiri = Row(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: latar,
            borderRadius: AppRadius.lgAll,
          ),
          child: Icon(ikon, color: warnaTeks, size: 28),
        ),
        const SizedBox(width: AppSpacing.s4),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                namaObat,
                style: tema.textTheme.titleLarge,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text('$kalimat  -  $waktu', style: tema.textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );

    final Widget angka = Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text('Perubahan', style: tema.textTheme.bodySmall),
        Text(
          tanda,
          style: tema.textTheme.displayMedium?.copyWith(color: warnaTeks),
        ),
      ],
    );

    return Semantics(
      container: true,
      label: '$kalimat $namaObat sebanyak ${jumlah.abs()}, pada $waktu',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.s6),
        decoration: BoxDecoration(
          color: tema.colorScheme.surface,
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: tema.colorScheme.outlineVariant),
          boxShadow: AppShadows.sm,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < Breakpoints.sm) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  kiri,
                  const SizedBox(height: AppSpacing.s4),
                  const Divider(),
                  const SizedBox(height: AppSpacing.s3),
                  Align(alignment: Alignment.centerLeft, child: angka),
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: kiri),
                const SizedBox(width: AppSpacing.s4),
                angka,
              ],
            );
          },
        ),
      ),
    );
  }
}

// =============================================================================
// KARTU RINCIAN
// =============================================================================

class _Info {
  final IconData ikon;
  final String label;
  final String nilai;

  const _Info({required this.ikon, required this.label, required this.nilai});
}

class _KartuRincian extends StatelessWidget {
  final List<_Info> kolom;
  final String alasan;

  const _KartuRincian({required this.kolom, required this.alasan});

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Rincian', style: tema.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.s4),

          // Grid 2 kolom (layar lebar) / 1 kolom (layar sempit), 100% lebar.
          LayoutBuilder(
            builder: (context, constraints) {
              final bool duaKolom = constraints.maxWidth >= Breakpoints.md;
              const double jarak = AppSpacing.s4;
              final double lebar = duaKolom
                  ? (constraints.maxWidth - jarak) / 2
                  : constraints.maxWidth;

              return Wrap(
                spacing: jarak,
                runSpacing: jarak,
                children: [
                  for (final info in kolom)
                    SizedBox(width: lebar, child: _BarisInfo(info: info)),
                ],
              );
            },
          ),

          const SizedBox(height: AppSpacing.s4),
          const Divider(),
          const SizedBox(height: AppSpacing.s4),

          // Alasan: selalu satu baris penuh, teks bisa dipilih / disalin.
          _BarisInfo(
            info: _Info(
              ikon: Icons.notes_outlined,
              label: 'Alasan',
              nilai: alasan.isEmpty ? '-' : alasan,
            ),
            bisaDisalin: true,
          ),
        ],
      ),
    );
  }
}

class _BarisInfo extends StatelessWidget {
  final _Info info;
  final bool bisaDisalin;

  const _BarisInfo({required this.info, this.bisaDisalin = false});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: tema.colorScheme.surfaceContainer,
            borderRadius: AppRadius.lgAll,
          ),
          child: Icon(
            info.ikon,
            size: 20,
            color: tema.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: AppSpacing.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(info.label, style: tema.textTheme.bodySmall),
              const SizedBox(height: 2),
              if (bisaDisalin)
                SelectableText(info.nilai, style: tema.textTheme.bodyLarge)
              else
                Text(
                  info.nilai,
                  style: tema.textTheme.bodyLarge
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// CATATAN AUDIT
// =============================================================================

class _CatatanAudit extends StatelessWidget {
  const _CatatanAudit();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s4),
      decoration: BoxDecoration(
        color: AppColors.info.withValues(alpha: 0.08),
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.info.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.lock_outline, size: 20, color: Color(0xFF0369A1)),
          const SizedBox(width: AppSpacing.s3),
          Expanded(
            child: Text(
              'Penyesuaian stok adalah catatan audit sehingga tidak dapat '
              'diubah atau dihapus. Jika ada kesalahan, catat penyesuaian '
              'baru untuk mengoreksinya.',
              style: tema.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// TOMBOL
// =============================================================================

class _BarisTombol extends StatelessWidget {
  final VoidCallback onKembali;
  final VoidCallback onTambahLagi;

  const _BarisTombol({required this.onKembali, required this.onTambahLagi});

  @override
  Widget build(BuildContext context) {
    final Widget kembali = OutlinedButton.icon(
      onPressed: onKembali,
      icon: const Icon(Icons.arrow_back),
      label: const Text('Kembali ke Daftar'),
    );

    final Widget tambah = FilledButton.icon(
      onPressed: onTambahLagi,
      icon: const Icon(Icons.add),
      label: const Text('Koreksi / Tambah untuk Obat Ini'),
    );

    // Layar lebar: rata kanan. Layar sempit: tombol penuh.
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < Breakpoints.sm) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              tambah,
              const SizedBox(height: AppSpacing.s2),
              kembali,
            ],
          );
        }
        return Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            kembali,
            const SizedBox(width: AppSpacing.s3),
            tambah,
          ],
        );
      },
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
          CircleAvatar(
            radius: 32,
            backgroundColor: tema.colorScheme.primaryContainer,
            foregroundColor: tema.colorScheme.onPrimaryContainer,
            child: Icon(ikon, size: 32),
          ),
          const SizedBox(height: AppSpacing.s4),
          Text(judul, style: tema.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.s1),
          Text(
            pesan,
            textAlign: TextAlign.center,
            style: tema.textTheme.bodyMedium
                ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.s6),
          FilledButton(onPressed: onTombol, child: Text(teksTombol)),
        ],
      ),
    );
  }
}

// =============================================================================
// SKELETON (loading) - bentuknya mengikuti kartu ringkasan + rincian
// =============================================================================

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    Widget kotak({double? lebar, required double tinggi}) {
      return Container(
        width: lebar,
        height: tinggi,
        decoration: BoxDecoration(
          color: tema.colorScheme.surfaceContainerHighest,
          borderRadius: AppRadius.smAll,
        ),
      );
    }

    Widget kartu(Widget isi) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.s6),
        decoration: BoxDecoration(
          color: tema.colorScheme.surface,
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: tema.colorScheme.outlineVariant),
        ),
        child: isi,
      );
    }

    return Semantics(
      label: 'Memuat detail penyesuaian stok',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            kartu(
              Row(
                children: [
                  kotak(lebar: 56, tinggi: 56),
                  const SizedBox(width: AppSpacing.s4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        kotak(lebar: 200, tinggi: 18),
                        const SizedBox(height: AppSpacing.s2),
                        kotak(lebar: 140, tinggi: 12),
                      ],
                    ),
                  ),
                  kotak(lebar: 72, tinggi: 36),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s4),
            kartu(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  kotak(lebar: 80, tinggi: 16),
                  const SizedBox(height: AppSpacing.s4),
                  for (int i = 0; i < 4; i++) ...[
                    kotak(tinggi: 40),
                    const SizedBox(height: AppSpacing.s4),
                  ],
                  kotak(tinggi: 56),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}