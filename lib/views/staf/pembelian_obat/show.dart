import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/detail_pembelian_obat_model.dart';
import '../../../models/pembelian_obat_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/staf/pembelian_obat_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// HALAMAN: DETAIL PEMBELIAN OBAT (PERAN STAF)
// Route: AppRoutes.stafPembelianObatShow  ->  /staf/pembelian-obat/:id
// =============================================================================
//
// KONTRAK VIEW MODEL
// File ini mengharapkan `PembelianObatViewModel` (extends BaseViewModel) punya:
//
//   PembelianObatModel? get item;          // data yang sedang dilihat
//   Future<void> muatDetail(int id);       // GET /staf/pembelian-obat/{id}
//                                          // (header + detail[] bersama)
//   Future<bool> hapus(int id);            // true = berhasil (pakai kirim() di VM)
//
// KONTRAK MODEL
// Dibaca HANYA lewat fungsi di bagian "ADAPTER MODEL" di bawah.
//   PembelianObatModel       : id, noFaktur, tanggal, catatan
//   DetailPembelianObatModel : obatId, jumlah, hargaBeli
// Data tambahan dari view model (bukan dari model): namaSupplierItem,
// namaPencatatItem, totalHargaItem, daftarDetail, namaObatDari(obatId).

// =============================================================================
// ADAPTER MODEL (satu-satunya tempat yang menyentuh properti model)
// =============================================================================

int _idItem(PembelianObatModel m) => m.id;

String _teksFaktur(PembelianObatModel m) {
  final String? faktur = m.noFaktur;
  if (faktur == null || faktur.trim().isEmpty) {
    return 'Tanpa no. faktur';
  }
  return faktur.trim();
}

String _teksOpsional(String? nilai) {
  if (nilai == null || nilai.trim().isEmpty) {
    return '-';
  }
  return nilai.trim();
}

String _teksSupplier(PembelianObatViewModel vm) =>
    _teksOpsional(vm.namaSupplierItem);
String _teksPencatat(PembelianObatViewModel vm) =>
    _teksOpsional(vm.namaPencatatItem);
String _teksCatatan(PembelianObatModel m) => _teksOpsional(m.catatan);
Object? _nilaiTanggal(PembelianObatModel m) => m.tanggal;
List<DetailPembelianObatModel> _daftarDetail(PembelianObatViewModel vm) =>
    vm.daftarDetail;

String _namaObat(PembelianObatViewModel vm, DetailPembelianObatModel d) {
  final String? nama = vm.namaObatDari(d.obatId);
  if (nama == null || nama.trim().isEmpty) {
    return 'Obat #${d.obatId}';
  }
  return nama.trim();
}

num _jumlah(DetailPembelianObatModel d) => d.jumlah;
num _hargaBeli(DetailPembelianObatModel d) => d.hargaBeli;
num _subtotal(DetailPembelianObatModel d) => d.jumlah * d.hargaBeli;

/// Total pembelian: pakai nilai dari server bila ada, jika tidak hitung sendiri.
num _totalPembelian(PembelianObatViewModel vm) {
  final num? dariServer = vm.totalHargaItem;
  if (dariServer != null) {
    return dariServer;
  }
  num total = 0;
  for (final d in _daftarDetail(vm)) {
    total = total + _subtotal(d);
  }
  return total;
}

num _totalUnit(PembelianObatViewModel vm) {
  num total = 0;
  for (final d in _daftarDetail(vm)) {
    total = total + _jumlah(d);
  }
  return total;
}

// =============================================================================
// FUNGSI BANTU FORMAT
// =============================================================================

const List<String> _namaBulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

/// DateTime / "2026-11-30" -> "30 Nov 2026". Selain itu -> "-".
String _formatTanggal(Object? nilai) {
  DateTime? tgl;
  if (nilai is DateTime) {
    tgl = nilai;
  } else if (nilai is String) {
    tgl = DateTime.tryParse(nilai);
    if (tgl == null) {
      return nilai.isEmpty ? '-' : nilai;
    }
  }
  if (tgl == null) {
    return '-';
  }
  return '${tgl.day} ${_namaBulan[tgl.month - 1]} ${tgl.year}';
}

String _titikRibuan(String digit) {
  String hasil = '';
  for (int i = 0; i < digit.length; i++) {
    final int sisa = digit.length - i;
    hasil = hasil + digit[i];
    if (sisa > 1 && sisa % 3 == 1) {
      hasil = '$hasil.';
    }
  }
  return hasil;
}

String _rupiah(num nilai) {
  final int bulat = nilai.round();
  final String teks = _titikRibuan(bulat.abs().toString());
  return bulat < 0 ? '-Rp $teks' : 'Rp $teks';
}

String _angka(num nilai) => _titikRibuan(nilai.round().toString());

// Warna pastel kartu KPI (sesuai CRUD_DESIGN.md bagian 3.B).
const Color _skyLatar = Color(0xFFE0F2FE);
const Color _skyIkon = Color(0xFF0284C7);
const Color _emeraldLatar = Color(0xFFD1FAE5);
const Color _emeraldIkon = Color(0xFF059669);
const Color _amberLatar = Color(0xFFFEF3C7);
const Color _amberIkon = Color(0xFFD97706);

// =============================================================================
// PEMBUNGKUS: menyediakan view model untuk halaman ini
// =============================================================================

class StafPembelianObatShow extends StatelessWidget {
  final String id;

  const StafPembelianObatShow({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PembelianObatViewModel>(
      create: (_) => PembelianObatViewModel(),
      child: _HalamanShow(id: id),
    );
  }
}

// =============================================================================
// HALAMAN
// =============================================================================

class _HalamanShow extends StatefulWidget {
  final String id;

  const _HalamanShow({required this.id});

  @override
  State<_HalamanShow> createState() => _HalamanShowState();
}

class _HalamanShowState extends State<_HalamanShow> {
  /// true setelah pemuatan pertama selesai (berhasil atau gagal).
  bool _selesaiMuat = false;

  int? get _idAngka => int.tryParse(widget.id);

  @override
  void initState() {
    super.initState();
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
    final int? id = _idAngka;
    if (id == null) {
      setState(() {
        _selesaiMuat = true;
      });
      return;
    }
    await context.read<PembelianObatViewModel>().muatDetail(id);
    if (!mounted) {
      return;
    }
    setState(() {
      _selesaiMuat = true;
    });
  }

  void _kembali() => context.go(AppRoutes.stafPembelianObat);

  void _ubah() => context.go(AppRoutes.toStafPembelianObatEdit(widget.id));

  Future<void> _hapus(PembelianObatModel item) async {
    final vm = context.read<PembelianObatViewModel>();

    final bool yakin = await Notifier.konfirmasiHapus(
      context,
      nama: _teksFaktur(item),
    );
    if (!yakin || !mounted) {
      return;
    }

    final bool berhasil = await vm.hapus(_idItem(item));
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Pembelian ${_teksFaktur(item)} berhasil dihapus.');
      context.go(AppRoutes.stafPembelianObat);
    } else {
      // Mis. 409: stok hasil pembelian ini sudah terpakai.
      Notifier.gagal(context, vm.pesanError ?? 'Data gagal dihapus.');
      vm.bersihkanError();
    }
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PembelianObatViewModel>();
    final PembelianObatModel? item = vm.item;

    Widget isi;
    if (!_selesaiMuat) {
      isi = const _SkeletonDetail();
    } else if (_idAngka == null || item == null) {
      final bool tidakAda = _idAngka == null || (vm.error?.tidakDitemukan ?? false);
      isi = _KartuGagalMuat(
        judul: tidakAda ? 'Data pembelian tidak ditemukan' : 'Detail belum bisa dibuka',
        pesan: _idAngka == null
            ? 'Alamat halaman tidak valid.'
            : (vm.pesanError ?? 'Data pembelian gagal dimuat.'),
        bisaUlangi: !tidakAda,
        onUlangi: () {
          vm.bersihkanError();
          setState(() {
            _selesaiMuat = false;
          });
          _muat();
        },
        onKembali: _kembali,
      );
    } else {
      isi = _buatIsi(context, vm, item);
    }

    return RefreshIndicator(
      onRefresh: _muat,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buatHeader(context, vm, item),
              const SizedBox(height: AppSpacing.s6),
              isi,
            ],
          ),
        ),
      ),
    );
  }

  // ---- Header: judul + tombol aksi ------------------------------------------

  Widget _buatHeader(
    BuildContext context,
    PembelianObatViewModel vm,
    PembelianObatModel? item,
  ) {
    final tema = Theme.of(context);
    final bool bisaAksi = _selesaiMuat && item != null;
    final bool sibuk = vm.sedangMenyimpan;

    final Widget teks = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Detail Pembelian Obat', style: tema.textTheme.headlineSmall),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          bisaAksi
              ? 'Rincian faktur ${_teksFaktur(item)} dari ${_teksSupplier(vm)}.'
              : 'Rincian faktur pembelian obat dari supplier.',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    final Widget kembali = OutlinedButton.icon(
      onPressed: sibuk ? null : _kembali,
      icon: const Icon(Icons.arrow_back),
      label: const Text('Kembali'),
    );

    final Widget ubah = FilledButton.icon(
      onPressed: (bisaAksi && !sibuk) ? _ubah : null,
      icon: const Icon(Icons.edit_outlined),
      label: const Text('Ubah'),
    );

    final Widget hapus = OutlinedButton.icon(
      onPressed: (bisaAksi && !sibuk) ? () => _hapus(item) : null,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.danger,
        side: const BorderSide(color: AppColors.danger),
      ),
      icon: sibuk
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.danger),
            )
          : const Icon(Icons.delete_outline),
      label: Text(sibuk ? 'Menghapus...' : 'Hapus'),
    );

    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          teks,
          const SizedBox(height: AppSpacing.s4),
          ubah,
          const SizedBox(height: AppSpacing.s3),
          hapus,
          const SizedBox(height: AppSpacing.s3),
          kembali,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: teks),
        const SizedBox(width: AppSpacing.s4),
        Wrap(
          spacing: AppSpacing.s3,
          runSpacing: AppSpacing.s3,
          children: [kembali, hapus, ubah],
        ),
      ],
    );
  }

  // ---- Isi detail -------------------------------------------------------------

  Widget _buatIsi(BuildContext context, PembelianObatViewModel vm, PembelianObatModel item) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buatKpi(context, vm, item),
        const SizedBox(height: AppSpacing.s6),
        _buatInformasi(context, vm, item),
        const SizedBox(height: AppSpacing.s6),
        _buatKartuItem(context, vm, item),
        const SizedBox(height: AppSpacing.s6),
      ],
    );
  }

  // ---- Kartu KPI ---------------------------------------------------------------

  Widget _buatKpi(BuildContext context, PembelianObatViewModel vm, PembelianObatModel item) {
    final List<_KartuKpi> kartu = [
      _KartuKpi(
        label: 'Jenis Obat',
        nilai: _daftarDetail(vm).length.toString(),
        ikon: Icons.medication_outlined,
        latar: _skyLatar,
        warnaIkon: _skyIkon,
      ),
      _KartuKpi(
        label: 'Total Unit',
        nilai: _angka(_totalUnit(vm)),
        ikon: Icons.inventory_2_outlined,
        latar: _emeraldLatar,
        warnaIkon: _emeraldIkon,
      ),
      _KartuKpi(
        label: 'Total Pembelian',
        nilai: _rupiah(_totalPembelian(vm)),
        ikon: Icons.payments_outlined,
        latar: _amberLatar,
        warnaIkon: _amberIkon,
      ),
      _KartuKpi(
        label: 'Tanggal Faktur',
        nilai: _formatTanggal(_nilaiTanggal(item)),
        ikon: Icons.event_outlined,
        latar: AppColors.pink[100]!,
        warnaIkon: AppColors.pink[600]!,
      ),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        final int kolom = c.maxWidth >= 900 ? 4 : 2;
        const double jarak = AppSpacing.s4;
        final double lebarKartu = (c.maxWidth - jarak * (kolom - 1)) / kolom;

        return Wrap(
          spacing: jarak,
          runSpacing: jarak,
          children: [
            for (final k in kartu) SizedBox(width: lebarKartu, child: k),
          ],
        );
      },
    );
  }

  // ---- Informasi faktur (2 kolom) ----------------------------------------------

  Widget _buatInformasi(BuildContext context, PembelianObatViewModel vm, PembelianObatModel item) {
    final Widget faktur = _KartuBagian(
      ikon: Icons.description_outlined,
      judul: 'Informasi Faktur',
      anak: Column(
        children: [
          _BarisInfo(label: 'No. Faktur', nilai: _teksFaktur(item)),
          _BarisInfo(label: 'Tanggal Faktur', nilai: _formatTanggal(_nilaiTanggal(item))),
          _BarisInfo(label: 'Catatan', nilai: _teksCatatan(item), terakhir: true),
        ],
      ),
    );

    final Widget pihak = _KartuBagian(
      ikon: Icons.local_shipping_outlined,
      judul: 'Supplier & Pencatat',
      anak: Column(
        children: [
          _BarisInfo(label: 'Supplier', nilai: _teksSupplier(vm)),
          _BarisInfo(label: 'Dicatat oleh', nilai: _teksPencatat(vm)),
          _BarisInfo(
            label: 'Total Pembelian',
            nilai: _rupiah(_totalPembelian(vm)),
            tebal: true,
            terakhir: true,
          ),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth >= 760) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: faktur),
              const SizedBox(width: AppSpacing.s4),
              Expanded(child: pihak),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            faktur,
            const SizedBox(height: AppSpacing.s4),
            pihak,
          ],
        );
      },
    );
  }

  // ---- Tabel item obat -----------------------------------------------------------

  Widget _buatKartuItem(BuildContext context, PembelianObatViewModel vm, PembelianObatModel item) {
    final tema = Theme.of(context);
    final List<DetailPembelianObatModel> daftar = _daftarDetail(vm);
    final List<String> namaObat = [
      for (final d in daftar) _namaObat(vm, d),
    ];

    Widget isi;
    if (daftar.isEmpty) {
      isi = Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
        child: Center(
          child: Column(
            children: [
              Icon(Icons.inbox_outlined, size: 40, color: tema.colorScheme.onSurfaceVariant),
              const SizedBox(height: AppSpacing.s2),
              Text('Belum ada item obat pada pembelian ini.', style: tema.textTheme.bodyMedium),
            ],
          ),
        ),
      );
    } else {
      isi = LayoutBuilder(
        builder: (context, c) {
          if (c.maxWidth >= 640) {
            return _TabelItem(daftar: daftar, namaObat: namaObat, total: _totalPembelian(vm));
          }
          return _DaftarItemKartu(daftar: daftar, namaObat: namaObat, total: _totalPembelian(vm));
        },
      );
    }

    return _KartuBagian(
      ikon: Icons.medication_outlined,
      judul: 'Item Obat (${daftar.length})',
      anak: isi,
    );
  }
}

// =============================================================================
// TABEL ITEM (layar lebar) & KARTU ITEM (layar sempit)
// =============================================================================

class _TabelItem extends StatelessWidget {
  final List<DetailPembelianObatModel> daftar;
  final List<String> namaObat; // sejajar dengan [daftar]
  final num total;

  const _TabelItem({
    required this.daftar,
    required this.namaObat,
    required this.total,
  });

  Widget _sel(BuildContext context, String teks,
      {TextAlign rata = TextAlign.left, bool kepala = false, bool tebal = false}) {
    final tema = Theme.of(context);
    final TextStyle? gaya = kepala
        ? tema.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600)
        : tema.textTheme.bodyMedium
            ?.copyWith(fontWeight: tebal ? FontWeight.w700 : FontWeight.w400);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s3,
      ),
      child: Text(teks, textAlign: rata, style: gaya),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final List<TableRow> baris = [
      TableRow(
        decoration: BoxDecoration(color: tema.colorScheme.surfaceContainerLow),
        children: [
          _sel(context, 'NO', kepala: true),
          _sel(context, 'OBAT', kepala: true),
          _sel(context, 'JUMLAH', kepala: true, rata: TextAlign.right),
          _sel(context, 'HARGA BELI', kepala: true, rata: TextAlign.right),
          _sel(context, 'SUBTOTAL', kepala: true, rata: TextAlign.right),
        ],
      ),
      for (int i = 0; i < daftar.length; i++)
        TableRow(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: tema.colorScheme.outlineVariant)),
          ),
          children: [
            _sel(context, '${i + 1}'),
            _sel(context, namaObat[i], tebal: true),
            _sel(context, _angka(_jumlah(daftar[i])), rata: TextAlign.right),
            _sel(context, _rupiah(_hargaBeli(daftar[i])), rata: TextAlign.right),
            _sel(context, _rupiah(_subtotal(daftar[i])), rata: TextAlign.right),
          ],
        ),
      TableRow(
        decoration: BoxDecoration(
          color: tema.colorScheme.primaryContainer,
          border: Border(top: BorderSide(color: tema.colorScheme.outlineVariant)),
        ),
        children: [
          _sel(context, ''),
          _sel(context, 'Total', tebal: true),
          _sel(context, ''),
          _sel(context, ''),
          _sel(context, _rupiah(total), rata: TextAlign.right, tebal: true),
        ],
      ),
    ];

    // Tabel membentang 100% lebar kartu; kolom OBAT mengambil sisa ruang.
    return ClipRRect(
      borderRadius: AppRadius.lgAll,
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: tema.colorScheme.outlineVariant),
          borderRadius: AppRadius.lgAll,
        ),
        child: Table(
          columnWidths: const {
            0: FixedColumnWidth(64),
            1: FlexColumnWidth(),
            2: FixedColumnWidth(120),
            3: FixedColumnWidth(160),
            4: FixedColumnWidth(180),
          },
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          children: baris,
        ),
      ),
    );
  }
}

class _DaftarItemKartu extends StatelessWidget {
  final List<DetailPembelianObatModel> daftar;
  final List<String> namaObat; // sejajar dengan [daftar]
  final num total;

  const _DaftarItemKartu({
    required this.daftar,
    required this.namaObat,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < daftar.length; i++) ...[
          Semantics(
            container: true,
            label: 'Item ${i + 1}: ${namaObat[i]}',
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.s3),
              decoration: BoxDecoration(
                color: tema.colorScheme.surfaceContainerLow,
                borderRadius: AppRadius.lgAll,
                border: Border.all(color: tema.colorScheme.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(namaObat[i], style: tema.textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.s2),
                  _BarisInfo(
                    label: 'Jumlah',
                    nilai: _angka(_jumlah(daftar[i])),
                    rapat: true,
                  ),
                  _BarisInfo(
                    label: 'Harga beli',
                    nilai: _rupiah(_hargaBeli(daftar[i])),
                    rapat: true,
                  ),
                  _BarisInfo(
                    label: 'Subtotal',
                    nilai: _rupiah(_subtotal(daftar[i])),
                    tebal: true,
                    rapat: true,
                    terakhir: true,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.s3),
        ],
        Container(
          padding: const EdgeInsets.all(AppSpacing.s3),
          decoration: BoxDecoration(
            color: tema.colorScheme.primaryContainer,
            borderRadius: AppRadius.lgAll,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Total',
                  style: tema.textTheme.titleSmall
                      ?.copyWith(color: tema.colorScheme.onPrimaryContainer),
                ),
              ),
              Text(
                _rupiah(total),
                style: tema.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: tema.colorScheme.onPrimaryContainer,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// KOMPONEN KECIL
// =============================================================================

/// Kartu KPI: kotak ikon pastel di kiri, label kecil + angka tebal di kanan.
class _KartuKpi extends StatelessWidget {
  final String label;
  final String nilai;
  final IconData ikon;
  final Color latar;
  final Color warnaIkon;

  const _KartuKpi({
    required this.label,
    required this.nilai,
    required this.ikon,
    required this.latar,
    required this.warnaIkon,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      label: '$label: $nilai',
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
              decoration: BoxDecoration(color: latar, borderRadius: AppRadius.lgAll),
              child: Icon(ikon, color: warnaIkon),
            ),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: tema.textTheme.bodySmall),
                  Text(
                    nilai,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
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

/// Kartu putih berjudul (rounded-xl + border) yang membentang penuh.
class _KartuBagian extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final Widget anak;

  const _KartuBagian({
    required this.ikon,
    required this.judul,
    required this.anak,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(context.isMobile ? AppSpacing.s4 : AppSpacing.s6),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: tema.colorScheme.primaryContainer,
                  borderRadius: AppRadius.lgAll,
                ),
                child: Icon(ikon, size: 20, color: tema.colorScheme.primary),
              ),
              const SizedBox(width: AppSpacing.s3),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(judul, style: tema.textTheme.titleMedium),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s4),
          const Divider(),
          const SizedBox(height: AppSpacing.s2),
          anak,
        ],
      ),
    );
  }
}

/// Satu baris "label: nilai". Label di kiri (abu-abu), nilai di kanan.
class _BarisInfo extends StatelessWidget {
  final String label;
  final String nilai;
  final bool tebal;
  final bool terakhir;
  final bool rapat;

  const _BarisInfo({
    required this.label,
    required this.nilai,
    this.tebal = false,
    this.terakhir = false,
    this.rapat = false,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      label: '$label: $nilai',
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: rapat ? AppSpacing.s1 : AppSpacing.s3),
        decoration: BoxDecoration(
          border: (terakhir || rapat)
              ? null
              : Border(bottom: BorderSide(color: tema.colorScheme.outlineVariant)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 2, child: Text(label, style: tema.textTheme.bodySmall)),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              flex: 3,
              child: Text(
                nilai,
                textAlign: TextAlign.right,
                style: tema.textTheme.bodyMedium?.copyWith(
                  fontWeight: tebal ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tampilan saat data gagal dimuat / tidak ditemukan.
class _KartuGagalMuat extends StatelessWidget {
  final String judul;
  final String pesan;
  final bool bisaUlangi;
  final VoidCallback onUlangi;
  final VoidCallback onKembali;

  const _KartuGagalMuat({
    required this.judul,
    required this.pesan,
    required this.bisaUlangi,
    required this.onUlangi,
    required this.onKembali,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.s8),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Icon(
            bisaUlangi ? Icons.cloud_off_outlined : Icons.search_off_outlined,
            size: 40,
            color: tema.colorScheme.error,
          ),
          const SizedBox(height: AppSpacing.s3),
          Text(judul, style: tema.textTheme.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: AppSpacing.s1),
          Text(pesan, textAlign: TextAlign.center, style: tema.textTheme.bodyMedium),
          const SizedBox(height: AppSpacing.s4),
          Wrap(
            spacing: AppSpacing.s3,
            runSpacing: AppSpacing.s3,
            alignment: WrapAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: onKembali,
                icon: const Icon(Icons.arrow_back),
                label: const Text('Ke daftar pembelian'),
              ),
              if (bisaUlangi)
                FilledButton.icon(
                  onPressed: onUlangi,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Coba lagi'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Kerangka (skeleton) detail saat data dimuat; bentuknya meniru isi asli.
class _SkeletonDetail extends StatelessWidget {
  const _SkeletonDetail();

  Widget _kotak(BuildContext context, {double tinggi = 48}) {
    final tema = Theme.of(context);
    return Container(
      height: tinggi,
      decoration: BoxDecoration(
        color: tema.colorScheme.surfaceContainerHighest,
        borderRadius: AppRadius.lgAll,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      label: 'Memuat detail pembelian',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, c) {
                final int kolom = c.maxWidth >= 900 ? 4 : 2;
                const double jarak = AppSpacing.s4;
                final double lebar = (c.maxWidth - jarak * (kolom - 1)) / kolom;
                return Wrap(
                  spacing: jarak,
                  runSpacing: jarak,
                  children: [
                    for (int i = 0; i < 4; i++)
                      SizedBox(width: lebar, child: _kotak(context, tinggi: 78)),
                  ],
                );
              },
            ),
            const SizedBox(height: AppSpacing.s6),
            Container(
              padding: const EdgeInsets.all(AppSpacing.s6),
              decoration: BoxDecoration(
                color: tema.colorScheme.surface,
                borderRadius: AppRadius.xlAll,
                border: Border.all(color: tema.colorScheme.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _kotak(context, tinggi: 24),
                  const SizedBox(height: AppSpacing.s4),
                  _kotak(context, tinggi: 160),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}