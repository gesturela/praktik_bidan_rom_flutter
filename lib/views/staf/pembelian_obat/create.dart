import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/obat_model.dart';
import '../../../models/supplier_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/staf/pembelian_obat_view_model.dart';
import '../../../view_models/staf/referensi_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// HALAMAN: TAMBAH PEMBELIAN OBAT (PERAN STAF)
// Route: AppRoutes.stafPembelianObatCreate  ->  /staf/pembelian-obat/create
// =============================================================================
//
// KONTRAK VIEW MODEL
//
// 1) `PembelianObatViewModel` (extends BaseViewModel) harus punya:
//
//      Future<bool> tambah(Map<String, dynamic> data);   // pakai kirim() di VM
//
//    Isi [data] yang dikirim halaman ini (POST /staf/pembelian-obat):
//      {
//        'supplier_id': 3,
//        'no_faktur'  : 'INV-001',        // dihilangkan bila kosong
//        'tanggal'    : '2026-12-02',     // yyyy-MM-dd
//        'catatan'    : '...',            // dihilangkan bila kosong
//        'detail'     : [
//          {'obat_id': 5, 'jumlah': 10, 'harga_beli': 2500},
//        ],
//      }
//    `dicatat_oleh` TIDAK dikirim: server mengambilnya dari token login.
//
//    Kesalahan validasi 422 dibaca lewat vm.kesalahanUntuk(...) dengan kunci:
//      'supplier_id', 'no_faktur', 'tanggal', 'catatan', 'detail',
//      'detail.0.obat_id', 'detail.0.jumlah', 'detail.0.harga_beli'
//    (format kunci bersarang bawaan Laravel).
//
// 2) `ReferensiViewModel` (staf, extends BaseViewModel) untuk isi dropdown:
//
//      List<SupplierModel> get daftarSupplier;
//      List<ObatModel>     get daftarObat;
//      Future<void> muatSupplier();   // GET /staf/referensi/supplier
//      Future<void> muatObat();       // GET /staf/referensi/obat
//
// KONTRAK MODEL
// `SupplierModel` dan `ObatModel` dibaca HANYA lewat fungsi di bagian
// "ADAPTER MODEL" di bawah. Jika nama properti di model Anda berbeda,
// cukup ubah bagian itu saja.
//   SupplierModel : id, namaSupplier
//   ObatModel     : id, namaObat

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

// =============================================================================
// FUNGSI BANTU FORMAT
// =============================================================================

const List<String> _namaBulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

/// DateTime -> "2 Des 2026".
String _formatTanggal(DateTime tgl) {
  return '${tgl.day} ${_namaBulan[tgl.month - 1]} ${tgl.year}';
}

/// DateTime -> "2026-12-02" (format yang diterima API).
String _tanggalApi(DateTime tgl) {
  final String bulan = tgl.month.toString().padLeft(2, '0');
  final String hari = tgl.day.toString().padLeft(2, '0');
  return '${tgl.year}-$bulan-$hari';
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

/// 1500000 -> "Rp 1.500.000". 0 -> "Rp 0".
String _rupiah(num nilai) {
  final int bulat = nilai.round();
  final String digit = bulat.abs().toString();
  final String teks = _titikRibuan(digit);
  return bulat < 0 ? '-Rp $teks' : 'Rp $teks';
}

/// "1.500.000" -> 1500000. Teks kosong / tidak valid -> 0.
int _keAngka(String teks) {
  return int.tryParse(teks.replaceAll('.', '').trim()) ?? 0;
}

/// Memformat angka sambil mengetik: hanya digit, otomatis diberi titik ribuan.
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
    // Buang nol di depan ("007" -> "7").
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

/// Satu baris item (obat + jumlah + harga beli) beserta controller-nya.
class _BarisItem {
  final int kunci; // unik, dipakai untuk ValueKey agar state baris tidak tertukar
  int? obatId;
  final TextEditingController jumlah = TextEditingController();
  final TextEditingController harga = TextEditingController();

  _BarisItem(this.kunci);

  int get jumlahAngka => _keAngka(jumlah.text);
  int get hargaAngka => _keAngka(harga.text);
  int get subtotal => jumlahAngka * hargaAngka;

  /// true jika baris belum disentuh sama sekali.
  bool get kosong => obatId == null && jumlah.text.isEmpty && harga.text.isEmpty;

  void dispose() {
    jumlah.dispose();
    harga.dispose();
  }
}

// =============================================================================
// PEMBUNGKUS: menyediakan view model untuk halaman ini
// =============================================================================

class StafPembelianObatCreate extends StatelessWidget {
  const StafPembelianObatCreate({super.key});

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
      child: const _HalamanCreate(),
    );
  }
}

// =============================================================================
// HALAMAN
// =============================================================================

class _HalamanCreate extends StatefulWidget {
  const _HalamanCreate();

  @override
  State<_HalamanCreate> createState() => _HalamanCreateState();
}

class _HalamanCreateState extends State<_HalamanCreate> {
  static const int _maksFaktur = 50; // varchar(50)
  static const int _maksCatatan = 255; // varchar(255)

  final GlobalKey<FormState> _kunciForm = GlobalKey<FormState>();
  final TextEditingController _kolomFaktur = TextEditingController();
  final TextEditingController _kolomTanggal = TextEditingController();
  final TextEditingController _kolomCatatan = TextEditingController();
  final List<_BarisItem> _baris = [];

  int? _supplierId;
  late DateTime _tanggal;
  int _urutanBaris = 0;

  /// Setelah tombol Simpan ditekan sekali, validasi berjalan otomatis
  /// setiap pengguna mengubah isian (bukan sebelumnya, agar tidak "mengomel").
  bool _sudahCoba = false;

  @override
  void initState() {
    super.initState();
    _tanggal = DateTime.now();
    _kolomTanggal.text = _formatTanggal(_tanggal);
    _baris.add(_BarisItem(_urutanBaris++));

    // Muat setelah frame pertama agar tidak memanggil notifyListeners saat build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _muatReferensi();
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
  // STATUS FORM
  // ---------------------------------------------------------------------------

  AutovalidateMode get _modeValidasi => _sudahCoba
      ? AutovalidateMode.onUserInteraction
      : AutovalidateMode.disabled;

  /// true jika pengguna sudah mengisi sesuatu (untuk peringatan saat keluar).
  bool get _kotor {
    if (_supplierId != null) {
      return true;
    }
    if (_kolomFaktur.text.trim().isNotEmpty ||
        _kolomCatatan.text.trim().isNotEmpty) {
      return true;
    }
    for (final b in _baris) {
      if (!b.kosong) {
        return true;
      }
    }
    return false;
  }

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

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _muatReferensi() async {
    final ref = context.read<ReferensiViewModel>();
    await Future.wait([ref.muatSupplier(), ref.muatObat()]);
  }

  /// Dipanggil setiap isian berubah: hapus error server lama + hitung ulang total.
  void _saatBerubah() {
    final vm = context.read<PembelianObatViewModel>();
    if (vm.adaError) {
      vm.bersihkanError();
    }
    setState(() {});
  }

  Future<void> _pilihTanggal() async {
    final DateTime sekarang = DateTime.now();
    final DateTime? hasil = await showDatePicker(
      context: context,
      initialDate: _tanggal,
      firstDate: DateTime(2020),
      lastDate: DateTime(sekarang.year, sekarang.month, sekarang.day),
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
    // Controller dibuang setelah frame selesai agar widget lama tidak
    // memakai controller yang sudah di-dispose.
    WidgetsBinding.instance.addPostFrameCallback((_) => baris.dispose());
    _saatBerubah();
  }

  Future<void> _kembali() async {
    final vm = context.read<PembelianObatViewModel>();
    if (vm.sedangMenyimpan) {
      return;
    }
    if (_kotor) {
      final bool yakin = await _tanyaBuang();
      if (!yakin || !mounted) {
        return;
      }
    }
    context.go(AppRoutes.stafPembelianObat);
  }

  Future<bool> _tanyaBuang() {
    return Notifier.konfirmasi(
      context,
      judul: 'Buang isian?',
      pesan: 'Data yang sudah Anda isi belum disimpan dan akan hilang.',
      teksYa: 'Buang',
      teksTidak: 'Lanjut mengisi',
      warnaYa: AppColors.danger,
    );
  }

  Future<void> _simpan() async {
    final vm = context.read<PembelianObatViewModel>();
    if (vm.sedangMenyimpan) {
      return;
    }

    FocusScope.of(context).unfocus();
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

    final List<Map<String, dynamic>> detail = [];
    for (final b in _baris) {
      detail.add({
        'obat_id': b.obatId,
        'jumlah': b.jumlahAngka,
        'harga_beli': b.hargaAngka,
      });
    }

    final Map<String, dynamic> data = {
      'supplier_id': _supplierId,
      'tanggal': _tanggalApi(_tanggal),
      'detail': detail,
    };
    final String faktur = _kolomFaktur.text.trim();
    if (faktur.isNotEmpty) {
      data['no_faktur'] = faktur;
    }
    final String catatan = _kolomCatatan.text.trim();
    if (catatan.isNotEmpty) {
      data['catatan'] = catatan;
    }

    final bool berhasil = await vm.tambah(data);
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(
        context,
        faktur.isEmpty
            ? 'Pembelian obat berhasil disimpan. Stok sudah bertambah.'
            : 'Faktur $faktur berhasil disimpan. Stok sudah bertambah.',
      );
      context.go(AppRoutes.stafPembelianObat);
      return;
    }

    if (vm.error?.validasiGagal ?? false) {
      // Jalankan validasi lagi: validator di bawah ikut membaca error server
      // (misalnya "no. faktur sudah dipakai supplier ini").
      _kunciForm.currentState?.validate();
      Notifier.peringatan(
        context,
        vm.pesanError ?? 'Data yang dimasukkan belum benar.',
      );
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Pembelian gagal disimpan.');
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
    final String teks = (nilai ?? '').trim();
    if (teks.length > _maksFaktur) {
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
    final String teks = (nilai ?? '').trim();
    if (teks.length > _maksCatatan) {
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

    final bool memuatReferensi = ref.sedangMemuat &&
        (ref.daftarSupplier.isEmpty || ref.daftarObat.isEmpty);
    final bool gagalReferensi = ref.adaError &&
        (ref.daftarSupplier.isEmpty || ref.daftarObat.isEmpty);

    Widget isi;
    if (memuatReferensi) {
      isi = const _SkeletonForm();
    } else if (gagalReferensi) {
      isi = _KartuGagalMuat(
        pesan: ref.pesanError ?? 'Data supplier dan obat gagal dimuat.',
        onUlangi: () {
          ref.bersihkanError();
          _muatReferensi();
        },
      );
    } else {
      isi = _buatForm(context, vm, ref);
    }

    // Peringatan bila pengguna menekan tombol kembali (sistem) saat form terisi.
    return PopScope(
      canPop: !(_kotor || vm.sedangMenyimpan),
      onPopInvokedWithResult: (sudahKeluar, hasil) async {
        if (sudahKeluar || vm.sedangMenyimpan) {
          return;
        }
        final bool yakin = await _tanyaBuang();
        if (yakin && mounted) {
          context.go(AppRoutes.stafPembelianObat);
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

    final Widget teks = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Tambah Pembelian Obat', style: tema.textTheme.headlineSmall),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Catat faktur dari supplier. Stok obat bertambah otomatis setelah disimpan.',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Kolom bertanda * wajib diisi.',
          style: tema.textTheme.bodySmall,
        ),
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

    final Widget supplier = DropdownButtonFormField<int>(
      // ignore: deprecated_member_use
      value: _supplierId,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Supplier *',
        prefixIcon: Icon(Icons.local_shipping_outlined),
      ),
      hint: const Text('Pilih supplier'),
      items: [
        for (final s in ref.daftarSupplier)
          DropdownMenuItem<int>(
            value: _idSupplier(s),
            child: Text(
              _namaSupplier(s),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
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

    final List<Widget> infoKosong = [];
    if (ref.daftarSupplier.isEmpty) {
      infoKosong.add(
        _KotakInfo(
          ikon: Icons.info_outline,
          pesan: 'Belum ada supplier. Tambahkan supplier lebih dulu '
              'sebelum mencatat pembelian.',
          teksTombol: 'Tambah Supplier',
          onTombol: () => context.go(AppRoutes.stafSupplierCreate),
        ),
      );
    }

    return _KartuBagian(
      ikon: Icons.description_outlined,
      judul: 'Informasi Faktur',
      deskripsi: 'Data umum pembelian sesuai faktur dari supplier.',
      anak: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...infoKosong,
          if (infoKosong.isNotEmpty) const SizedBox(height: AppSpacing.s4),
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
      daftarBaris.add(
        _buatBarisItem(context, i, _baris[i], ref, terkunci),
      );
      if (i < _baris.length - 1) {
        daftarBaris.add(const SizedBox(height: AppSpacing.s3));
      }
    }

    final bool semuaObatTerpakai = ref.daftarObat.isNotEmpty &&
        _jumlahObatTerpilih >= ref.daftarObat.length;

    return _KartuBagian(
      ikon: Icons.medication_outlined,
      judul: 'Item Obat',
      deskripsi: 'Tambahkan obat yang tertera di faktur. Satu obat hanya satu baris.',
      anak: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (ref.daftarObat.isEmpty) ...[
            _KotakInfo(
              ikon: Icons.info_outline,
              pesan: 'Belum ada data obat. Tambahkan obat lebih dulu '
                  'sebelum mencatat pembelian.',
              teksTombol: 'Tambah Obat',
              onTombol: () => context.go(AppRoutes.stafObatCreate),
            ),
            const SizedBox(height: AppSpacing.s4),
          ],
          ...daftarBaris,
          if (galatDetail != null) ...[
            const SizedBox(height: AppSpacing.s2),
            Text(
              galatDetail,
              style: tema.textTheme.bodySmall
                  ?.copyWith(color: tema.colorScheme.error),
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
            Text(
              'Semua obat sudah ada di daftar.',
              style: tema.textTheme.bodySmall,
            ),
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

    // Obat yang sudah dipilih di baris lain tidak muncul lagi
    // (tabel detail memiliki kunci unik pembelian_id + obat_id).
    final Set<int> dipakaiBarisLain = {};
    for (final b in _baris) {
      if (b != baris && b.obatId != null) {
        dipakaiBarisLain.add(b.obatId!);
      }
    }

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
      items: [
        for (final o in ref.daftarObat)
          if (!dipakaiBarisLain.contains(_idObat(o)))
            DropdownMenuItem<int>(
              value: _idObat(o),
              child: Text(
                _namaObat(o),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
      ],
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
      decoration: const InputDecoration(
        labelText: 'Jumlah *',
        hintText: '0',
      ),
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

    final Widget hapus = IconButton(
      tooltip: _baris.length <= 1
          ? 'Minimal satu item obat'
          : 'Hapus item ${indeks + 1}',
      icon: Icon(
        Icons.delete_outline,
        color: (terkunci || _baris.length <= 1)
            ? null
            : AppColors.danger,
      ),
      onPressed: (terkunci || _baris.length <= 1)
          ? null
          : () => _hapusBaris(baris),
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
            // ---- Lebar: satu baris sejajar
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

            // ---- Sempit: ditumpuk, dengan judul "Item n" + tombol hapus
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Item ${indeks + 1}',
                        style: tema.textTheme.titleSmall,
                      ),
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
          _AngkaRingkasan(
            label: 'Jenis obat',
            nilai: _jumlahObatTerpilih.toString(),
          ),
          _AngkaRingkasan(
            label: 'Total unit',
            nilai: _titikRibuan(_totalUnit.toString()),
          ),
          _AngkaRingkasan(
            label: 'Total pembelian',
            nilai: _rupiah(_totalHarga),
            besar: true,
          ),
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
      label: Text(terkunci ? 'Menyimpan...' : 'Simpan Pembelian'),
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

/// Kartu putih berjudul (rounded-xl + border) yang membentang penuh.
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

/// Menyusun kolom form: 3 kolom (lebar), 2 kolom (sedang), 1 kolom (sempit).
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

/// Angka ringkasan (label kecil di atas, nilai tebal di bawah).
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

/// Kotak informasi (ikon + pesan + tombol tindakan opsional).
class _KotakInfo extends StatelessWidget {
  final IconData ikon;
  final String pesan;
  final String? teksTombol;
  final VoidCallback? onTombol;

  const _KotakInfo({
    required this.ikon,
    required this.pesan,
    this.teksTombol,
    this.onTombol,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s4),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF3C7),
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: const Color(0xFFFCD34D)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ikon, color: const Color(0xFFB45309)),
          const SizedBox(width: AppSpacing.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pesan,
                  style: tema.textTheme.bodyMedium
                      ?.copyWith(color: const Color(0xFF78350F)),
                ),
                if (teksTombol != null && onTombol != null) ...[
                  const SizedBox(height: AppSpacing.s2),
                  TextButton(
                    onPressed: onTombol,
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF92400E),
                      padding: EdgeInsets.zero,
                    ),
                    child: Text(teksTombol!),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tampilan saat data referensi (supplier / obat) gagal dimuat.
class _KartuGagalMuat extends StatelessWidget {
  final String pesan;
  final VoidCallback onUlangi;

  const _KartuGagalMuat({required this.pesan, required this.onUlangi});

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
          Icon(Icons.cloud_off_outlined, size: 40, color: tema.colorScheme.error),
          const SizedBox(height: AppSpacing.s3),
          Text('Formulir belum bisa dibuka', style: tema.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.s1),
          Text(pesan, textAlign: TextAlign.center, style: tema.textTheme.bodyMedium),
          const SizedBox(height: AppSpacing.s4),
          FilledButton.icon(
            onPressed: onUlangi,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }
}

/// Kerangka (skeleton) form saat data supplier & obat sedang dimuat.
/// Bentuknya meniru kartu asli agar tampilan tidak "melompat".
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