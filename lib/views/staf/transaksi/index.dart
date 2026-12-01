import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/transaksi_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/staf/transaksi_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// KONTRAK DENGAN VIEW MODEL & MODEL
// =============================================================================
//
// View ini mengasumsikan StafTransaksiViewModel (extends BaseViewModel) punya:
//
//   List<TransaksiModel> daftar            // isi halaman yang sedang dibuka
//   int halamanSekarang                    // mulai dari 1
//   int halamanTerakhir
//   int total                              // total data di server (semua halaman)
//
//   Future<bool> muat({
//     int halaman = 1,
//     String? cari,                        // no. transaksi
//     String? status,                      // 'lunas' | 'batal' | null (semua)
//     String? metodeBayar,                 // 'tunai' | 'transfer' | 'qris' | null
//   })                                     // -> pakai jalankan() dari BaseViewModel
//
//   Future<bool> batalkan(id)              // PATCH /transaksi/{id}/batal -> pakai kirim()
//
// dan TransaksiModel punya (sesuai kolom tabel `transaksi`):
//   id, noTransaksi, kunjunganId, metodeBayar, status, total, waktuBayar, catatan
//
// Bila nama di VM / model Anda berbeda, ubah di bagian bertanda [SESUAIKAN].
// =============================================================================

/// Halaman daftar transaksi (peran Staf). Route: AppRoutes.stafTransaksi.
///
/// Anatomi (CRUD_DESIGN.md): header + CTA, kartu KPI, pencarian & filter,
/// tabel full-width (kartu daftar di layar sempit), footer paginasi.
class StafTransaksiIndex extends StatelessWidget {
  const StafTransaksiIndex({super.key});

  @override
  Widget build(BuildContext context) {
    // View model dibuat di sini, jadi tidak perlu didaftarkan di main.dart.
    // Jika sudah didaftarkan global, ganti dengan context.watch langsung.
    return ChangeNotifierProvider<StafTransaksiViewModel>( // [SESUAIKAN]
      create: (_) => StafTransaksiViewModel(),
      child: const _HalamanTransaksi(),
    );
  }
}

// =============================================================================
// HALAMAN
// =============================================================================

class _HalamanTransaksi extends StatefulWidget {
  const _HalamanTransaksi();

  @override
  State<_HalamanTransaksi> createState() => _HalamanTransaksiState();
}

class _HalamanTransaksiState extends State<_HalamanTransaksi> {
  final TextEditingController _kolomCari = TextEditingController();
  Timer? _penundaCari;

  String _cari = '';
  String? _status; // null = semua
  String? _metode; // null = semua

  bool get _adaFilter => _cari.isNotEmpty || _status != null || _metode != null;

  @override
  void initState() {
    super.initState();
    // Muat data pertama kali setelah frame pertama (aman memakai context).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _muat(1);
      }
    });
  }

  @override
  void dispose() {
    _penundaCari?.cancel();
    _kolomCari.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _muat(int halaman) {
    return context.read<StafTransaksiViewModel>().muat(
          halaman: halaman,
          cari: _cari.isEmpty ? null : _cari,
          status: _status,
          metodeBayar: _metode,
        );
  }

  /// Pencarian ditunda 400 ms setelah berhenti mengetik (hemat request).
  void _saatCariBerubah(String teks) {
    _penundaCari?.cancel();
    _penundaCari = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) {
        return;
      }
      setState(() => _cari = teks.trim());
      _muat(1);
    });
  }

  void _resetFilter() {
    _penundaCari?.cancel();
    _kolomCari.clear();
    setState(() {
      _cari = '';
      _status = null;
      _metode = null;
    });
    _muat(1);
  }

  Future<void> _batalkan(TransaksiModel t) async {
    final vm = context.read<StafTransaksiViewModel>();

    // Pencegahan kesalahan: aksi tidak bisa diurungkan, wajib dikonfirmasi.
    final bool yakin = await Notifier.konfirmasi(
      context,
      judul: 'Batalkan transaksi?',
      pesan: 'Transaksi ${t.noTransaksi} akan dibatalkan dan tidak dapat '
          'dikembalikan menjadi lunas.',
      teksYa: 'Ya, batalkan',
      teksTidak: 'Kembali',
      warnaYa: AppColors.danger,
    );

    if (!yakin || !mounted) {
      return;
    }

    final bool berhasil = await vm.batalkan(t.id);
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Transaksi ${t.noTransaksi} dibatalkan.');
      _muat(vm.halamanSekarang);
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Transaksi gagal dibatalkan.');
    }
  }

  void _lihat(TransaksiModel t) {
    context.go(AppRoutes.toStafTransaksiShow(t.id.toString()));
  }

  void _lihatStruk(TransaksiModel t) {
    context.go(AppRoutes.toStafStruk(transaksiId: t.id.toString()));
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<StafTransaksiViewModel>();

    return RefreshIndicator(
      onRefresh: () => _muat(1),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(onTambah: () => context.go(AppRoutes.stafTransaksiCreate)),
              const SizedBox(height: AppSpacing.s6),
              _BarisKpi(vm: vm),
              const SizedBox(height: AppSpacing.s6),
              _BarFilter(
                kolomCari: _kolomCari,
                status: _status,
                metode: _metode,
                adaFilter: _adaFilter,
                onCari: _saatCariBerubah,
                onStatus: (nilai) {
                  setState(() => _status = nilai);
                  _muat(1);
                },
                onMetode: (nilai) {
                  setState(() => _metode = nilai);
                  _muat(1);
                },
                onReset: _resetFilter,
              ),
              const SizedBox(height: AppSpacing.s4),
              _KartuDaftar(
                vm: vm,
                adaFilter: _adaFilter,
                onLihat: _lihat,
                onStruk: _lihatStruk,
                onBatalkan: _batalkan,
                onCobaLagi: () => _muat(vm.halamanSekarang),
                onReset: _resetFilter,
                onTambah: () => context.go(AppRoutes.stafTransaksiCreate),
                onHalaman: _muat,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// ZONA 1: HEADER
// =============================================================================

class _Header extends StatelessWidget {
  final VoidCallback onTambah;

  const _Header({required this.onTambah});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget judul = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Data Transaksi', style: tema.textTheme.headlineSmall),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Pantau pembayaran kunjungan pasien, cetak struk, dan batalkan transaksi bila perlu.',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    final Widget tombol = FilledButton.icon(
      onPressed: onTambah,
      icon: const Icon(Icons.add),
      label: const Text('Transaksi Baru'),
    );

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
// ZONA 2: KARTU KPI
// =============================================================================

class _BarisKpi extends StatelessWidget {
  final StafTransaksiViewModel vm;

  const _BarisKpi({required this.vm});

  @override
  Widget build(BuildContext context) {
    // Total = seluruh data di server. Tiga lainnya dihitung dari halaman yang
    // sedang tampil (diberi label jelas agar tidak menyesatkan).
    // [SESUAIKAN] bila API menyediakan ringkasan keseluruhan, ambil dari VM.
    int lunas = 0;
    int batal = 0;
    double pendapatan = 0;
    for (final t in vm.daftar) {
      final String status = t.status.toString().toLowerCase();
      if (status == 'lunas') {
        lunas++;
        pendapatan += _keDouble(t.total);
      } else if (status == 'batal') {
        batal++;
      }
    }

    final bool memuat = vm.sedangMemuat && vm.daftar.isEmpty;
    String angka(String nilai) => memuat ? '…' : nilai;

    final List<Widget> kartu = [
      _KartuKpi(
        label: 'Total Transaksi',
        nilai: angka('${vm.total}'),
        ikon: Icons.receipt_long_outlined,
        warna: const Color(0xFF0284C7), // sky-600
      ),
      _KartuKpi(
        label: 'Lunas (halaman ini)',
        nilai: angka('$lunas'),
        ikon: Icons.check_circle_outline,
        warna: const Color(0xFF059669), // emerald-600
      ),
      _KartuKpi(
        label: 'Batal (halaman ini)',
        nilai: angka('$batal'),
        ikon: Icons.pending_actions_outlined,
        warna: const Color(0xFFD97706), // amber-600
      ),
      _KartuKpi(
        label: 'Pendapatan (halaman ini)',
        nilai: angka(_rupiah(pendapatan)),
        ikon: Icons.payments_outlined,
        warna: AppColors.pink[600]!,
      ),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        final int kolom = c.maxWidth >= 900 ? 4 : (c.maxWidth >= 360 ? 2 : 1);
        const double jarak = AppSpacing.s4;
        final double lebar = (c.maxWidth - jarak * (kolom - 1)) / kolom;

        return Wrap(
          spacing: jarak,
          runSpacing: jarak,
          children: [
            for (final k in kartu) SizedBox(width: lebar, child: k),
          ],
        );
      },
    );
  }
}

/// Kartu KPI: kotak ikon pastel di kiri, label + angka di kanan.
class _KartuKpi extends StatelessWidget {
  final String label;
  final String nilai;
  final IconData ikon;
  final Color warna;

  const _KartuKpi({
    required this.label,
    required this.nilai,
    required this.ikon,
    required this.warna,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      container: true,
      label: '$label: $nilai',
      child: ExcludeSemantics(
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
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: warna.withValues(alpha: 0.14),
                  borderRadius: AppRadius.lgAll,
                ),
                child: Icon(ikon, color: warna),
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
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        nilai,
                        style: tema.textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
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
// ZONA 3: PENCARIAN & FILTER
// =============================================================================

class _BarFilter extends StatelessWidget {
  final TextEditingController kolomCari;
  final String? status;
  final String? metode;
  final bool adaFilter;
  final ValueChanged<String> onCari;
  final ValueChanged<String?> onStatus;
  final ValueChanged<String?> onMetode;
  final VoidCallback onReset;

  const _BarFilter({
    required this.kolomCari,
    required this.status,
    required this.metode,
    required this.adaFilter,
    required this.onCari,
    required this.onStatus,
    required this.onMetode,
    required this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    final Widget cari = TextField(
      controller: kolomCari,
      onChanged: onCari,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari nomor transaksi...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: kolomCari.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Hapus pencarian',
                icon: const Icon(Icons.close),
                onPressed: () {
                  kolomCari.clear();
                  onCari('');
                },
              ),
      ),
    );

    final Widget filterStatus = DropdownButtonFormField<String?>(
      value: status,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Status'),
      items: const [
        DropdownMenuItem(value: null, child: Text('Semua status')),
        DropdownMenuItem(value: 'lunas', child: Text('Lunas')),
        DropdownMenuItem(value: 'batal', child: Text('Batal')),
      ],
      onChanged: onStatus,
    );

    final Widget filterMetode = DropdownButtonFormField<String?>(
      value: metode,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Metode bayar'),
      items: const [
        DropdownMenuItem(value: null, child: Text('Semua metode')),
        DropdownMenuItem(value: 'tunai', child: Text('Tunai')),
        DropdownMenuItem(value: 'transfer', child: Text('Transfer')),
        DropdownMenuItem(value: 'qris', child: Text('QRIS')),
      ],
      onChanged: onMetode,
    );

    final Widget reset = TextButton.icon(
      onPressed: adaFilter ? onReset : null,
      icon: const Icon(Icons.filter_alt_off_outlined),
      label: const Text('Reset'),
    );

    if (context.isDesktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(child: cari),
          const SizedBox(width: AppSpacing.s3),
          SizedBox(width: 190, child: filterStatus),
          const SizedBox(width: AppSpacing.s3),
          SizedBox(width: 190, child: filterMetode),
          const SizedBox(width: AppSpacing.s2),
          reset,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        cari,
        const SizedBox(height: AppSpacing.s3),
        Row(
          children: [
            Expanded(child: filterStatus),
            const SizedBox(width: AppSpacing.s3),
            Expanded(child: filterMetode),
          ],
        ),
        Align(alignment: Alignment.centerRight, child: reset),
      ],
    );
  }
}

// =============================================================================
// ZONA 4 & 5: KARTU DAFTAR (tabel / kartu) + FOOTER PAGINASI
// =============================================================================

class _KartuDaftar extends StatelessWidget {
  final StafTransaksiViewModel vm;
  final bool adaFilter;
  final ValueChanged<TransaksiModel> onLihat;
  final ValueChanged<TransaksiModel> onStruk;
  final ValueChanged<TransaksiModel> onBatalkan;
  final VoidCallback onCobaLagi;
  final VoidCallback onReset;
  final VoidCallback onTambah;
  final ValueChanged<int> onHalaman;

  const _KartuDaftar({
    required this.vm,
    required this.adaFilter,
    required this.onLihat,
    required this.onStruk,
    required this.onBatalkan,
    required this.onCobaLagi,
    required this.onReset,
    required this.onTambah,
    required this.onHalaman,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool desktop = context.isDesktop;

    Widget isi;
    if (vm.sedangMemuat && vm.daftar.isEmpty) {
      isi = _Skeleton(desktop: desktop);
    } else if (vm.adaError && vm.daftar.isEmpty) {
      isi = _KeadaanKosong(
        ikon: Icons.cloud_off_outlined,
        judul: 'Data gagal dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        label: 'Coba lagi',
        ikonTombol: Icons.refresh,
        onTekan: onCobaLagi,
      );
    } else if (vm.daftar.isEmpty) {
      isi = adaFilter
          ? _KeadaanKosong(
              ikon: Icons.search_off_outlined,
              judul: 'Tidak ada hasil',
              pesan: 'Tidak ada transaksi yang cocok dengan pencarian atau filter.',
              label: 'Reset filter',
              ikonTombol: Icons.filter_alt_off_outlined,
              onTekan: onReset,
            )
          : _KeadaanKosong(
              ikon: Icons.receipt_long_outlined,
              judul: 'Belum ada transaksi',
              pesan: 'Transaksi akan muncul di sini setelah pembayaran dicatat.',
              label: 'Transaksi Baru',
              ikonTombol: Icons.add,
              onTekan: onTambah,
            );
    } else if (desktop) {
      isi = _Tabel(
        daftar: vm.daftar,
        onLihat: onLihat,
        onStruk: onStruk,
        onBatalkan: onBatalkan,
      );
    } else {
      isi = _DaftarKartu(
        daftar: vm.daftar,
        onLihat: onLihat,
        onStruk: onStruk,
        onBatalkan: onBatalkan,
      );
    }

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
          // Umpan balik saat pindah halaman / filter (data lama tetap terlihat).
          SizedBox(
            height: 3,
            child: vm.sedangMemuat && vm.daftar.isNotEmpty
                ? const LinearProgressIndicator()
                : null,
          ),
          isi,
          if (vm.daftar.isNotEmpty) ...[
            const Divider(),
            _Paginasi(vm: vm, onHalaman: onHalaman),
          ],
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// TABEL (layar lebar). Kolom memakai flex agar selalu penuh 100% lebar.
// -----------------------------------------------------------------------------

class _Tabel extends StatelessWidget {
  final List<TransaksiModel> daftar;
  final ValueChanged<TransaksiModel> onLihat;
  final ValueChanged<TransaksiModel> onStruk;
  final ValueChanged<TransaksiModel> onBatalkan;

  const _Tabel({
    required this.daftar,
    required this.onLihat,
    required this.onStruk,
    required this.onBatalkan,
  });

  static const double _lebarAksi = 112;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final TextStyle? gayaHeader = tema.dataTableTheme.headingTextStyle;

    Widget sel(int flex, Widget anak) =>
        Expanded(flex: flex, child: Padding(
          padding: const EdgeInsets.only(right: AppSpacing.s3),
          child: anak,
        ));

    Widget header(String teks, {TextAlign rata = TextAlign.left}) =>
        Text(teks.toUpperCase(), style: gayaHeader, textAlign: rata);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ---- Header kolom
        Container(
          color: tema.colorScheme.surfaceContainerLow,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s4,
            vertical: AppSpacing.s3,
          ),
          child: Row(
            children: [
              sel(3, header('No. Transaksi')),
              sel(2, header('Kunjungan')),
              sel(2, header('Metode')),
              sel(3, header('Waktu Bayar')),
              sel(2, header('Total', rata: TextAlign.right)),
              sel(2, header('Status')),
              SizedBox(
                width: _lebarAksi,
                child: header('Aksi', rata: TextAlign.right),
              ),
            ],
          ),
        ),
        const Divider(),

        // ---- Baris data
        for (int i = 0; i < daftar.length; i++) ...[
          _BarisTabel(
            t: daftar[i],
            onLihat: onLihat,
            onStruk: onStruk,
            onBatalkan: onBatalkan,
            lebarAksi: _lebarAksi,
          ),
          if (i < daftar.length - 1) const Divider(),
        ],
      ],
    );
  }
}

class _BarisTabel extends StatelessWidget {
  final TransaksiModel t;
  final ValueChanged<TransaksiModel> onLihat;
  final ValueChanged<TransaksiModel> onStruk;
  final ValueChanged<TransaksiModel> onBatalkan;
  final double lebarAksi;

  const _BarisTabel({
    required this.t,
    required this.onLihat,
    required this.onStruk,
    required this.onBatalkan,
    required this.lebarAksi,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final String? catatan = t.catatan;

    Widget sel(int flex, Widget anak) => Expanded(
          flex: flex,
          child: Padding(
            padding: const EdgeInsets.only(right: AppSpacing.s3),
            child: anak,
          ),
        );

    return InkWell(
      onTap: () => onLihat(t),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s4,
          vertical: AppSpacing.s3,
        ),
        child: Row(
          children: [
            sel(
              3,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.noTransaksi.toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.titleSmall,
                  ),
                  if (catatan != null && catatan.isNotEmpty)
                    Text(
                      catatan,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.bodySmall,
                    ),
                ],
              ),
            ),
            sel(2, Text('Kunjungan #${t.kunjunganId}')),
            sel(2, Align(
              alignment: Alignment.centerLeft,
              child: _BadgeMetode(metode: t.metodeBayar.toString()),
            )),
            sel(3, Text(_waktu(t.waktuBayar))),
            sel(
              2,
              Text(
                _rupiah(_keDouble(t.total)),
                textAlign: TextAlign.right,
                style: tema.textTheme.titleSmall,
              ),
            ),
            sel(2, Align(
              alignment: Alignment.centerLeft,
              child: _BadgeStatus(status: t.status.toString()),
            )),
            SizedBox(
              width: lebarAksi,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: 'Lihat detail ${t.noTransaksi}',
                    icon: const Icon(Icons.visibility_outlined),
                    onPressed: () => onLihat(t),
                  ),
                  _MenuLainnya(
                    t: t,
                    onStruk: onStruk,
                    onBatalkan: onBatalkan,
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

// -----------------------------------------------------------------------------
// DAFTAR KARTU (layar sempit)
// -----------------------------------------------------------------------------

class _DaftarKartu extends StatelessWidget {
  final List<TransaksiModel> daftar;
  final ValueChanged<TransaksiModel> onLihat;
  final ValueChanged<TransaksiModel> onStruk;
  final ValueChanged<TransaksiModel> onBatalkan;

  const _DaftarKartu({
    required this.daftar,
    required this.onLihat,
    required this.onStruk,
    required this.onBatalkan,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Column(
      children: [
        for (int i = 0; i < daftar.length; i++) ...[
          InkWell(
            onTap: () => onLihat(daftar[i]),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.s4,
                AppSpacing.s3,
                AppSpacing.s2,
                AppSpacing.s3,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          daftar[i].noTransaksi.toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tema.textTheme.titleSmall,
                        ),
                      ),
                      _BadgeStatus(status: daftar[i].status.toString()),
                      _MenuLainnya(
                        t: daftar[i],
                        onStruk: onStruk,
                        onBatalkan: onBatalkan,
                      ),
                    ],
                  ),
                  Text(
                    '${_waktu(daftar[i].waktuBayar)} · Kunjungan #${daftar[i].kunjunganId}',
                    style: tema.textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.s2),
                    child: Row(
                      children: [
                        _BadgeMetode(metode: daftar[i].metodeBayar.toString()),
                        const Spacer(),
                        Text(
                          _rupiah(_keDouble(daftar[i].total)),
                          style: tema.textTheme.titleMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (i < daftar.length - 1) const Divider(),
        ],
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// MENU TITIK TIGA (Struk, Batalkan)
// -----------------------------------------------------------------------------

class _MenuLainnya extends StatelessWidget {
  final TransaksiModel t;
  final ValueChanged<TransaksiModel> onStruk;
  final ValueChanged<TransaksiModel> onBatalkan;

  const _MenuLainnya({
    required this.t,
    required this.onStruk,
    required this.onBatalkan,
  });

  @override
  Widget build(BuildContext context) {
    final bool bisaBatal = t.status.toString().toLowerCase() == 'lunas';

    return PopupMenuButton<String>(
      tooltip: 'Aksi lainnya untuk ${t.noTransaksi}',
      icon: const Icon(Icons.more_vert),
      onSelected: (pilihan) {
        if (pilihan == 'struk') {
          onStruk(t);
        } else if (pilihan == 'batal') {
          onBatalkan(t);
        }
      },
      itemBuilder: (context) => [
        const PopupMenuItem(
          value: 'struk',
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.receipt_outlined),
            title: Text('Lihat struk'),
          ),
        ),
        // Aksi berbahaya dipisah & berwarna merah; hanya untuk transaksi lunas.
        if (bisaBatal) ...[
          const PopupMenuDivider(),
          const PopupMenuItem(
            value: 'batal',
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.block, color: AppColors.danger),
              title: Text(
                'Batalkan transaksi',
                style: TextStyle(color: AppColors.danger),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// FOOTER PAGINASI
// -----------------------------------------------------------------------------

class _Paginasi extends StatelessWidget {
  final StafTransaksiViewModel vm;
  final ValueChanged<int> onHalaman;

  const _Paginasi({required this.vm, required this.onHalaman});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final int sekarang = vm.halamanSekarang;
    final int terakhir = vm.halamanTerakhir < 1 ? 1 : vm.halamanTerakhir;

    final bool bisaMundur = sekarang > 1 && !vm.sedangMemuat;
    final bool bisaMaju = sekarang < terakhir && !vm.sedangMemuat;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s2,
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: AppSpacing.s1,
        children: [
          Text(
            'Halaman $sekarang dari $terakhir · Total ${vm.total} data',
            style: tema.textTheme.bodySmall,
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Tombol redup (disabled) di halaman batas.
              IconButton.outlined(
                tooltip: 'Halaman sebelumnya',
                icon: const Icon(Icons.chevron_left),
                onPressed: bisaMundur ? () => onHalaman(sekarang - 1) : null,
              ),
              const SizedBox(width: AppSpacing.s2),
              IconButton.outlined(
                tooltip: 'Halaman berikutnya',
                icon: const Icon(Icons.chevron_right),
                onPressed: bisaMaju ? () => onHalaman(sekarang + 1) : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// BADGE (status & metode): selalu ikon + teks, tidak hanya warna
// =============================================================================

class _Badge extends StatelessWidget {
  final String teks;
  final IconData ikon;
  final Color warna;

  const _Badge({required this.teks, required this.ikon, required this.warna});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: teks,
      child: ExcludeSemantics(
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
                teks,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: warna,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BadgeStatus extends StatelessWidget {
  final String status;

  const _BadgeStatus({required this.status});

  @override
  Widget build(BuildContext context) {
    if (status.toLowerCase() == 'batal') {
      return const _Badge(
        teks: 'Batal',
        ikon: Icons.cancel_outlined,
        warna: AppColors.danger,
      );
    }
    return const _Badge(
      teks: 'Lunas',
      ikon: Icons.check_circle_outline,
      warna: AppColors.success,
    );
  }
}

class _BadgeMetode extends StatelessWidget {
  final String metode;

  const _BadgeMetode({required this.metode});

  @override
  Widget build(BuildContext context) {
    switch (metode.toLowerCase()) {
      case 'transfer':
        return _Badge(
          teks: 'Transfer',
          ikon: Icons.account_balance_outlined,
          warna: AppColors.slate[600]!,
        );
      case 'qris':
        return const _Badge(
          teks: 'QRIS',
          ikon: Icons.qr_code_2,
          warna: AppColors.info,
        );
      default:
        return _Badge(
          teks: 'Tunai',
          ikon: Icons.payments_outlined,
          warna: AppColors.pink[600]!,
        );
    }
  }
}

// =============================================================================
// KEADAAN KOSONG / ERROR
// =============================================================================

class _KeadaanKosong extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String label;
  final IconData ikonTombol;
  final VoidCallback onTekan;

  const _KeadaanKosong({
    required this.ikon,
    required this.judul,
    required this.pesan,
    required this.label,
    required this.ikonTombol,
    required this.onTekan,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s6,
        vertical: AppSpacing.s12,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: tema.colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  ikon,
                  size: 36,
                  color: tema.colorScheme.onPrimaryContainer,
                ),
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
              const SizedBox(height: AppSpacing.s4),
              OutlinedButton.icon(
                onPressed: onTekan,
                icon: Icon(ikonTombol),
                label: Text(label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// SKELETON LOADER (mengikuti bentuk tabel / kartu agar tidak "loncat")
// =============================================================================

class _Skeleton extends StatefulWidget {
  final bool desktop;

  const _Skeleton({required this.desktop});

  @override
  State<_Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<_Skeleton>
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

  Widget _batang({double? lebar, double tinggi = 14}) {
    return Container(
      width: lebar,
      height: tinggi,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: AppRadius.smAll,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Memuat data transaksi',
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.45, end: 1).animate(_kontrol),
          child: Column(
            children: [
              for (int i = 0; i < 6; i++) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s4,
                    vertical: AppSpacing.s4,
                  ),
                  child: widget.desktop
                      ? Row(
                          children: [
                            Expanded(flex: 3, child: _batang(lebar: 120)),
                            const SizedBox(width: AppSpacing.s3),
                            Expanded(flex: 2, child: _batang(lebar: 80)),
                            const SizedBox(width: AppSpacing.s3),
                            Expanded(flex: 2, child: _batang(lebar: 70)),
                            const SizedBox(width: AppSpacing.s3),
                            Expanded(flex: 3, child: _batang(lebar: 110)),
                            const SizedBox(width: AppSpacing.s3),
                            Expanded(flex: 2, child: _batang(lebar: 80)),
                            const SizedBox(width: AppSpacing.s3),
                            Expanded(flex: 2, child: _batang(lebar: 60)),
                            const SizedBox(width: AppSpacing.s3),
                            _batang(lebar: 100),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _batang(lebar: 160, tinggi: 16),
                            const SizedBox(height: AppSpacing.s2),
                            _batang(lebar: 220),
                            const SizedBox(height: AppSpacing.s2),
                            _batang(lebar: 100),
                          ],
                        ),
                ),
                if (i < 5) const Divider(),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// FUNGSI BANTU FORMAT
// =============================================================================

/// Mengubah nilai apa pun (num / String / null) menjadi double.
double _keDouble(dynamic nilai) {
  if (nilai is num) {
    return nilai.toDouble();
  }
  if (nilai is String) {
    return double.tryParse(nilai) ?? 0;
  }
  return 0;
}

/// 1250000 -> "Rp 1.250.000"
String _rupiah(double angka) {
  final String digit = angka.round().abs().toString();
  final StringBuffer hasil = StringBuffer();

  for (int i = 0; i < digit.length; i++) {
    final int sisa = digit.length - i;
    hasil.write(digit[i]);
    if (sisa > 1 && sisa % 3 == 1) {
      hasil.write('.');
    }
  }

  return '${angka < 0 ? '-' : ''}Rp $hasil';
}

/// DateTime / String ISO -> "02 Des 2026, 14:30". Kosong -> "-".
String _waktu(dynamic nilai) {
  DateTime? w;
  if (nilai is DateTime) {
    w = nilai;
  } else if (nilai is String) {
    w = DateTime.tryParse(nilai);
  }
  if (w == null) {
    return '-';
  }

  const List<String> bulan = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];
  String dua(int n) => n.toString().padLeft(2, '0');

  return '${dua(w.day)} ${bulan[w.month - 1]} ${w.year}, ${dua(w.hour)}:${dua(w.minute)}';
}