import 'dart:async';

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
// MetodeKbModel            : int id, String namaMetode, double harga
//
// MetodeKbViewModel extends BaseViewModel:
//   List<MetodeKbModel> daftar
//   int halamanSekarang, halamanTerakhir, perHalaman, total
//   Future<void> muat({int halaman = 1, String cari = ''})  // pakai jalankan()
//   Future<bool> hapus(int id)                              // pakai kirim()
//
// Dari BaseViewModel dipakai: sedangMemuat, sedangMenyimpan, adaError, pesanError.
//
// Pola halaman mengikuti CRUD_DESIGN.md:
//   header -> 4 kartu KPI -> pencarian -> tabel full-width -> footer paginasi.
// =============================================================================

/// Halaman daftar Metode KB (peran Admin).
class AdminMetodeKbIndex extends StatelessWidget {
  const AdminMetodeKbIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<MetodeKbViewModel>(
      create: (_) => MetodeKbViewModel()..muat(),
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

// Warna pastel kartu KPI (CRUD_DESIGN.md bagian 3B).
const Color _skyBg = Color(0xFFE0F2FE);
const Color _skyFg = Color(0xFF0284C7);
const Color _emeraldBg = Color(0xFFD1FAE5);
const Color _emeraldFg = Color(0xFF059669);
const Color _amberBg = Color(0xFFFEF3C7);
const Color _amberFg = Color(0xFFB45309);

// =============================================================================
// ISI HALAMAN
// =============================================================================

class _IsiHalaman extends StatefulWidget {
  const _IsiHalaman();

  @override
  State<_IsiHalaman> createState() => _IsiHalamanState();
}

class _IsiHalamanState extends State<_IsiHalaman> {
  final TextEditingController _kolomCari = TextEditingController();
  Timer? _tunda;
  String _cari = '';

  @override
  void dispose() {
    _tunda?.cancel();
    _kolomCari.dispose();
    super.dispose();
  }

  /// Pencarian ditunda 400 ms agar tidak memanggil API di setiap ketikan.
  void _saatCariBerubah(MetodeKbViewModel vm, String teks) {
    _tunda?.cancel();
    setState(() {}); // memperbarui tombol hapus teks
    _tunda = Timer(const Duration(milliseconds: 400), () {
      _cari = teks.trim();
      vm.muat(halaman: 1, cari: _cari);
    });
  }

  void _bersihkanCari(MetodeKbViewModel vm) {
    _kolomCari.clear();
    _cari = '';
    setState(() {});
    vm.muat(halaman: 1, cari: '');
  }

  Future<void> _hapus(MetodeKbViewModel vm, MetodeKbModel item) async {
    final bool yakin =
        await Notifier.konfirmasiHapus(context, nama: item.namaMetode);
    if (!yakin || !mounted) {
      return;
    }

    final bool berhasil = await vm.hapus(item.id);
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Metode KB "${item.namaMetode}" dihapus.');
      // Jika halaman ini jadi kosong, mundur satu halaman.
      int halaman = vm.halamanSekarang;
      if (vm.daftar.length <= 1 && halaman > 1) {
        halaman = halaman - 1;
      }
      await vm.muat(halaman: halaman, cari: _cari);
    } else {
      // 409 = masih dipakai transaksi / pelayanan KB.
      Notifier.gagal(context, vm.pesanError ?? 'Data gagal dihapus.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<MetodeKbViewModel>(
      builder: (context, vm, _) {
        return RefreshIndicator(
          onRefresh: () => vm.muat(halaman: vm.halamanSekarang, cari: _cari),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: AppContainer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _Header(),
                  const SizedBox(height: AppSpacing.s6),
                  _BarisKpi(vm: vm),
                  const SizedBox(height: AppSpacing.s6),
                  _KolomPencarian(
                    kontroler: _kolomCari,
                    saatBerubah: (t) => _saatCariBerubah(vm, t),
                    saatBersihkan: () => _bersihkanCari(vm),
                  ),
                  const SizedBox(height: AppSpacing.s4),
                  _KartuData(
                    vm: vm,
                    sedangMencari: _cari.isNotEmpty,
                    saatHapus: (item) => _hapus(vm, item),
                    saatCobaLagi: () =>
                        vm.muat(halaman: vm.halamanSekarang, cari: _cari),
                  ),
                  const SizedBox(height: AppSpacing.s4),
                  _FooterPaginasi(
                    vm: vm,
                    saatPindah: (h) => vm.muat(halaman: h, cari: _cari),
                  ),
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
// A. HEADER
// =============================================================================

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget judul = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Metode KB',
            style: tema.textTheme.headlineMedium,
          ),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Kelola daftar metode kontrasepsi beserta harga layanannya.',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    final Widget tombol = FilledButton.icon(
      onPressed: () => context.go(AppRoutes.adminMetodeKbCreate),
      icon: const Icon(Icons.add),
      label: const Text('Tambah Metode KB'),
    );

    // Layar sempit: judul di atas, tombol selebar layar di bawahnya.
    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          judul,
          const SizedBox(height: AppSpacing.s4),
          tombol,
        ],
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
  final MetodeKbViewModel vm;

  const _BarisKpi({required this.vm});

  @override
  Widget build(BuildContext context) {
    final bool memuat = vm.sedangMemuat && vm.daftar.isEmpty;

    // Ringkasan dihitung dari data yang sedang dimuat.
    int sudahDiatur = 0;
    double tertinggi = 0;
    for (final item in vm.daftar) {
      if (item.harga > 0) {
        sudahDiatur++;
      }
      if (item.harga > tertinggi) {
        tertinggi = item.harga;
      }
    }
    final int belumDiatur = vm.daftar.length - sudahDiatur;

    final List<_KpiData> kartu = [
      _KpiData(
        label: 'Total Metode',
        nilai: '${vm.total}',
        ikon: Icons.family_restroom_outlined,
        latar: _skyBg,
        warnaIkon: _skyFg,
      ),
      _KpiData(
        label: 'Harga Sudah Diatur',
        nilai: '$sudahDiatur',
        ikon: Icons.check_circle_outline,
        latar: _emeraldBg,
        warnaIkon: _emeraldFg,
      ),
      _KpiData(
        label: 'Harga Belum Diatur',
        nilai: '$belumDiatur',
        ikon: Icons.pending_outlined,
        latar: _amberBg,
        warnaIkon: _amberFg,
      ),
      _KpiData(
        label: 'Harga Tertinggi',
        nilai: tertinggi > 0 ? _rupiah(tertinggi) : '-',
        ikon: Icons.trending_up,
        latar: AppColors.pink[100]!,
        warnaIkon: AppColors.pink[600]!,
      ),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        // 4 kolom (desktop) / 2 kolom (tablet & ponsel lebar) / 1 kolom.
        int kolom = 1;
        if (c.maxWidth >= 900) {
          kolom = 4;
        } else if (c.maxWidth >= 480) {
          kolom = 2;
        }
        const double jarak = AppSpacing.s4;
        final double lebar = (c.maxWidth - jarak * (kolom - 1)) / kolom;

        return Wrap(
          spacing: jarak,
          runSpacing: jarak,
          children: [
            for (final k in kartu)
              SizedBox(
                width: lebar,
                child: _KartuKpi(data: k, memuat: memuat),
              ),
          ],
        );
      },
    );
  }
}

class _KpiData {
  final String label;
  final String nilai;
  final IconData ikon;
  final Color latar;
  final Color warnaIkon;

  const _KpiData({
    required this.label,
    required this.nilai,
    required this.ikon,
    required this.latar,
    required this.warnaIkon,
  });
}

class _KartuKpi extends StatelessWidget {
  final _KpiData data;
  final bool memuat;

  const _KartuKpi({required this.data, required this.memuat});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      container: true,
      label: '${data.label}: ${memuat ? 'sedang dimuat' : data.nilai}',
      child: ExcludeSemantics(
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
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: data.latar,
                  borderRadius: AppRadius.lgAll,
                ),
                child: Icon(data.ikon, color: data.warnaIkon),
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
                    const SizedBox(height: AppSpacing.s1),
                    if (memuat)
                      const _Skeleton(lebar: 56, tinggi: 24)
                    else
                      Text(
                        data.nilai,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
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
// C. PENCARIAN
// =============================================================================

class _KolomPencarian extends StatelessWidget {
  final TextEditingController kontroler;
  final ValueChanged<String> saatBerubah;
  final VoidCallback saatBersihkan;

  const _KolomPencarian({
    required this.kontroler,
    required this.saatBerubah,
    required this.saatBersihkan,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: kontroler,
      onChanged: saatBerubah,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari nama metode KB...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: kontroler.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Hapus pencarian',
                icon: const Icon(Icons.close),
                onPressed: saatBersihkan,
              ),
      ),
    );
  }
}

// =============================================================================
// D. KARTU DATA (tabel / kartu mobile + state loading, error, kosong)
// =============================================================================

class _KartuData extends StatelessWidget {
  final MetodeKbViewModel vm;
  final bool sedangMencari;
  final void Function(MetodeKbModel) saatHapus;
  final VoidCallback saatCobaLagi;

  const _KartuData({
    required this.vm,
    required this.sedangMencari,
    required this.saatHapus,
    required this.saatCobaLagi,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool memuatAwal = vm.sedangMemuat && vm.daftar.isEmpty;
    final bool tabel = !context.isMobile;

    Widget isi;
    if (memuatAwal) {
      isi = _SkeletonDaftar(tabel: tabel);
    } else if (vm.adaError && vm.daftar.isEmpty) {
      isi = _KeadaanKosong(
        ikon: Icons.cloud_off_outlined,
        judul: 'Data gagal dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        aksi: OutlinedButton.icon(
          onPressed: saatCobaLagi,
          icon: const Icon(Icons.refresh),
          label: const Text('Coba lagi'),
        ),
      );
    } else if (vm.daftar.isEmpty) {
      isi = _KeadaanKosong(
        ikon: sedangMencari
            ? Icons.search_off_outlined
            : Icons.family_restroom_outlined,
        judul: sedangMencari ? 'Tidak ada hasil' : 'Belum ada metode KB',
        pesan: sedangMencari
            ? 'Coba kata kunci lain.'
            : 'Tambahkan metode KB pertama dengan tombol di kanan atas.',
      );
    } else if (tabel) {
      isi = _Tabel(vm: vm, saatHapus: saatHapus);
    } else {
      isi = _DaftarKartu(vm: vm, saatHapus: saatHapus);
    }

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Indikator tipis saat memuat ulang / menghapus (data lama tetap tampil).
          SizedBox(
            height: 3,
            child: (vm.sibuk && !memuatAwal)
                ? const LinearProgressIndicator()
                : null,
          ),
          isi,
        ],
      ),
    );
  }
}

// ---- Tabel (layar >= md) ----------------------------------------------------

class _Tabel extends StatelessWidget {
  final MetodeKbViewModel vm;
  final void Function(MetodeKbModel) saatHapus;

  const _Tabel({required this.vm, required this.saatHapus});

  static const double _lebarAksi = 152;
  static const double _lebarNo = 56;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final int perHalaman = vm.perHalaman > 0 ? vm.perHalaman : vm.daftar.length;
    final int awal = (vm.halamanSekarang - 1) * perHalaman;

    final TextStyle? gayaHeader = tema.textTheme.labelMedium?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: 0.6,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ---- Baris judul kolom
        Container(
          color: tema.colorScheme.surfaceContainerLow,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s4,
            vertical: AppSpacing.s3,
          ),
          child: Row(
            children: [
              SizedBox(width: _lebarNo, child: Text('NO', style: gayaHeader)),
              Expanded(flex: 4, child: Text('NAMA METODE', style: gayaHeader)),
              Expanded(flex: 2, child: Text('HARGA', style: gayaHeader)),
              Expanded(flex: 2, child: Text('STATUS HARGA', style: gayaHeader)),
              SizedBox(
                width: _lebarAksi,
                child: Text('AKSI', textAlign: TextAlign.right, style: gayaHeader),
              ),
            ],
          ),
        ),
        const Divider(),

        // ---- Baris data
        for (int i = 0; i < vm.daftar.length; i++) ...[
          _BarisTabel(
            nomor: awal + i + 1,
            item: vm.daftar[i],
            lebarAksi: _lebarAksi,
            lebarNo: _lebarNo,
            saatHapus: () => saatHapus(vm.daftar[i]),
          ),
          if (i < vm.daftar.length - 1) const Divider(),
        ],
      ],
    );
  }
}

class _BarisTabel extends StatelessWidget {
  final int nomor;
  final MetodeKbModel item;
  final double lebarAksi;
  final double lebarNo;
  final VoidCallback saatHapus;

  const _BarisTabel({
    required this.nomor,
    required this.item,
    required this.lebarAksi,
    required this.lebarNo,
    required this.saatHapus,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final String id = item.id.toString();

    return InkWell(
      onTap: () => context.go(AppRoutes.toAdminMetodeKbShow(id)),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s4,
          vertical: AppSpacing.s2,
        ),
        child: Row(
          children: [
            SizedBox(
              width: lebarNo,
              child: Text('$nomor', style: tema.textTheme.bodySmall),
            ),
            Expanded(
              flex: 4,
              child: Text(
                item.namaMetode,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tema.textTheme.titleSmall,
              ),
            ),
            Expanded(
              flex: 2,
              child: Text(
                item.harga > 0 ? _rupiah(item.harga) : '-',
                style: tema.textTheme.bodyMedium,
              ),
            ),
            Expanded(
              flex: 2,
              child: Align(
                alignment: Alignment.centerLeft,
                child: _BadgeHarga(harga: item.harga),
              ),
            ),
            SizedBox(
              width: lebarAksi,
              child: _TombolAksi(id: id, nama: item.namaMetode, saatHapus: saatHapus),
            ),
          ],
        ),
      ),
    );
  }
}

// ---- Kartu (layar < md) -----------------------------------------------------

class _DaftarKartu extends StatelessWidget {
  final MetodeKbViewModel vm;
  final void Function(MetodeKbModel) saatHapus;

  const _DaftarKartu({required this.vm, required this.saatHapus});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < vm.daftar.length; i++) ...[
          InkWell(
            onTap: () => context.go(
              AppRoutes.toAdminMetodeKbShow(vm.daftar[i].id.toString()),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.s4,
                AppSpacing.s3,
                AppSpacing.s2,
                AppSpacing.s3,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          vm.daftar[i].namaMetode,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: tema.textTheme.titleSmall,
                        ),
                        const SizedBox(height: AppSpacing.s1),
                        Text(
                          vm.daftar[i].harga > 0
                              ? _rupiah(vm.daftar[i].harga)
                              : 'Harga belum diatur',
                          style: tema.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: AppSpacing.s2),
                        _BadgeHarga(harga: vm.daftar[i].harga),
                      ],
                    ),
                  ),
                  // Hanya menu titik tiga di ponsel agar tidak sesak.
                  _MenuLainnya(
                    id: vm.daftar[i].id.toString(),
                    nama: vm.daftar[i].namaMetode,
                    saatHapus: () => saatHapus(vm.daftar[i]),
                    lengkap: true,
                  ),
                ],
              ),
            ),
          ),
          if (i < vm.daftar.length - 1) const Divider(),
        ],
      ],
    );
  }
}

// ---- Komponen kecil bersama -------------------------------------------------

/// Badge status harga. Tidak hanya warna: ada ikon dan teks.
class _BadgeHarga extends StatelessWidget {
  final double harga;

  const _BadgeHarga({required this.harga});

  @override
  Widget build(BuildContext context) {
    final bool diatur = harga > 0;
    final Color latar = diatur ? _emeraldBg : _amberBg;
    final Color warna = diatur ? const Color(0xFF047857) : _amberFg;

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
            diatur ? 'Sudah diatur' : 'Belum diatur',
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

/// Ikon Mata, Pensil, dan titik tiga (hapus) untuk layar lebar.
class _TombolAksi extends StatelessWidget {
  final String id;
  final String nama;
  final VoidCallback saatHapus;

  const _TombolAksi({
    required this.id,
    required this.nama,
    required this.saatHapus,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        IconButton(
          tooltip: 'Lihat detail $nama',
          icon: const Icon(Icons.visibility_outlined),
          onPressed: () => context.go(AppRoutes.toAdminMetodeKbShow(id)),
        ),
        IconButton(
          tooltip: 'Ubah $nama',
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => context.go(AppRoutes.toAdminMetodeKbEdit(id)),
        ),
        _MenuLainnya(id: id, nama: nama, saatHapus: saatHapus),
      ],
    );
  }
}

/// Menu titik tiga. [lengkap] true -> berisi Lihat, Ubah, Hapus (ponsel).
class _MenuLainnya extends StatelessWidget {
  final String id;
  final String nama;
  final VoidCallback saatHapus;
  final bool lengkap;

  const _MenuLainnya({
    required this.id,
    required this.nama,
    required this.saatHapus,
    this.lengkap = false,
  });

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Opsi lainnya untuk $nama',
      icon: const Icon(Icons.more_vert),
      onSelected: (pilihan) {
        if (pilihan == 'lihat') {
          context.go(AppRoutes.toAdminMetodeKbShow(id));
        } else if (pilihan == 'ubah') {
          context.go(AppRoutes.toAdminMetodeKbEdit(id));
        } else if (pilihan == 'hapus') {
          saatHapus();
        }
      },
      itemBuilder: (_) => [
        if (lengkap)
          const PopupMenuItem(
            value: 'lihat',
            child: ListTile(
              leading: Icon(Icons.visibility_outlined),
              title: Text('Lihat detail'),
              contentPadding: EdgeInsets.zero,
            ),
          ),
        if (lengkap)
          const PopupMenuItem(
            value: 'ubah',
            child: ListTile(
              leading: Icon(Icons.edit_outlined),
              title: Text('Ubah'),
              contentPadding: EdgeInsets.zero,
            ),
          ),
        const PopupMenuItem(
          value: 'hapus',
          child: ListTile(
            leading: Icon(Icons.delete_outline, color: AppColors.danger),
            title: Text('Hapus', style: TextStyle(color: AppColors.danger)),
            contentPadding: EdgeInsets.zero,
          ),
        ),
      ],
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
  final Widget? aksi;

  const _KeadaanKosong({
    required this.ikon,
    required this.judul,
    required this.pesan,
    this.aksi,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s4,
          vertical: AppSpacing.s12,
        ),
        child: Column(
          children: [
            Icon(ikon, size: 48, color: tema.colorScheme.onSurfaceVariant),
            const SizedBox(height: AppSpacing.s3),
            Text(judul, style: tema.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.s1),
            Text(
              pesan,
              textAlign: TextAlign.center,
              style: tema.textTheme.bodyMedium
                  ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
            if (aksi != null) ...[
              const SizedBox(height: AppSpacing.s4),
              aksi!,
            ],
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// SKELETON LOADER (berdenyut pelan, bentuk mengikuti tabel / kartu)
// =============================================================================

class _SkeletonDaftar extends StatelessWidget {
  final bool tabel;

  const _SkeletonDaftar({required this.tabel});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Memuat data',
      child: ExcludeSemantics(
        child: Column(
          children: [
            for (int i = 0; i < 6; i++) ...[
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s4,
                  vertical: AppSpacing.s4,
                ),
                child: tabel
                    ? const Row(
                        children: [
                          _Skeleton(lebar: 24, tinggi: 14),
                          SizedBox(width: AppSpacing.s8),
                          Expanded(flex: 4, child: _Skeleton(tinggi: 14)),
                          SizedBox(width: AppSpacing.s6),
                          Expanded(flex: 2, child: _Skeleton(tinggi: 14)),
                          SizedBox(width: AppSpacing.s6),
                          Expanded(flex: 2, child: _Skeleton(tinggi: 22)),
                          SizedBox(width: AppSpacing.s6),
                          _Skeleton(lebar: 96, tinggi: 14),
                        ],
                      )
                    : const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Skeleton(lebar: 160, tinggi: 16),
                          SizedBox(height: AppSpacing.s2),
                          _Skeleton(lebar: 100, tinggi: 14),
                          SizedBox(height: AppSpacing.s2),
                          _Skeleton(lebar: 90, tinggi: 22),
                        ],
                      ),
              ),
              if (i < 5) const Divider(),
            ],
          ],
        ),
      ),
    );
  }
}

class _Skeleton extends StatefulWidget {
  final double? lebar;
  final double tinggi;

  const _Skeleton({this.lebar, required this.tinggi});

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

  @override
  Widget build(BuildContext context) {
    final Color warna = Theme.of(context).colorScheme.surfaceContainerHighest;

    return FadeTransition(
      opacity: Tween<double>(begin: 0.45, end: 1).animate(_kontrol),
      child: Container(
        width: widget.lebar,
        height: widget.tinggi,
        decoration: BoxDecoration(
          color: warna,
          borderRadius: AppRadius.smAll,
        ),
      ),
    );
  }
}

// =============================================================================
// E. FOOTER PAGINASI
// =============================================================================

class _FooterPaginasi extends StatelessWidget {
  final MetodeKbViewModel vm;
  final void Function(int halaman) saatPindah;

  const _FooterPaginasi({required this.vm, required this.saatPindah});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    // Tidak ada data -> footer disembunyikan (state kosong sudah menjelaskan).
    if (vm.daftar.isEmpty) {
      return const SizedBox.shrink();
    }

    final bool bisaMundur = vm.halamanSekarang > 1 && !vm.sibuk;
    final bool bisaMaju =
        vm.halamanSekarang < vm.halamanTerakhir && !vm.sibuk;

    final Widget info = Text(
      'Halaman ${vm.halamanSekarang} dari ${vm.halamanTerakhir} '
      '· Total ${vm.total} data',
      style: tema.textTheme.bodySmall,
    );

    final Widget navigasi = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.outlined(
          tooltip: 'Halaman sebelumnya',
          icon: const Icon(Icons.chevron_left),
          onPressed: bisaMundur
              ? () => saatPindah(vm.halamanSekarang - 1)
              : null,
        ),
        const SizedBox(width: AppSpacing.s2),
        IconButton.outlined(
          tooltip: 'Halaman berikutnya',
          icon: const Icon(Icons.chevron_right),
          onPressed:
              bisaMaju ? () => saatPindah(vm.halamanSekarang + 1) : null,
        ),
      ],
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(child: info),
        navigasi,
      ],
    );
  }
}