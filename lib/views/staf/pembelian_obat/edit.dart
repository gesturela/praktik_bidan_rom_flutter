import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/detail_pembelian_obat_model.dart';
import '../../../models/obat_model.dart';
import '../../../models/pembelian_obat_model.dart';
import '../../../models/supplier_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/staf/pembelian_obat_view_model.dart';
import '../../../view_models/staf/referensi_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// HALAMAN: UBAH PEMBELIAN OBAT (PERAN STAF)
// Route: AppRoutes.stafPembelianObatEdit  ->  /staf/pembelian-obat/:id/edit
// =============================================================================
//
// KONTRAK VIEW MODEL
//
// 1) `PembelianObatViewModel` (extends BaseViewModel) harus punya:
//
//      PembelianObatModel? get item;              // data yang sedang diubah
//      Future<void> muatDetail(int id);           // GET /staf/pembelian-obat/{id}
//                                                 // (header + detail[] bersama)
//      Future<bool> ubah(int id, Map<String, dynamic> data);
//                                                 // PUT /staf/pembelian-obat/{id}
//
//    Isi [data] yang dikirim sama dengan halaman create:
//      {
//        'supplier_id': 3,
//        'no_faktur'  : 'INV-001',     // string kosong bila dikosongkan
//        'tanggal'    : '2026-12-02',
//        'catatan'    : '...',         // string kosong bila dikosongkan
//        'detail'     : [{'obat_id': 5, 'jumlah': 10, 'harga_beli': 2500}],
//      }
//    `detail` dianggap DAFTAR LENGKAP item terbaru (server mengganti isi lama
//    dan menyesuaikan stok). Jika server Anda memakai aturan lain, cukup ubah
//    isi `_susunData()`.
//
//    Kunci error 422: 'supplier_id', 'no_faktur', 'tanggal', 'catatan',
//    'detail', 'detail.0.obat_id', 'detail.0.jumlah', 'detail.0.harga_beli'.
//
// 2) `ReferensiViewModel` (staf): daftarSupplier, daftarObat,
//    muatSupplier(), muatObat()   (sama seperti halaman create).
//
// KONTRAK MODEL
// Dibaca HANYA lewat fungsi di bagian "ADAPTER MODEL" di bawah.
//   PembelianObatModel       : supplierId, noFaktur, tanggal, catatan
//   DetailPembelianObatModel : obatId, jumlah, hargaBeli
// Data tambahan dari view model (bukan dari model): namaSupplierItem,
// daftarDetail, namaObatDari(obatId).
//   SupplierModel            : id, namaSupplier
//   ObatModel                : id, namaObat

// =============================================================================
// ADAPTER MODEL (satu-satunya tempat yang menyentuh properti model)
// =============================================================================

int _idSupplier(SupplierModel m) => m.id;

String _namaSupplier(SupplierModel m) {
  final String nama = m.namaSupplier.trim();
  return nama.isEmpty ? '(tanpa nama)' : nama;
}

int _idObat(ObatModel m) => m.id;

String _namaObat(ObatModel m) {
  final String nama = m.namaObat.trim();
  return nama.isEmpty ? '(tanpa nama)' : nama;
}

int _supplierIdItem(PembelianObatModel m) => m.supplierId;
String? _namaSupplierItem(PembelianObatViewModel vm) => vm.namaSupplierItem;
String? _fakturItem(PembelianObatModel m) => m.noFaktur;
Object? _tanggalItem(PembelianObatModel m) => m.tanggal;
String? _catatanItem(PembelianObatModel m) => m.catatan;
List<DetailPembelianObatModel> _detailItem(PembelianObatViewModel vm) =>
    vm.daftarDetail;

int _obatIdDetail(DetailPembelianObatModel d) => d.obatId;
String? _namaObatDetail(PembelianObatViewModel vm, DetailPembelianObatModel d) =>
    vm.namaObatDari(d.obatId);
num _jumlahDetail(DetailPembelianObatModel d) => d.jumlah;
num _hargaDetail(DetailPembelianObatModel d) => d.hargaBeli;

// =============================================================================
// FUNGSI BANTU FORMAT
// =============================================================================

const List<String> _namaBulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

String _formatTanggal(DateTime tgl) {
  return '${tgl.day} ${_namaBulan[tgl.month - 1]} ${tgl.year}';
}

String _tanggalApi(DateTime tgl) {
  final String bulan = tgl.month.toString().padLeft(2, '0');
  final String hari = tgl.day.toString().padLeft(2, '0');
  return '${tgl.year}-$bulan-$hari';
}

/// DateTime / "2026-11-30" -> DateTime. Selain itu -> null.
DateTime? _keTanggal(Object? nilai) {
  if (nilai is DateTime) {
    return nilai;
  }
  if (nilai is String) {
    return DateTime.tryParse(nilai);
  }
  return null;
}

/// "1500000" -> "1.500.000".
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

/// "1.500.000" -> 1500000. Kosong / tidak valid -> 0.
int _keAngka(String teks) {
  return int.tryParse(teks.replaceAll('.', '').trim()) ?? 0;
}

/// 2500 (atau 2500.00) -> "2.500" untuk mengisi kolom.
String _angkaKeTeks(num nilai) {
  return _titikRibuan(nilai.round().toString());
}

/// Memformat angka sambil mengetik: hanya digit, titik ribuan otomatis.
class _FormatRibuan extends TextInputFormatter {
  final int maksDigit;
  const _FormatRibuan({required this.maksDigit});

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue lama,
    TextEditingValue baru,
  ) {
    String digit = baru.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digit.isEmpty) {
      return const TextEditingValue(text: '');
    }
    digit = digit.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    if (digit.length > maksDigit) {
      return lama;
    }
    final String teks = _titikRibuan(digit);
    return TextEditingValue(
      text: teks,
      selection: TextSelection.collapsed(offset: teks.length),
    );
  }
}

// =============================================================================
// DATA BARIS ITEM OBAT
// =============================================================================

class _BarisItem {
  final int kunci;
  int? obatId;

  /// Nama obat dari data tersimpan. Dipakai bila obat itu tidak ada lagi di
  /// daftar referensi, supaya dropdown tidak error dan pilihan lama tetap tampil.
  String? namaCadangan;

  final TextEditingController jumlah = TextEditingController();
  final TextEditingController harga = TextEditingController();

  _BarisItem(this.kunci);

  int get jumlahAngka => _keAngka(jumlah.text);
  int get hargaAngka => _keAngka(harga.text);
  int get subtotal => jumlahAngka * hargaAngka;

  void dispose() {
    jumlah.dispose();
    harga.dispose();
  }
}

// =============================================================================
// PEMBUNGKUS: menyediakan view model untuk halaman ini
// =============================================================================

class StafPembelianObatEdit extends StatelessWidget {
  final String id;

  const StafPembelianObatEdit({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<PembelianObatViewModel>(
          create: (_) => PembelianObatViewModel(),
        ),
        ChangeNotifierProvider<ReferensiViewModel>(
          create: (_) => ReferensiViewModel(),
        ),
      ],
      child: _HalamanEdit(id: id),
    );
  }
}

// =============================================================================
// HALAMAN
// =============================================================================

class _HalamanEdit extends StatefulWidget {
  final String id;

  const _HalamanEdit({required this.id});

  @override
  State<_HalamanEdit> createState() => _HalamanEditState();
}

class _HalamanEditState extends State<_HalamanEdit> {
  static const int _maksFaktur = 50;
  static const int _maksCatatan = 255;

  final GlobalKey<FormState> _kunciForm = GlobalKey<FormState>();
  final TextEditingController _kolomFaktur = TextEditingController();
  final TextEditingController _kolomTanggal = TextEditingController();
  final TextEditingController _kolomCatatan = TextEditingController();
  final List<_BarisItem> _baris = [];

  int? _supplierId;
  String? _namaSupplierCadangan;
  DateTime _tanggal = DateTime.now();
  int _urutanBaris = 0;

  /// true setelah pemuatan awal (detail + referensi) selesai, berhasil atau tidak.
  bool _selesaiMuat = false;

  /// "Foto" isian saat pertama dimuat; dipakai untuk mendeteksi perubahan.
  String _isianAwal = '';

  bool _sudahCoba = false;

  /// ID numerik dari path. Null jika bukan angka (URL salah).
  int? get _idAngka => int.tryParse(widget.id);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _muatSemua();
      }
    });
  }

  @override
  void dispose() {
    _kolomFaktur.dispose();
    _kolomTanggal.dispose();
    _kolomCatatan.dispose();
    for (final b in _baris) {
      b.dispose();
    }
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // PEMUATAN DATA
  // ---------------------------------------------------------------------------

  Future<void> _muatSemua() async {
    final int? id = _idAngka;
    if (id == null) {
      setState(() {
        _selesaiMuat = true;
      });
      return;
    }

    setState(() {
      _selesaiMuat = false;
    });

    final vm = context.read<PembelianObatViewModel>();
    final ref = context.read<ReferensiViewModel>();
    await Future.wait([
      vm.muatDetail(id),
      ref.muatSupplier(),
      ref.muatObat(),
    ]);
    if (!mounted) {
      return;
    }

    setState(() {
      final PembelianObatModel? item = vm.item;
      if (item != null) {
        _isiDariModel(vm, item);
      }
      _selesaiMuat = true;
    });
  }

  /// Memindahkan data tersimpan ke kolom-kolom form.
  void _isiDariModel(PembelianObatViewModel vm, PembelianObatModel item) {
    _supplierId = _supplierIdItem(item);
    _namaSupplierCadangan = _namaSupplierItem(vm);
    _kolomFaktur.text = (_fakturItem(item) ?? '').trim();
    _kolomCatatan.text = (_catatanItem(item) ?? '').trim();
    _tanggal = _keTanggal(_tanggalItem(item)) ?? DateTime.now();
    _kolomTanggal.text = _formatTanggal(_tanggal);

    for (final b in _baris) {
      b.dispose();
    }
    _baris.clear();

    for (final d in _detailItem(vm)) {
      final _BarisItem b = _BarisItem(_urutanBaris++);
      b.obatId = _obatIdDetail(d);
      b.namaCadangan = _namaObatDetail(vm, d);
      b.jumlah.text = _angkaKeTeks(_jumlahDetail(d));
      b.harga.text = _angkaKeTeks(_hargaDetail(d));
      _baris.add(b);
    }
    if (_baris.isEmpty) {
      _baris.add(_BarisItem(_urutanBaris++));
    }

    _isianAwal = _tandaTangan();
  }

  // ---------------------------------------------------------------------------
  // STATUS FORM
  // ---------------------------------------------------------------------------

  AutovalidateMode get _modeValidasi => _sudahCoba
      ? AutovalidateMode.onUserInteraction
      : AutovalidateMode.disabled;

  /// Ringkasan seluruh isian jadi satu teks, untuk membandingkan dengan awal.
  String _tandaTangan() {
    final StringBuffer s = StringBuffer();
    s.write('${_supplierId ?? ''}|${_kolomFaktur.text.trim()}|');
    s.write('${_tanggalApi(_tanggal)}|${_kolomCatatan.text.trim()}|');
    for (final b in _baris) {
      s.write('${b.obatId ?? ''}:${b.jumlahAngka}:${b.hargaAngka};');
    }
    return s.toString();
  }

  /// true jika ada isian yang berbeda dari data tersimpan.
  bool get _adaPerubahan => _selesaiMuat && _tandaTangan() != _isianAwal;

  int get _totalHarga {
    int total = 0;
    for (final b in _baris) {
      total = total + b.subtotal;
    }
    return total;
  }

  int get _totalUnit {
    int total = 0;
    for (final b in _baris) {
      total = total + b.jumlahAngka;
    }
    return total;
  }

  int get _jumlahObatTerpilih {
    int n = 0;
    for (final b in _baris) {
      if (b.obatId != null) {
        n = n + 1;
      }
    }
    return n;
  }

  /// Halaman tujuan saat selesai / batal: detail pembelian ini, atau daftar
  /// bila ID pada URL tidak valid.
  String get _tujuanKembali {
    if (_idAngka == null) {
      return AppRoutes.stafPembelianObat;
    }
    return AppRoutes.toStafPembelianObatShow(widget.id);
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  void _saatBerubah() {
    final vm = context.read<PembelianObatViewModel>();
    if (vm.adaError && vm.item != null) {
      vm.bersihkanError();
    }
    setState(() {});
  }

  Future<void> _pilihTanggal() async {
    final DateTime sekarang = DateTime.now();
    final DateTime hariIni = DateTime(sekarang.year, sekarang.month, sekarang.day);
    // Tanggal tersimpan bisa lebih baru dari hari ini; jangan sampai picker error.
    final DateTime batasAkhir = _tanggal.isAfter(hariIni) ? _tanggal : hariIni;

    final DateTime? hasil = await showDatePicker(
      context: context,
      initialDate: _tanggal,
      firstDate: DateTime(2020),
      lastDate: batasAkhir,
      helpText: 'Pilih tanggal faktur',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (hasil == null || !mounted) {
      return;
    }
    setState(() {
      _tanggal = hasil;
      _kolomTanggal.text = _formatTanggal(hasil);
    });
    _saatBerubah();
  }

  void _tambahBaris() {
    setState(() {
      _baris.add(_BarisItem(_urutanBaris++));
    });
  }

  void _hapusBaris(_BarisItem baris) {
    if (_baris.length <= 1) {
      return;
    }
    setState(() {
      _baris.remove(baris);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => baris.dispose());
    _saatBerubah();
  }

  Future<void> _kembali() async {
    final vm = context.read<PembelianObatViewModel>();
    if (vm.sedangMenyimpan) {
      return;
    }
    if (_adaPerubahan) {
      final bool yakin = await _tanyaBuang();
      if (!yakin || !mounted) {
        return;
      }
    }
    context.go(_tujuanKembali);
  }

  Future<bool> _tanyaBuang() {
    return Notifier.konfirmasi(
      context,
      judul: 'Buang perubahan?',
      pesan: 'Perubahan yang Anda buat belum disimpan dan akan hilang.',
      teksYa: 'Buang',
      teksTidak: 'Lanjut mengubah',
      warnaYa: AppColors.danger,
    );
  }

  /// Menyusun isi request. Ubah di sini bila aturan server berbeda.
  Map<String, dynamic> _susunData() {
    final List<Map<String, dynamic>> detail = [];
    for (final b in _baris) {
      detail.add({
        'obat_id': b.obatId,
        'jumlah': b.jumlahAngka,
        'harga_beli': b.hargaAngka,
      });
    }

    final String faktur = _kolomFaktur.text.trim();
    final String catatan = _kolomCatatan.text.trim();

    return {
      'supplier_id': _supplierId,
      'no_faktur': faktur.isEmpty ? null : faktur,
      'tanggal': _tanggalApi(_tanggal),
      'catatan': catatan.isEmpty ? null : catatan,
      'detail': detail,
    };
  }

  Future<void> _simpan() async {
    final vm = context.read<PembelianObatViewModel>();
    final int? id = _idAngka;
    if (vm.sedangMenyimpan || id == null) {
      return;
    }

    FocusScope.of(context).unfocus();

    if (!_adaPerubahan) {
      Notifier.info(context, 'Belum ada perubahan yang perlu disimpan.');
      return;
    }

    setState(() {
      _sudahCoba = true;
    });

    final bool formBenar = _kunciForm.currentState?.validate() ?? false;
    if (!formBenar) {
      Notifier.peringatan(
        context,
        'Periksa kembali isian yang ditandai merah, lalu simpan lagi.',
      );
      return;
    }

    final bool berhasil = await vm.ubah(id, _susunData());
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(
        context,
        'Perubahan pembelian berhasil disimpan. Stok sudah disesuaikan.',
      );
      context.go(_tujuanKembali);
      return;
    }

    if (vm.error?.validasiGagal ?? false) {
      _kunciForm.currentState?.validate();
      Notifier.peringatan(
        context,
        vm.pesanError ?? 'Data yang dimasukkan belum benar.',
      );
    } else {
      // Mis. 409: stok tidak cukup untuk dikurangi karena sudah terpakai.
      Notifier.gagal(context, vm.pesanError ?? 'Perubahan gagal disimpan.');
      vm.bersihkanError();
    }
  }

  // ---------------------------------------------------------------------------
  // VALIDATOR (aturan lokal dulu, lalu pesan dari server bila ada)
  // ---------------------------------------------------------------------------

  String? _kesalahanServer(String kunci) {
    return context.read<PembelianObatViewModel>().kesalahanUntuk(kunci);
  }

  String? _cekSupplier(int? nilai) {
    if (nilai == null) {
      return 'Supplier wajib dipilih.';
    }
    return _kesalahanServer('supplier_id');
  }

  String? _cekFaktur(String? nilai) {
    if ((nilai ?? '').trim().length > _maksFaktur) {
      return 'No. faktur maksimal $_maksFaktur karakter.';
    }
    return _kesalahanServer('no_faktur');
  }

  String? _cekTanggal(String? nilai) {
    if (_kolomTanggal.text.isEmpty) {
      return 'Tanggal faktur wajib diisi.';
    }
    return _kesalahanServer('tanggal');
  }

  String? _cekCatatan(String? nilai) {
    if ((nilai ?? '').trim().length > _maksCatatan) {
      return 'Catatan maksimal $_maksCatatan karakter.';
    }
    return _kesalahanServer('catatan');
  }

  String? _cekObat(int? nilai, int indeks) {
    if (nilai == null) {
      return 'Pilih obat.';
    }
    return _kesalahanServer('detail.$indeks.obat_id');
  }

  String? _cekJumlah(String? nilai, int indeks) {
    if (_keAngka(nilai ?? '') < 1) {
      return 'Minimal 1.';
    }
    return _kesalahanServer('detail.$indeks.jumlah');
  }

  String? _cekHarga(String? nilai, int indeks) {
    if (_keAngka(nilai ?? '') < 1) {
      return 'Isi harga beli.';
    }
    return _kesalahanServer('detail.$indeks.harga_beli');
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PembelianObatViewModel>();
    final ref = context.watch<ReferensiViewModel>();

    Widget isi;
    if (!_selesaiMuat) {
      isi = const _SkeletonForm();
    } else if (_idAngka == null || vm.item == null) {
      final bool tidakAda = _idAngka == null || (vm.error?.tidakDitemukan ?? false);
      isi = _KartuGagalMuat(
        judul: tidakAda ? 'Data pembelian tidak ditemukan' : 'Formulir belum bisa dibuka',
        pesan: _idAngka == null
            ? 'Alamat halaman tidak valid.'
            : (vm.pesanError ?? 'Data pembelian gagal dimuat.'),
        bisaUlangi: !tidakAda,
        onUlangi: () {
          vm.bersihkanError();
          _muatSemua();
        },
        onKembali: () => context.go(AppRoutes.stafPembelianObat),
      );
    } else {
      isi = _buatForm(context, vm, ref);
    }

    return PopScope(
      canPop: !(_adaPerubahan || vm.sedangMenyimpan),
      onPopInvokedWithResult: (sudahKeluar, hasil) async {
        if (sudahKeluar || vm.sedangMenyimpan) {
          return;
        }
        final bool yakin = await _tanyaBuang();
        if (yakin && mounted) {
          context.go(_tujuanKembali);
        }
      },
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buatHeader(context, vm),
              const SizedBox(height: AppSpacing.s6),
              isi,
            ],
          ),
        ),
      ),
    );
  }

  // ---- Header ---------------------------------------------------------------

  Widget _buatHeader(BuildContext context, PembelianObatViewModel vm) {
    final tema = Theme.of(context);

    String subjudul = 'Ubah data faktur dan item obat. Stok disesuaikan otomatis.';
    final PembelianObatModel? item = vm.item;
    if (_selesaiMuat && item != null) {
      final String faktur = (_fakturItem(item) ?? '').trim();
      subjudul = faktur.isEmpty
          ? 'Pembelian tanpa no. faktur. Stok disesuaikan otomatis.'
          : 'Faktur $faktur. Stok disesuaikan otomatis.';
    }

    final Widget teks = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Ubah Pembelian Obat', style: tema.textTheme.headlineSmall),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          subjudul,
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text('Kolom bertanda * wajib diisi.', style: tema.textTheme.bodySmall),
      ],
    );

    final Widget tombol = OutlinedButton.icon(
      onPressed: vm.sedangMenyimpan ? null : _kembali,
      icon: const Icon(Icons.arrow_back),
      label: const Text('Kembali'),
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

  // ---- Form -----------------------------------------------------------------

  Widget _buatForm(
    BuildContext context,
    PembelianObatViewModel vm,
    ReferensiViewModel ref,
  ) {
    return Form(
      key: _kunciForm,
      autovalidateMode: _modeValidasi,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _KotakInfo(
            ikon: Icons.info_outline,
            pesan: 'Mengubah jumlah item akan menyesuaikan stok obat. '
                'Jika stok sudah terpakai dan tidak cukup untuk dikurangi, '
                'perubahan akan ditolak.',
          ),
          const SizedBox(height: AppSpacing.s4),
          _buatKartuFaktur(context, vm, ref),
          const SizedBox(height: AppSpacing.s6),
          _buatKartuItem(context, vm, ref),
          const SizedBox(height: AppSpacing.s6),
          _buatRingkasanDanAksi(context, vm),
          const SizedBox(height: AppSpacing.s6),
        ],
      ),
    );
  }

  // ---- Kartu 1: informasi faktur -------------------------------------------

  Widget _buatKartuFaktur(
    BuildContext context,
    PembelianObatViewModel vm,
    ReferensiViewModel ref,
  ) {
    final bool terkunci = vm.sedangMenyimpan;

    // Supplier tersimpan yang tidak ada di daftar referensi tetap ditampilkan.
    final bool adaDiDaftar = ref.daftarSupplier.any((s) => _idSupplier(s) == _supplierId);
    final List<DropdownMenuItem<int>> itemSupplier = [
      for (final s in ref.daftarSupplier)
        DropdownMenuItem<int>(
          value: _idSupplier(s),
          child: Text(_namaSupplier(s), maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      if (_supplierId != null && !adaDiDaftar)
        DropdownMenuItem<int>(
          value: _supplierId,
          child: Text(
            (_namaSupplierCadangan ?? '').trim().isEmpty
                ? 'Supplier #$_supplierId'
                : _namaSupplierCadangan!.trim(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
    ];

    final Widget supplier = DropdownButtonFormField<int>(
      // ignore: deprecated_member_use
      value: _supplierId,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Supplier *',
        prefixIcon: Icon(Icons.local_shipping_outlined),
      ),
      hint: const Text('Pilih supplier'),
      items: itemSupplier,
      onChanged: terkunci
          ? null
          : (nilai) {
              setState(() {
                _supplierId = nilai;
              });
              _saatBerubah();
            },
      validator: _cekSupplier,
    );

    final Widget faktur = TextFormField(
      controller: _kolomFaktur,
      enabled: !terkunci,
      maxLength: _maksFaktur,
      textInputAction: TextInputAction.next,
      textCapitalization: TextCapitalization.characters,
      decoration: const InputDecoration(
        labelText: 'No. Faktur',
        hintText: 'Contoh: INV-2026-001',
        helperText: 'Boleh dikosongkan bila tidak ada faktur.',
        prefixIcon: Icon(Icons.receipt_long_outlined),
        counterText: '',
      ),
      onChanged: (_) => _saatBerubah(),
      validator: _cekFaktur,
    );

    final Widget tanggal = TextFormField(
      controller: _kolomTanggal,
      enabled: !terkunci,
      readOnly: true,
      onTap: _pilihTanggal,
      decoration: InputDecoration(
        labelText: 'Tanggal Faktur *',
        prefixIcon: const Icon(Icons.event_outlined),
        suffixIcon: IconButton(
          tooltip: 'Pilih tanggal',
          icon: const Icon(Icons.calendar_month_outlined),
          onPressed: terkunci ? null : _pilihTanggal,
        ),
      ),
      validator: _cekTanggal,
    );

    final Widget catatan = TextFormField(
      controller: _kolomCatatan,
      enabled: !terkunci,
      maxLength: _maksCatatan,
      maxLines: 3,
      minLines: 2,
      textInputAction: TextInputAction.newline,
      decoration: const InputDecoration(
        labelText: 'Catatan',
        hintText: 'Misalnya: pembayaran tempo 14 hari, barang diterima lengkap.',
        alignLabelWithHint: true,
      ),
      onChanged: (_) => _saatBerubah(),
      validator: _cekCatatan,
    );

    return _KartuBagian(
      ikon: Icons.description_outlined,
      judul: 'Informasi Faktur',
      deskripsi: 'Data umum pembelian sesuai faktur dari supplier.',
      anak: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _GridKolom(anak: [supplier, faktur, tanggal]),
          const SizedBox(height: AppSpacing.s4),
          catatan,
        ],
      ),
    );
  }

  // ---- Kartu 2: item obat ---------------------------------------------------

  Widget _buatKartuItem(
    BuildContext context,
    PembelianObatViewModel vm,
    ReferensiViewModel ref,
  ) {
    final tema = Theme.of(context);
    final bool terkunci = vm.sedangMenyimpan;
    final String? galatDetail = _kesalahanServer('detail');

    final List<Widget> daftarBaris = [];
    for (int i = 0; i < _baris.length; i++) {
      daftarBaris.add(_buatBarisItem(context, i, _baris[i], ref, terkunci));
      if (i < _baris.length - 1) {
        daftarBaris.add(const SizedBox(height: AppSpacing.s3));
      }
    }

    final bool semuaObatTerpakai = ref.daftarObat.isNotEmpty &&
        _jumlahObatTerpilih >= ref.daftarObat.length;

    return _KartuBagian(
      ikon: Icons.medication_outlined,
      judul: 'Item Obat',
      deskripsi: 'Ubah, tambah, atau hapus obat sesuai faktur. Satu obat hanya satu baris.',
      anak: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...daftarBaris,
          if (galatDetail != null) ...[
            const SizedBox(height: AppSpacing.s2),
            Text(
              galatDetail,
              style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.error),
            ),
          ],
          const SizedBox(height: AppSpacing.s4),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: (terkunci || semuaObatTerpakai || ref.daftarObat.isEmpty)
                  ? null
                  : _tambahBaris,
              icon: const Icon(Icons.add),
              label: const Text('Tambah Obat'),
            ),
          ),
          if (semuaObatTerpakai) ...[
            const SizedBox(height: AppSpacing.s2),
            Text('Semua obat sudah ada di daftar.', style: tema.textTheme.bodySmall),
          ],
        ],
      ),
    );
  }

  Widget _buatBarisItem(
    BuildContext context,
    int indeks,
    _BarisItem baris,
    ReferensiViewModel ref,
    bool terkunci,
  ) {
    final tema = Theme.of(context);

    final Set<int> dipakaiBarisLain = {};
    for (final b in _baris) {
      if (b != baris && b.obatId != null) {
        dipakaiBarisLain.add(b.obatId!);
      }
    }

    // Obat tersimpan yang tidak ada di daftar referensi tetap ditampilkan.
    final bool adaDiDaftar = ref.daftarObat.any((o) => _idObat(o) == baris.obatId);
    final List<DropdownMenuItem<int>> itemObat = [
      for (final o in ref.daftarObat)
        if (!dipakaiBarisLain.contains(_idObat(o)))
          DropdownMenuItem<int>(
            value: _idObat(o),
            child: Text(_namaObat(o), maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
      if (baris.obatId != null && !adaDiDaftar)
        DropdownMenuItem<int>(
          value: baris.obatId,
          child: Text(
            (baris.namaCadangan ?? '').trim().isEmpty
                ? 'Obat #${baris.obatId}'
                : baris.namaCadangan!.trim(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
    ];

    final Widget obat = DropdownButtonFormField<int>(
      key: ValueKey('obat-${baris.kunci}'),
      // ignore: deprecated_member_use
      value: baris.obatId,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Obat *',
        prefixIcon: Icon(Icons.medication_liquid_outlined),
      ),
      hint: const Text('Pilih obat'),
      items: itemObat,
      onChanged: terkunci
          ? null
          : (nilai) {
              setState(() {
                baris.obatId = nilai;
              });
              _saatBerubah();
            },
      validator: (nilai) => _cekObat(nilai, indeks),
    );

    final Widget jumlah = TextFormField(
      controller: baris.jumlah,
      enabled: !terkunci,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.next,
      inputFormatters: const [_FormatRibuan(maksDigit: 6)],
      decoration: const InputDecoration(labelText: 'Jumlah *', hintText: '0'),
      onChanged: (_) => _saatBerubah(),
      validator: (nilai) => _cekJumlah(nilai, indeks),
    );

    final Widget harga = TextFormField(
      controller: baris.harga,
      enabled: !terkunci,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      inputFormatters: const [_FormatRibuan(maksDigit: 10)],
      decoration: const InputDecoration(
        labelText: 'Harga Beli per Unit *',
        hintText: '0',
        prefixText: 'Rp ',
      ),
      onChanged: (_) => _saatBerubah(),
      validator: (nilai) => _cekHarga(nilai, indeks),
    );

    final Widget subtotal = InputDecorator(
      decoration: const InputDecoration(labelText: 'Subtotal'),
      child: Text(
        baris.subtotal == 0 ? '-' : _rupiah(baris.subtotal),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: tema.textTheme.titleSmall,
      ),
    );

    final bool bisaHapus = !terkunci && _baris.length > 1;
    final Widget hapus = IconButton(
      tooltip: _baris.length <= 1 ? 'Minimal satu item obat' : 'Hapus item ${indeks + 1}',
      icon: Icon(Icons.delete_outline, color: bisaHapus ? AppColors.danger : null),
      onPressed: bisaHapus ? () => _hapusBaris(baris) : null,
    );

    return Semantics(
      container: true,
      label: 'Item obat ${indeks + 1}',
      child: Container(
        key: ValueKey('baris-${baris.kunci}'),
        padding: const EdgeInsets.all(AppSpacing.s3),
        decoration: BoxDecoration(
          color: tema.colorScheme.surfaceContainerLow,
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: tema.colorScheme.outlineVariant),
        ),
        child: LayoutBuilder(
          builder: (context, c) {
            if (c.maxWidth >= 840) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: obat),
                  const SizedBox(width: AppSpacing.s3),
                  Expanded(flex: 2, child: jumlah),
                  const SizedBox(width: AppSpacing.s3),
                  Expanded(flex: 3, child: harga),
                  const SizedBox(width: AppSpacing.s3),
                  Expanded(flex: 3, child: subtotal),
                  const SizedBox(width: AppSpacing.s1),
                  hapus,
                ],
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('Item ${indeks + 1}', style: tema.textTheme.titleSmall),
                    ),
                    hapus,
                  ],
                ),
                const SizedBox(height: AppSpacing.s2),
                obat,
                const SizedBox(height: AppSpacing.s3),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 2, child: jumlah),
                    const SizedBox(width: AppSpacing.s3),
                    Expanded(flex: 3, child: harga),
                  ],
                ),
                const SizedBox(height: AppSpacing.s3),
                subtotal,
              ],
            );
          },
        ),
      ),
    );
  }

  // ---- Ringkasan + tombol aksi ---------------------------------------------

  Widget _buatRingkasanDanAksi(BuildContext context, PembelianObatViewModel vm) {
    final tema = Theme.of(context);
    final bool terkunci = vm.sedangMenyimpan;

    final Widget ringkasan = Container(
      padding: const EdgeInsets.all(AppSpacing.s4),
      decoration: BoxDecoration(
        color: tema.colorScheme.primaryContainer,
        borderRadius: AppRadius.xlAll,
      ),
      child: Wrap(
        spacing: AppSpacing.s8,
        runSpacing: AppSpacing.s3,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _AngkaRingkasan(label: 'Jenis obat', nilai: _jumlahObatTerpilih.toString()),
          _AngkaRingkasan(label: 'Total unit', nilai: _titikRibuan(_totalUnit.toString())),
          _AngkaRingkasan(label: 'Total pembelian', nilai: _rupiah(_totalHarga), besar: true),
        ],
      ),
    );

    final Widget batal = OutlinedButton(
      onPressed: terkunci ? null : _kembali,
      child: const Text('Batal'),
    );

    final Widget simpan = FilledButton.icon(
      onPressed: terkunci ? null : _simpan,
      icon: terkunci
          ? SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: tema.colorScheme.onPrimary,
              ),
            )
          : const Icon(Icons.save_outlined),
      label: Text(terkunci ? 'Menyimpan...' : 'Simpan Perubahan'),
    );

    final Widget aksi = context.isMobile
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              simpan,
              const SizedBox(height: AppSpacing.s3),
              batal,
            ],
          )
        : Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              batal,
              const SizedBox(width: AppSpacing.s3),
              simpan,
            ],
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ringkasan,
        const SizedBox(height: AppSpacing.s4),
        aksi,
      ],
    );
  }
}

// =============================================================================
// KOMPONEN KECIL
// =============================================================================

class _KartuBagian extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String deskripsi;
  final Widget anak;

  const _KartuBagian({
    required this.ikon,
    required this.judul,
    required this.deskripsi,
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: tema.colorScheme.primaryContainer,
                  borderRadius: AppRadius.lgAll,
                ),
                child: Icon(ikon, color: tema.colorScheme.primary),
              ),
              const SizedBox(width: AppSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(judul, style: tema.textTheme.titleMedium),
                    ),
                    Text(deskripsi, style: tema.textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s4),
          const Divider(),
          const SizedBox(height: AppSpacing.s4),
          anak,
        ],
      ),
    );
  }
}

class _GridKolom extends StatelessWidget {
  final List<Widget> anak;

  const _GridKolom({required this.anak});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final int kolom = c.maxWidth >= 900 ? 3 : (c.maxWidth >= 560 ? 2 : 1);
        const double jarak = AppSpacing.s4;
        final double lebar = (c.maxWidth - jarak * (kolom - 1)) / kolom;

        return Wrap(
          spacing: jarak,
          runSpacing: jarak,
          children: [
            for (final w in anak) SizedBox(width: lebar, child: w),
          ],
        );
      },
    );
  }
}

class _AngkaRingkasan extends StatelessWidget {
  final String label;
  final String nilai;
  final bool besar;

  const _AngkaRingkasan({
    required this.label,
    required this.nilai,
    this.besar = false,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final Color warna = tema.colorScheme.onPrimaryContainer;

    return Semantics(
      label: '$label: $nilai',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: tema.textTheme.bodySmall?.copyWith(color: warna)),
          Text(
            nilai,
            style: (besar ? tema.textTheme.headlineSmall : tema.textTheme.titleMedium)
                ?.copyWith(fontWeight: FontWeight.w700, color: warna),
          ),
        ],
      ),
    );
  }
}

/// Kotak informasi biru (ikon + pesan).
class _KotakInfo extends StatelessWidget {
  final IconData ikon;
  final String pesan;

  const _KotakInfo({required this.ikon, required this.pesan});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s4),
      decoration: BoxDecoration(
        color: const Color(0xFFE0F2FE),
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: const Color(0xFF7DD3FC)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ikon, color: const Color(0xFF0369A1)),
          const SizedBox(width: AppSpacing.s3),
          Expanded(
            child: Text(
              pesan,
              style: tema.textTheme.bodyMedium?.copyWith(color: const Color(0xFF0C4A6E)),
            ),
          ),
        ],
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

/// Kerangka (skeleton) form saat data sedang dimuat; bentuknya meniru kartu asli.
class _SkeletonForm extends StatelessWidget {
  const _SkeletonForm();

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

  Widget _kartu(BuildContext context, List<Widget> isi) {
    final tema = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.s6),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: isi,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Memuat formulir',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _kartu(context, [
              _kotak(context, tinggi: 24),
              const SizedBox(height: AppSpacing.s4),
              _GridKolom(anak: [
                _kotak(context),
                _kotak(context),
                _kotak(context),
              ]),
              const SizedBox(height: AppSpacing.s4),
              _kotak(context, tinggi: 80),
            ]),
            const SizedBox(height: AppSpacing.s6),
            _kartu(context, [
              _kotak(context, tinggi: 24),
              const SizedBox(height: AppSpacing.s4),
              _kotak(context, tinggi: 72),
              const SizedBox(height: AppSpacing.s3),
              _kotak(context, tinggi: 72),
            ]),
          ],
        ),
      ),
    );
  }
}