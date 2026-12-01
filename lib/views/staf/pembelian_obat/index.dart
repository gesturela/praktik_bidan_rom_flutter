import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/pembelian_obat_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/staf/pembelian_obat_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// HALAMAN: DAFTAR PEMBELIAN OBAT (PERAN STAF)
// Route: AppRoutes.stafPembelianObat  ->  /staf/pembelian-obat
// =============================================================================
//
// KONTRAK VIEW MODEL
// File ini mengharapkan `PembelianObatViewModel` (extends BaseViewModel) punya:
//
//   List<PembelianObatModel> get daftar;
//   int  get halamanSekarang;
//   int  get halamanTerakhir;
//   int  get total;                 // total seluruh data (dari paginate)
//
//   // Angka untuk 4 kartu KPI. Boleh null -> tampil "-".
//   int?    get jumlahBulanIni;     // jumlah faktur bulan ini
//   num?    get nilaiBulanIni;      // total rupiah pembelian bulan ini
//   Object? get pembelianTerakhir;  // tanggal faktur terbaru (DateTime / String)
//
//   Future<void> muat({int halaman = 1, String cari = '',
//                      DateTime? dari, DateTime? sampai});
//   Future<bool> hapus(int id);     // true = berhasil (pakai kirim() di VM)
//
// KONTRAK MODEL
// `PembelianObatModel` dibaca HANYA lewat fungsi-fungsi di bagian
// "ADAPTER MODEL" di bawah. Jika nama properti di model Anda berbeda,
// cukup ubah bagian itu saja.
//   id, noFaktur, tanggal  (kolom tabel, langsung dari model)
// Kolom join / agregasi (nama supplier, nama pencatat, jumlah item, total
// harga) TIDAK ada di model; dibaca lewat vm.namaSupplierDari(id),
// vm.namaPencatatDari(id), vm.jumlahItemDari(id), vm.totalHargaDari(id).
// Boleh null -> tampil "-".

// =============================================================================
// ADAPTER MODEL (satu-satunya tempat yang menyentuh properti model)
// =============================================================================

String _idTeks(PembelianObatModel m) => m.id.toString();

bool _adaFaktur(PembelianObatModel m) {
  final String? faktur = m.noFaktur;
  return faktur != null && faktur.trim().isNotEmpty;
}

String _teksFaktur(PembelianObatModel m) {
  if (_adaFaktur(m)) {
    return m.noFaktur!.trim();
  }
  return 'Tanpa no. faktur';
}

String _teksSupplier(PembelianObatViewModel vm, PembelianObatModel m) {
  final String? nama = vm.namaSupplierDari(m.id);
  if (nama == null || nama.trim().isEmpty) {
    return '-';
  }
  return nama.trim();
}

String _teksPencatat(PembelianObatViewModel vm, PembelianObatModel m) {
  final String? nama = vm.namaPencatatDari(m.id);
  if (nama == null || nama.trim().isEmpty) {
    return '-';
  }
  return nama.trim();
}

Object? _nilaiTanggal(PembelianObatModel m) => m.tanggal;
int? _jumlahItem(PembelianObatViewModel vm, PembelianObatModel m) =>
    vm.jumlahItemDari(m.id);
num? _totalHarga(PembelianObatViewModel vm, PembelianObatModel m) =>
    vm.totalHargaDari(m.id);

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

/// 1500000 -> "Rp 1.500.000". null -> "-".
String _rupiah(num? nilai) {
  if (nilai == null) {
    return '-';
  }
  final int bulat = nilai.round();
  final bool negatif = bulat < 0;
  final String digit = bulat.abs().toString();

  String hasil = '';
  for (int i = 0; i < digit.length; i++) {
    final int sisa = digit.length - i;
    hasil = hasil + digit[i];
    if (sisa > 1 && sisa % 3 == 1) {
      hasil = '$hasil.';
    }
  }
  return negatif ? '-Rp $hasil' : 'Rp $hasil';
}

// Warna pastel kartu KPI (sesuai CRUD_DESIGN.md bagian 3.B).
const Color _skyLatar = Color(0xFFE0F2FE);
const Color _skyIkon = Color(0xFF0284C7);
const Color _emeraldLatar = Color(0xFFD1FAE5);
const Color _emeraldIkon = Color(0xFF059669);
const Color _amberLatar = Color(0xFFFEF3C7);
const Color _amberIkon = Color(0xFFD97706);

enum _AksiBaris { hapus }

// =============================================================================
// PEMBUNGKUS: menyediakan view model untuk halaman ini
// =============================================================================

class StafPembelianObatIndex extends StatelessWidget {
  const StafPembelianObatIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PembelianObatViewModel>(
      create: (_) => PembelianObatViewModel(),
      child: const _HalamanIndex(),
    );
  }
}

// =============================================================================
// HALAMAN
// =============================================================================

class _HalamanIndex extends StatefulWidget {
  const _HalamanIndex();

  @override
  State<_HalamanIndex> createState() => _HalamanIndexState();
}

class _HalamanIndexState extends State<_HalamanIndex> {
  final TextEditingController _kolomCari = TextEditingController();
  Timer? _tundaCari;

  String _cari = '';
  DateTimeRange? _rentang;
  int _halaman = 1;

  bool get _adaFilter => _cari.isNotEmpty || _rentang != null;

  @override
  void initState() {
    super.initState();
    // Muat setelah frame pertama agar tidak memanggil notifyListeners saat build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _muat();
      }
    });
  }

  @override
  void dispose() {
    _tundaCari?.cancel();
    _kolomCari.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _muat({int? halaman}) {
    if (halaman != null) {
      _halaman = halaman;
    }
    return context.read<PembelianObatViewModel>().muat(
          halaman: _halaman,
          cari: _cari,
          dari: _rentang?.start,
          sampai: _rentang?.end,
        );
  }

  /// Menunggu 0,4 detik setelah pengguna berhenti mengetik, baru mencari
  /// (supaya tidak memanggil API di setiap huruf).
  void _saatCariBerubah(String teks) {
    _tundaCari?.cancel();
    setState(() {});
    _tundaCari = Timer(const Duration(milliseconds: 400), () {
      _cari = teks.trim();
      _muat(halaman: 1);
    });
  }

  void _cariSekarang(String teks) {
    _tundaCari?.cancel();
    _cari = teks.trim();
    _muat(halaman: 1);
  }

  void _hapusKataKunci() {
    _tundaCari?.cancel();
    _kolomCari.clear();
    setState(() {
      _cari = '';
    });
    _muat(halaman: 1);
  }

  Future<void> _pilihRentang() async {
    final DateTime sekarang = DateTime.now();
    final DateTimeRange? hasil = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(sekarang.year + 1, 12, 31),
      initialDateRange: _rentang,
      helpText: 'Pilih rentang tanggal faktur',
      saveText: 'Terapkan',
    );
    if (hasil == null || !mounted) {
      return;
    }
    setState(() {
      _rentang = hasil;
    });
    _muat(halaman: 1);
  }

  void _hapusRentang() {
    setState(() {
      _rentang = null;
    });
    _muat(halaman: 1);
  }

  void _aturUlangFilter() {
    _tundaCari?.cancel();
    _kolomCari.clear();
    setState(() {
      _cari = '';
      _rentang = null;
    });
    _muat(halaman: 1);
  }

  void _tambah() => context.go(AppRoutes.stafPembelianObatCreate);

  void _lihat(PembelianObatModel m) {
    context.go(AppRoutes.toStafPembelianObatShow(_idTeks(m)));
  }

  void _ubah(PembelianObatModel m) {
    context.go(AppRoutes.toStafPembelianObatEdit(_idTeks(m)));
  }

  Future<void> _hapus(PembelianObatModel m) async {
    final vm = context.read<PembelianObatViewModel>();

    final bool yakin = await Notifier.konfirmasiHapus(
      context,
      nama: _teksFaktur(m),
    );
    if (!yakin || !mounted) {
      return;
    }

    // Jika ini satu-satunya data di halaman ini, mundur satu halaman.
    final bool halamanAkanKosong = vm.daftar.length == 1 && _halaman > 1;

    final bool berhasil = await vm.hapus(m.id);
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Pembelian ${_teksFaktur(m)} berhasil dihapus.');
      if (halamanAkanKosong) {
        _halaman = _halaman - 1;
      }
      _muat();
    } else {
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

    // Pull-to-refresh: tarik ke bawah untuk memuat ulang (layar sentuh).
    return RefreshIndicator(
      onRefresh: () => _muat(),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buatHeader(context),
              const SizedBox(height: AppSpacing.s6),
              _buatKpi(context, vm),
              const SizedBox(height: AppSpacing.s6),
              _buatBarFilter(context),
              const SizedBox(height: AppSpacing.s4),
              _buatKartuDaftar(context, vm),
            ],
          ),
        ),
      ),
    );
  }

  // ---- Zona 1: header ------------------------------------------------------

  Widget _buatHeader(BuildContext context) {
    final tema = Theme.of(context);

    final Widget teks = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Pembelian Obat', style: tema.textTheme.headlineSmall),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Catat faktur pembelian obat dari supplier. Stok bertambah otomatis.',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    final Widget tombol = FilledButton.icon(
      onPressed: _tambah,
      icon: const Icon(Icons.add),
      label: const Text('Tambah Pembelian'),
    );

    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          teks,
          const SizedBox(height: AppSpacing.s4),
          tombol,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: teks),
        const SizedBox(width: AppSpacing.s4),
        tombol,
      ],
    );
  }

  // ---- Zona 2: kartu KPI ---------------------------------------------------

  Widget _buatKpi(BuildContext context, PembelianObatViewModel vm) {
    final bool pertamaMemuat = vm.sedangMemuat && vm.daftar.isEmpty;

    String teksAngka(String nilai) => pertamaMemuat ? '...' : nilai;

    final List<_KartuKpi> kartu = [
      _KartuKpi(
        label: 'Total Pembelian',
        nilai: teksAngka(vm.total.toString()),
        ikon: Icons.inventory_2_outlined,
        latar: _skyLatar,
        warnaIkon: _skyIkon,
      ),
      _KartuKpi(
        label: 'Pembelian Bulan Ini',
        nilai: teksAngka(vm.jumlahBulanIni?.toString() ?? '-'),
        ikon: Icons.event_available_outlined,
        latar: _emeraldLatar,
        warnaIkon: _emeraldIkon,
      ),
      _KartuKpi(
        label: 'Nilai Bulan Ini',
        nilai: teksAngka(_rupiah(vm.nilaiBulanIni)),
        ikon: Icons.payments_outlined,
        latar: _amberLatar,
        warnaIkon: _amberIkon,
      ),
      _KartuKpi(
        label: 'Pembelian Terakhir',
        nilai: teksAngka(_formatTanggal(vm.pembelianTerakhir)),
        ikon: Icons.local_shipping_outlined,
        latar: AppColors.pink[100]!,
        warnaIkon: AppColors.pink[600]!,
      ),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        // Lebar: 4 kartu sebaris. Sempit: 2 kartu sebaris.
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

  // ---- Zona 3: pencarian & filter ------------------------------------------

  Widget _buatBarFilter(BuildContext context) {
    final tema = Theme.of(context);

    final Widget kolomCari = TextField(
      controller: _kolomCari,
      onChanged: _saatCariBerubah,
      onSubmitted: _cariSekarang,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari no. faktur atau nama supplier...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _kolomCari.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Hapus kata kunci',
                icon: const Icon(Icons.close),
                onPressed: _hapusKataKunci,
              ),
      ),
    );

    final String teksRentang = _rentang == null
        ? 'Semua tanggal'
        : '${_formatTanggal(_rentang!.start)} - ${_formatTanggal(_rentang!.end)}';

    final Widget tombolRentang = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: OutlinedButton.icon(
            onPressed: _pilihRentang,
            icon: const Icon(Icons.date_range_outlined, size: 20),
            label: Text(
              teksRentang,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        if (_rentang != null)
          IconButton(
            tooltip: 'Hapus filter tanggal',
            icon: Icon(Icons.close, color: tema.colorScheme.onSurfaceVariant),
            onPressed: _hapusRentang,
          ),
      ],
    );

    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          kolomCari,
          const SizedBox(height: AppSpacing.s3),
          Align(alignment: Alignment.centerLeft, child: tombolRentang),
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: kolomCari),
        const SizedBox(width: AppSpacing.s3),
        tombolRentang,
      ],
    );
  }

  // ---- Zona 4 & 5: daftar + footer paginasi --------------------------------

  Widget _buatKartuDaftar(BuildContext context, PembelianObatViewModel vm) {
    final tema = Theme.of(context);
    final List<PembelianObatModel> daftar = vm.daftar;
    final bool pertamaMemuat = vm.sedangMemuat && daftar.isEmpty;

    Widget isi;
    if (pertamaMemuat) {
      isi = const _KerangkaMuat();
    } else if (vm.adaError && daftar.isEmpty) {
      isi = _KeadaanError(
        pesan: vm.pesanError ?? 'Data gagal dimuat.',
        saatUlang: () => _muat(),
      );
    } else if (daftar.isEmpty) {
      isi = _KeadaanKosong(
        adaFilter: _adaFilter,
        saatTambah: _tambah,
        saatAturUlang: _aturUlangFilter,
      );
    } else {
      isi = _buatIsiDaftar(context, vm);
    }

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Indikator memuat ulang (data lama tetap terlihat).
          SizedBox(
            height: 3,
            child: (vm.sedangMemuat && daftar.isNotEmpty)
                ? const LinearProgressIndicator()
                : null,
          ),
          // Galat saat memuat ulang, tetapi data lama masih ada.
          if (vm.adaError && daftar.isNotEmpty)
            _SpandukError(pesan: vm.pesanError ?? '', saatUlang: () => _muat()),
          isi,
          if (daftar.isNotEmpty) ...[
            const Divider(height: 1),
            _buatFooter(context, vm),
          ],
        ],
      ),
    );
  }

  Widget _buatIsiDaftar(BuildContext context, PembelianObatViewModel vm) {
    return LayoutBuilder(
      builder: (context, c) {
        // Tabel hanya jika cukup lebar; selain itu daftar kartu (HP).
        if (c.maxWidth >= 720) {
          return _buatTabel(context, c.maxWidth, vm);
        }
        return _buatDaftarKartu(context, vm);
      },
    );
  }

  // ---- Tabel (layar lebar) -------------------------------------------------

  Widget _buatTabel(
    BuildContext context,
    double lebar,
    PembelianObatViewModel vm,
  ) {
    final tema = Theme.of(context);
    final List<DataRow> baris = [];

    for (final m in vm.daftar) {
      final int? jumlah = _jumlahItem(vm, m);

      baris.add(
        DataRow(
          onSelectChanged: (_) => _lihat(m),
          cells: [
            DataCell(
              Text(
                _teksFaktur(m),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontStyle:
                      _adaFaktur(m) ? FontStyle.normal : FontStyle.italic,
                  color: _adaFaktur(m)
                      ? tema.colorScheme.onSurface
                      : tema.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            DataCell(Text(_teksSupplier(vm, m), maxLines: 1, overflow: TextOverflow.ellipsis)),
            DataCell(Text(_formatTanggal(_nilaiTanggal(m)))),
            DataCell(
              _Lencana(
                teks: jumlah == null ? '-' : '$jumlah item',
                latar: _skyLatar,
                warnaTeks: const Color(0xFF075985),
              ),
            ),
            DataCell(
              Text(
                _rupiah(_totalHarga(vm, m)),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            DataCell(Text(_teksPencatat(vm, m), maxLines: 1, overflow: TextOverflow.ellipsis)),
            DataCell(_buatAksi(context, vm, m)),
          ],
        ),
      );
    }

    // minWidth = lebar kartu -> tabel selalu mengisi 100% (tanpa celah kanan).
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: lebar),
        child: DataTable(
          showCheckboxColumn: false,
          dataRowMinHeight: 56,
          dataRowMaxHeight: 64,
          columns: const [
            DataColumn(label: Text('NO. FAKTUR')),
            DataColumn(label: Text('SUPPLIER')),
            DataColumn(label: Text('TANGGAL')),
            DataColumn(label: Text('ITEM')),
            DataColumn(label: Text('TOTAL')),
            DataColumn(label: Text('DICATAT OLEH')),
            DataColumn(label: Text('AKSI'), numeric: true), // rata kanan
          ],
          rows: baris,
        ),
      ),
    );
  }

  /// Ikon Mata, Pensil, dan titik tiga (Hapus).
  Widget _buatAksi(
    BuildContext context,
    PembelianObatViewModel vm,
    PembelianObatModel m,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Lihat detail',
          icon: const Icon(Icons.visibility_outlined),
          onPressed: () => _lihat(m),
        ),
        IconButton(
          tooltip: 'Ubah',
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => _ubah(m),
        ),
        _buatMenuLainnya(vm, m),
      ],
    );
  }

  Widget _buatMenuLainnya(PembelianObatViewModel vm, PembelianObatModel m) {
    return PopupMenuButton<_AksiBaris>(
      tooltip: 'Opsi lainnya',
      enabled: !vm.sedangMenyimpan,
      icon: const Icon(Icons.more_vert),
      onSelected: (aksi) {
        if (aksi == _AksiBaris.hapus) {
          _hapus(m);
        }
      },
      itemBuilder: (context) => const [
        PopupMenuItem<_AksiBaris>(
          value: _AksiBaris.hapus,
          child: Row(
            children: [
              Icon(Icons.delete_outline, color: AppColors.danger),
              SizedBox(width: AppSpacing.s3),
              Text('Hapus', style: TextStyle(color: AppColors.danger)),
            ],
          ),
        ),
      ],
    );
  }

  // ---- Daftar kartu (layar sempit / HP) ------------------------------------

  Widget _buatDaftarKartu(BuildContext context, PembelianObatViewModel vm) {
    final tema = Theme.of(context);
    final List<Widget> baris = [];

    for (int i = 0; i < vm.daftar.length; i++) {
      final PembelianObatModel m = vm.daftar[i];
      final int? jumlah = _jumlahItem(vm, m);

      if (i > 0) {
        baris.add(const Divider(height: 1));
      }

      baris.add(
        InkWell(
          onTap: () => _lihat(m),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.s4,
              AppSpacing.s3,
              AppSpacing.s1,
              AppSpacing.s3,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.s2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _teksFaktur(m),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tema.textTheme.titleSmall?.copyWith(
                            fontStyle: _adaFaktur(m)
                                ? FontStyle.normal
                                : FontStyle.italic,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _teksSupplier(vm, m),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tema.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: AppSpacing.s2),
                        Wrap(
                          spacing: AppSpacing.s3,
                          runSpacing: AppSpacing.s1,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.calendar_today_outlined,
                                  size: 14,
                                  color: tema.colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: AppSpacing.s1),
                                Text(
                                  _formatTanggal(_nilaiTanggal(m)),
                                  style: tema.textTheme.bodySmall,
                                ),
                              ],
                            ),
                            _Lencana(
                              teks: jumlah == null ? '-' : '$jumlah item',
                              latar: _skyLatar,
                              warnaTeks: const Color(0xFF075985),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.s2),
                        Text(
                          _rupiah(_totalHarga(vm, m)),
                          style: tema.textTheme.titleMedium,
                        ),
                      ],
                    ),
                  ),
                ),
                Column(
                  children: [
                    IconButton(
                      tooltip: 'Ubah',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => _ubah(m),
                    ),
                    _buatMenuLainnya(vm, m),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(children: baris);
  }

  // ---- Footer paginasi -----------------------------------------------------

  Widget _buatFooter(BuildContext context, PembelianObatViewModel vm) {
    final tema = Theme.of(context);
    final int sekarang = vm.halamanSekarang;
    final int terakhir = vm.halamanTerakhir;

    // Tombol mati di halaman batas, dan saat sedang memuat.
    final bool bisaMundur = sekarang > 1 && !vm.sedangMemuat;
    final bool bisaMaju = sekarang < terakhir && !vm.sedangMemuat;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s2,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Halaman $sekarang dari $terakhir - Total ${vm.total} data',
              style: tema.textTheme.bodySmall,
            ),
          ),
          IconButton(
            tooltip: 'Halaman sebelumnya',
            icon: const Icon(Icons.chevron_left),
            onPressed: bisaMundur ? () => _muat(halaman: sekarang - 1) : null,
          ),
          IconButton(
            tooltip: 'Halaman berikutnya',
            icon: const Icon(Icons.chevron_right),
            onPressed: bisaMaju ? () => _muat(halaman: sekarang + 1) : null,
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// KOMPONEN KECIL
// =============================================================================

/// Kartu KPI: kotak ikon pastel di kiri, label + angka di kanan.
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
    final bool gelap = tema.brightness == Brightness.dark;

    // Pembaca layar membaca satu kalimat utuh: "Total Pembelian: 12".
    return Semantics(
      container: true,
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
              decoration: BoxDecoration(
                color: gelap ? warnaIkon.withValues(alpha: 0.2) : latar,
                borderRadius: AppRadius.lgAll,
              ),
              child: Icon(ikon, color: warnaIkon, size: 24),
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
                  // Angka panjang (mis. Rp 12.500.000) mengecil, tidak terpotong.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      nilai,
                      maxLines: 1,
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
    );
  }
}

/// Badge kecil berbentuk pil. Informasi ada di TEKS, bukan hanya warna.
class _Lencana extends StatelessWidget {
  final String teks;
  final Color latar;
  final Color warnaTeks;

  const _Lencana({
    required this.teks,
    required this.latar,
    required this.warnaTeks,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s3,
        vertical: AppSpacing.s1,
      ),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        teks,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: warnaTeks,
        ),
      ),
    );
  }
}

/// Tampilan saat data kosong (belum ada data, atau hasil filter kosong).
class _KeadaanKosong extends StatelessWidget {
  final bool adaFilter;
  final VoidCallback saatTambah;
  final VoidCallback saatAturUlang;

  const _KeadaanKosong({
    required this.adaFilter,
    required this.saatTambah,
    required this.saatAturUlang,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final String judul =
        adaFilter ? 'Tidak ada hasil yang cocok' : 'Belum ada pembelian obat';
    final String pesan = adaFilter
        ? 'Coba ubah kata kunci atau rentang tanggal.'
        : 'Catat faktur pembelian pertama dari supplier Anda.';

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s6,
        vertical: AppSpacing.s10,
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: tema.colorScheme.primaryContainer,
              foregroundColor: tema.colorScheme.onPrimaryContainer,
              child: Icon(
                adaFilter ? Icons.search_off : Icons.inventory_2_outlined,
                size: 32,
              ),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(judul, style: tema.textTheme.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.s1),
            Text(pesan, style: tema.textTheme.bodyMedium, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.s5),
            if (adaFilter)
              OutlinedButton.icon(
                onPressed: saatAturUlang,
                icon: const Icon(Icons.filter_alt_off_outlined),
                label: const Text('Atur ulang filter'),
              )
            else
              FilledButton.icon(
                onPressed: saatTambah,
                icon: const Icon(Icons.add),
                label: const Text('Tambah Pembelian'),
              ),
          ],
        ),
      ),
    );
  }
}

/// Tampilan saat gagal memuat dan belum ada data sama sekali.
class _KeadaanError extends StatelessWidget {
  final String pesan;
  final VoidCallback saatUlang;

  const _KeadaanError({required this.pesan, required this.saatUlang});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s6,
        vertical: AppSpacing.s10,
      ),
      child: Center(
        // liveRegion: pembaca layar langsung membacakan pesan galat.
        child: Semantics(
          liveRegion: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 32,
                backgroundColor: tema.colorScheme.error.withValues(alpha: 0.12),
                foregroundColor: tema.colorScheme.error,
                child: const Icon(Icons.cloud_off_outlined, size: 32),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(
                'Data gagal dimuat',
                style: tema.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(pesan, style: tema.textTheme.bodyMedium, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.s5),
              FilledButton.icon(
                onPressed: saatUlang,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Spanduk galat tipis di atas tabel (muat ulang gagal, data lama masih tampil).
class _SpandukError extends StatelessWidget {
  final String pesan;
  final VoidCallback saatUlang;

  const _SpandukError({required this.pesan, required this.saatUlang});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      liveRegion: true,
      child: Container(
        color: tema.colorScheme.error.withValues(alpha: 0.08),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s4,
          vertical: AppSpacing.s2,
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline, size: 20, color: tema.colorScheme.error),
            const SizedBox(width: AppSpacing.s2),
            Expanded(
              child: Text(
                pesan,
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.error),
              ),
            ),
            TextButton(onPressed: saatUlang, child: const Text('Coba lagi')),
          ],
        ),
      ),
    );
  }
}

/// Skeleton loader: bentuknya meniru baris tabel supaya tata letak tidak
/// "melompat" saat data tiba. Animasi berhenti jika pengguna mematikan animasi
/// di pengaturan perangkat.
class _KerangkaMuat extends StatefulWidget {
  const _KerangkaMuat();

  @override
  State<_KerangkaMuat> createState() => _KerangkaMuatState();
}

class _KerangkaMuatState extends State<_KerangkaMuat>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pengendali = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pengendali.stop();
      _pengendali.value = 1;
    } else if (!_pengendali.isAnimating) {
      _pengendali.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pengendali.dispose();
    super.dispose();
  }

  Widget _batang(int lebar) {
    return Expanded(
      flex: lebar,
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
    const SizedBox jarak = SizedBox(width: AppSpacing.s4);
    final List<Widget> baris = [];

    for (int i = 0; i < 6; i++) {
      baris.add(
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s4,
            vertical: AppSpacing.s4,
          ),
          child: Row(
            children: [
              _batang(3), jarak, _batang(3), jarak, _batang(2),
              jarak, _batang(2), jarak, _batang(1),
            ],
          ),
        ),
      );
      if (i < 5) {
        baris.add(const Divider(height: 1));
      }
    }

    return Semantics(
      liveRegion: true,
      label: 'Memuat data pembelian obat',
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _pengendali,
          builder: (context, child) {
            return Opacity(opacity: 0.45 + 0.55 * _pengendali.value, child: child);
          },
          child: Column(children: baris),
        ),
      ),
    );
  }
}