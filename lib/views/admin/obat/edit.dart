import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/obat_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/obat_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman Ubah Obat (peran Admin). Dipakai oleh app_router.dart:
///   GoRoute(
///     path: AppRoutes.adminObatEdit,
///     builder: (_, state) => AdminObatEdit(id: state.pathParameters['id']!),
///   )
///
/// Pola tampilan sama dengan create.dart (CRUD_DESIGN.md bagian 4.A), ditambah:
///   - data lama dimuat dan diisikan ke form (ada skeleton & kondisi error),
///   - tombol Simpan aktif hanya jika ada perubahan,
///   - ringkasan perubahan harga + penjelasan dampaknya,
///   - tombol "Kembalikan" ke data awal.
///
/// ---------------------------------------------------------------------------
/// KONTRAK VIEW MODEL (tambahan pada AdminObatViewModel)
/// ---------------------------------------------------------------------------
///   ObatModel? get obat
///       -> detail obat yang sedang diubah (null selama belum / gagal dimuat).
///   Future<void> muatDetail(String id)
///       -> pakai jalankan(); mengisi `obat`.
///   Future<bool> ubah(String id, Map<String, dynamic> data)
///       -> pakai kirim(() => _service.ubah(id, data)); true jika berhasil.
///
/// Data yang dikirim: { 'nama_obat': String (maks 150), 'harga_jual': int (>= 0) }
/// ObatModel dipakai lewat: id, namaObat, hargaJual (num atau String desimal).

const int _maksNama = 150;
const int _maksDigitHarga = 10; // kolom decimal(12,2) -> maksimal 10 digit bulat

// =============================================================================
// FUNGSI BANTU
// =============================================================================

/// Decimal dari Laravel sering datang sebagai String ("15000.00").
double _keDouble(dynamic nilai) {
  if (nilai is num) {
    return nilai.toDouble();
  }
  if (nilai is String) {
    return double.tryParse(nilai) ?? 0;
  }
  return 0;
}

/// "15000" -> "15.000"
String _beriTitik(String digit) {
  final StringBuffer hasil = StringBuffer();

  for (int i = 0; i < digit.length; i++) {
    final int sisa = digit.length - i;
    hasil.write(digit[i]);
    if (sisa > 1 && sisa % 3 == 1) {
      hasil.write('.');
    }
  }
  return hasil.toString();
}

/// 15000 -> "Rp 15.000"
String _rupiah(int angka) {
  return 'Rp ${_beriTitik(angka.toString())}';
}

/// "15.000" -> 15000 (null jika kosong / bukan angka)
int? _bacaHarga(String teks) {
  final String digit = teks.replaceAll('.', '').trim();
  if (digit.isEmpty) {
    return null;
  }
  return int.tryParse(digit);
}

/// 7 -> "OBT-007"
String _kode(ObatModel obat) {
  return 'OBT-${obat.id.toString().padLeft(3, '0')}';
}

/// Memformat angka menjadi "15.000" selagi pengguna mengetik.
class _FormatRibuan extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue lama,
    TextEditingValue baru,
  ) {
    final String digit = baru.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digit.isEmpty) {
      return const TextEditingValue(text: '');
    }

    // Buang angka nol di depan: "007" -> "7"
    final String bersih = int.parse(digit).toString();
    final String rapi = _beriTitik(bersih);

    return TextEditingValue(
      text: rapi,
      selection: TextSelection.collapsed(offset: rapi.length),
    );
  }
}

// =============================================================================
// HALAMAN
// =============================================================================

class AdminObatEdit extends StatelessWidget {
  final String id; // dari path /admin/obat/:id/edit

  const AdminObatEdit({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    // View model khusus halaman ini; langsung memuat data obat yang diubah.
    return ChangeNotifierProvider<AdminObatViewModel>(
      create: (_) => AdminObatViewModel()..muatDetail(id),
      child: _FormUbahObat(id: id),
    );
  }
}

class _FormUbahObat extends StatefulWidget {
  final String id;

  const _FormUbahObat({required this.id});

  @override
  State<_FormUbahObat> createState() => _FormUbahObatState();
}

class _FormUbahObatState extends State<_FormUbahObat> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _nama = TextEditingController();
  final TextEditingController _harga = TextEditingController();
  final FocusNode _fokusNama = FocusNode();
  final FocusNode _fokusHarga = FocusNode();

  // Nilai awal (untuk mendeteksi perubahan & tombol "Kembalikan").
  bool _terisi = false;
  String _namaAwal = '';
  String _hargaAwal = '';

  @override
  void dispose() {
    _nama.dispose();
    _harga.dispose();
    _fokusNama.dispose();
    _fokusHarga.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // STATUS FORM
  // ---------------------------------------------------------------------------

  /// true jika isi form berbeda dari data awal.
  bool get _berubah {
    if (!_terisi) {
      return false;
    }
    return _nama.text.trim() != _namaAwal || _harga.text != _hargaAwal;
  }

  /// Mengisi form SEKALI saat data obat pertama kali tersedia.
  void _isiAwal(ObatModel obat) {
    if (_terisi) {
      return;
    }
    _namaAwal = obat.namaObat;
    _hargaAwal = _beriTitik(_keDouble(obat.hargaJual).round().toString());
    _nama.text = _namaAwal;
    _harga.text = _hargaAwal;
    _terisi = true;
  }

  // ---------------------------------------------------------------------------
  // VALIDASI
  // ---------------------------------------------------------------------------

  String? _cekNama(String? nilai) {
    final String teks = (nilai ?? '').trim();
    if (teks.isEmpty) {
      return 'Nama obat wajib diisi.';
    }
    if (teks.length < 2) {
      return 'Nama obat minimal 2 karakter.';
    }
    if (teks.length > _maksNama) {
      return 'Nama obat maksimal $_maksNama karakter.';
    }
    return null;
  }

  String? _cekHarga(String? nilai) {
    final int? angka = _bacaHarga(nilai ?? '');
    if (angka == null) {
      return 'Harga jual wajib diisi. Isi 0 jika belum ditetapkan.';
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  void _saatBerubah() {
    final AdminObatViewModel vm = context.read<AdminObatViewModel>();

    // Pengguna mulai memperbaiki isian -> hapus pesan error dari server.
    if (vm.adaError) {
      vm.bersihkanError();
    }
    setState(() {}); // memperbarui status tombol Simpan & ringkasan harga
  }

  void _kembalikan() {
    // Mengubah controller otomatis memicu validasi ulang pada field.
    _nama.text = _namaAwal;
    _harga.text = _hargaAwal;
    context.read<AdminObatViewModel>().bersihkanError();
    setState(() {});
  }

  Future<void> _simpan() async {
    final AdminObatViewModel vm = context.read<AdminObatViewModel>();
    if (vm.sedangMenyimpan) {
      return; // cegah klik ganda
    }
    if (!_berubah) {
      return; // tidak ada yang perlu disimpan
    }

    // Validasi dulu. Jika gagal, fokus dipindah ke kolom bermasalah pertama.
    if (_form.currentState!.validate() == false) {
      if (_cekNama(_nama.text) != null) {
        _fokusNama.requestFocus();
      } else {
        _fokusHarga.requestFocus();
      }
      return;
    }

    FocusScope.of(context).unfocus();

    final String nama = _nama.text.trim();
    final int harga = _bacaHarga(_harga.text) ?? 0;

    final bool berhasil = await vm.ubah(widget.id, {
      'nama_obat': nama,
      'harga_jual': harga,
    });
    if (!mounted) {
      return;
    }

    if (berhasil) {
      // Samakan nilai awal agar PopScope tidak menahan perpindahan halaman.
      _namaAwal = nama;
      _hargaAwal = _harga.text;
      Notifier.sukses(context, 'Perubahan obat "$nama" berhasil disimpan.');
      context.go(AppRoutes.adminObat);
    } else if (vm.error != null && vm.error!.validasiGagal) {
      // 422: tampilkan pesan server di bawah field terkait.
      _form.currentState!.validate();
      Notifier.peringatan(context, 'Periksa kembali isian yang ditandai merah.');
    } else if (vm.error != null && vm.error!.tidakDitemukan) {
      // 404: data sudah dihapus (mis. oleh admin lain) saat form terbuka.
      Notifier.gagal(context, vm.pesanError ?? 'Data obat sudah tidak ada.');
      _namaAwal = _nama.text.trim();
      _hargaAwal = _harga.text;
      context.go(AppRoutes.adminObat);
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Perubahan obat gagal disimpan.');
    }
  }

  /// Kembali ke daftar. Jika ada perubahan yang belum disimpan, minta konfirmasi.
  Future<void> _batal() async {
    if (_berubah) {
      final bool yakin = await Notifier.konfirmasi(
        context,
        judul: 'Buang perubahan?',
        pesan: 'Perubahan yang sudah dibuat belum disimpan dan akan hilang.',
        teksYa: 'Buang',
        teksTidak: 'Lanjut mengubah',
        warnaYa: AppColors.danger,
      );
      if (yakin == false) {
        return;
      }
      if (!mounted) {
        return;
      }
    }

    // Samakan nilai awal agar PopScope tidak menahan perpindahan halaman.
    _namaAwal = _nama.text.trim();
    _hargaAwal = _harga.text;
    context.go(AppRoutes.adminObat);
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final AdminObatViewModel vm = context.watch<AdminObatViewModel>();
    final ObatModel? obat = vm.obat;

    if (obat != null) {
      _isiAwal(obat);
    }

    return PopScope(
      canPop: !_berubah,
      onPopInvokedWithResult: (didPop, hasil) {
        if (didPop) {
          return;
        }
        _batal();
      },
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(
                kode: obat == null ? null : _kode(obat),
                onKembali: vm.sedangMenyimpan ? null : _batal,
              ),
              const SizedBox(height: AppSpacing.s6),
              _isiHalaman(vm, obat),
            ],
          ),
        ),
      ),
    );
  }

  /// Memilih tampilan: memuat -> error -> form.
  Widget _isiHalaman(AdminObatViewModel vm, ObatModel? obat) {
    // 1) Sedang memuat data lama -> skeleton berbentuk form.
    if (obat == null && vm.sedangMemuat) {
      return const _SkeletonForm();
    }

    // 2) Gagal memuat / tidak ditemukan.
    if (obat == null) {
      final bool hilang = vm.error != null && vm.error!.tidakDitemukan;

      return Card(
        child: _KeadaanError(
          ikon: hilang
              ? Icons.search_off
              : (vm.error != null && vm.error!.masalahJaringan
                  ? Icons.wifi_off_outlined
                  : Icons.error_outline),
          judul: hilang ? 'Obat tidak ditemukan' : 'Data obat gagal dimuat',
          pesan: hilang
              ? 'Data obat ini mungkin sudah dihapus. Kembali ke daftar untuk melihat data terbaru.'
              : (vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.'),
          teksTombol: hilang ? 'Kembali ke Daftar' : 'Coba Lagi',
          ikonTombol: hilang ? Icons.arrow_back : Icons.refresh,
          onTombol: hilang
              ? () => context.go(AppRoutes.adminObat)
              : () => vm.muatDetail(widget.id),
        ),
      );
    }

    // 3) Form.
    final bool menyimpan = vm.sedangMenyimpan;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s6),
        child: Form(
          key: _form,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _JudulBagian(
                ikon: Icons.medication_outlined,
                judul: 'Informasi Obat',
                keterangan: 'Kolom bertanda * wajib diisi.',
              ),
              const SizedBox(height: AppSpacing.s5),
              _susunanField(menyimpan),
              _RingkasanHarga(
                hargaLama: _bacaHarga(_hargaAwal) ?? 0,
                hargaBaru: _bacaHarga(_harga.text),
              ),
              const SizedBox(height: AppSpacing.s6),
              const Divider(),
              const SizedBox(height: AppSpacing.s4),
              _BarisTombol(
                menyimpan: menyimpan,
                berubah: _berubah,
                onBatal: _batal,
                onSimpan: _simpan,
                onKembalikan: _kembalikan,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Dua kolom di layar lebar, satu kolom di layar sempit.
  Widget _susunanField(bool menyimpan) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final Widget kolomNama = _fieldNama(menyimpan);
        final Widget kolomHarga = _fieldHarga(menyimpan);

        if (constraints.maxWidth >= 560) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: kolomNama),
              const SizedBox(width: AppSpacing.s4),
              Expanded(child: kolomHarga),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            kolomNama,
            const SizedBox(height: AppSpacing.s4),
            kolomHarga,
          ],
        );
      },
    );
  }

  Widget _fieldNama(bool menyimpan) {
    return TextFormField(
      controller: _nama,
      focusNode: _fokusNama,
      enabled: !menyimpan,
      maxLength: _maksNama,
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.next,
      onChanged: (_) => _saatBerubah(),
      onFieldSubmitted: (_) => _fokusHarga.requestFocus(),
      decoration: const InputDecoration(
        labelText: 'Nama Obat *',
        hintText: 'Contoh: Paracetamol 500 mg',
        prefixIcon: Icon(Icons.medication_outlined),
      ),
      // Kesalahan aplikasi didahulukan, lalu kesalahan dari server (422).
      validator: (nilai) {
        return _cekNama(nilai) ??
            context.read<AdminObatViewModel>().kesalahanUntuk('nama_obat');
      },
    );
  }

  Widget _fieldHarga(bool menyimpan) {
    return TextFormField(
      controller: _harga,
      focusNode: _fokusHarga,
      enabled: !menyimpan,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(_maksDigitHarga),
        _FormatRibuan(),
      ],
      onChanged: (_) => _saatBerubah(),
      onFieldSubmitted: (_) => _simpan(),
      decoration: const InputDecoration(
        labelText: 'Harga Jual *',
        hintText: '0',
        prefixText: 'Rp ',
        prefixIcon: Icon(Icons.payments_outlined),
        helperText: 'Isi 0 jika harga belum ditetapkan.',
        helperMaxLines: 2,
      ),
      validator: (nilai) {
        return _cekHarga(nilai) ??
            context.read<AdminObatViewModel>().kesalahanUntuk('harga_jual');
      },
    );
  }
}

// =============================================================================
// HEADER
// =============================================================================

class _Header extends StatelessWidget {
  final String? kode; // null selama data belum dimuat
  final VoidCallback? onKembali;

  const _Header({required this.kode, required this.onKembali});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton.outlined(
          tooltip: 'Kembali ke daftar obat',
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
                child: Text('Ubah Obat', style: tema.textTheme.headlineSmall),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                kode == null
                    ? 'Perbarui nama atau harga jual obat.'
                    : 'Perbarui nama atau harga jual obat $kode.',
                style: tema.textTheme.bodyMedium?.copyWith(
                  color: tema.colorScheme.onSurfaceVariant,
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
// KOMPONEN FORM
// =============================================================================

class _JudulBagian extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String keterangan;

  const _JudulBagian({
    required this.ikon,
    required this.judul,
    required this.keterangan,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: tema.colorScheme.primaryContainer,
            borderRadius: AppRadius.lgAll,
          ),
          child: Icon(ikon, color: tema.colorScheme.onPrimaryContainer),
        ),
        const SizedBox(width: AppSpacing.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(judul, style: tema.textTheme.titleMedium),
              Text(keterangan, style: tema.textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}

/// Muncul hanya saat harga diubah. Menjelaskan dampaknya (transaksi dan resep
/// lama menyimpan salinan harga, jadi tidak ikut berubah) supaya admin tidak
/// ragu atau salah paham sebelum menyimpan.
class _RingkasanHarga extends StatelessWidget {
  final int hargaLama;
  final int? hargaBaru;

  const _RingkasanHarga({required this.hargaLama, required this.hargaBaru});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    if (hargaBaru == null || hargaBaru == hargaLama) {
      return const SizedBox.shrink();
    }

    final bool naik = hargaBaru! > hargaLama;
    final IconData ikon = naik ? Icons.trending_up : Icons.trending_down;
    final String arah = naik ? 'naik' : 'turun';

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.s4),
      child: Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.s3),
          decoration: BoxDecoration(
            color: tema.colorScheme.surfaceContainerLow,
            borderRadius: AppRadius.lgAll,
            border: Border.all(color: tema.colorScheme.outlineVariant),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(ikon, size: 20, color: AppColors.info),
              const SizedBox(width: AppSpacing.s3),
              Expanded(
                child: Text(
                  'Harga $arah dari ${_rupiah(hargaLama)} menjadi ${_rupiah(hargaBaru!)}. '
                  'Perubahan hanya berlaku untuk transaksi dan resep berikutnya; '
                  'yang sudah tercatat tidak berubah.',
                  style: tema.textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarisTombol extends StatelessWidget {
  final bool menyimpan;
  final bool berubah;
  final VoidCallback onBatal;
  final VoidCallback onSimpan;
  final VoidCallback onKembalikan;

  const _BarisTombol({
    required this.menyimpan,
    required this.berubah,
    required this.onBatal,
    required this.onSimpan,
    required this.onKembalikan,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget tombolBatal = OutlinedButton(
      onPressed: menyimpan ? null : onBatal,
      child: const Text('Batal'),
    );

    // Saat menyimpan: tombol dikunci dan menampilkan indikator (umpan balik jelas).
    // Tanpa perubahan: tombol redup dan ada keterangan alasannya.
    final Widget tombolSimpan = FilledButton.icon(
      onPressed: (menyimpan || !berubah) ? null : onSimpan,
      icon: menyimpan
          ? SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: tema.colorScheme.onSurfaceVariant,
              ),
            )
          : const Icon(Icons.save_outlined, size: 20),
      label: Text(menyimpan ? 'Menyimpan...' : 'Simpan Perubahan'),
    );

    final Widget tombolKembalikan = TextButton.icon(
      onPressed: (menyimpan || !berubah) ? null : onKembalikan,
      icon: const Icon(Icons.undo, size: 20),
      label: const Text('Kembalikan'),
    );

    final Widget keterangan = Text(
      berubah ? 'Ada perubahan yang belum disimpan.' : 'Belum ada perubahan.',
      style: tema.textTheme.bodySmall,
    );

    // Layar sempit: tombol utama di atas, selebar layar (mudah dijangkau ibu jari).
    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          tombolSimpan,
          const SizedBox(height: AppSpacing.s2),
          tombolBatal,
          const SizedBox(height: AppSpacing.s2),
          tombolKembalikan,
          const SizedBox(height: AppSpacing.s1),
          Center(child: keterangan),
        ],
      );
    }

    // Layar lebar: keterangan & Kembalikan di kiri; Batal & Simpan di kanan.
    return Row(
      children: [
        tombolKembalikan,
        const SizedBox(width: AppSpacing.s3),
        Expanded(child: keterangan),
        tombolBatal,
        const SizedBox(width: AppSpacing.s3),
        tombolSimpan,
      ],
    );
  }
}

// =============================================================================
// KEADAAN ERROR
// =============================================================================

class _KeadaanError extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String teksTombol;
  final IconData ikonTombol;
  final VoidCallback onTombol;

  const _KeadaanError({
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

    return SizedBox(
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s6,
          vertical: AppSpacing.s10,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: tema.colorScheme.surfaceContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                ikon,
                size: 32,
                color: tema.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              judul,
              textAlign: TextAlign.center,
              style: tema.textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.s1),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Text(
                pesan,
                textAlign: TextAlign.center,
                style: tema.textTheme.bodyMedium?.copyWith(
                  color: tema.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s5),
            OutlinedButton.icon(
              onPressed: onTombol,
              icon: Icon(ikonTombol, size: 20),
              label: Text(teksTombol),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// SKELETON (loading state berbentuk form)
// =============================================================================

class _SkeletonForm extends StatelessWidget {
  const _SkeletonForm();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: 'Memuat data obat',
      child: const Card(
        child: _Kedip(
          child: Padding(
            padding: EdgeInsets.all(AppSpacing.s6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    _KotakSkeleton(lebar: 40, tinggi: 40),
                    SizedBox(width: AppSpacing.s3),
                    Expanded(child: _KotakSkeleton(tinggi: 16)),
                  ],
                ),
                SizedBox(height: AppSpacing.s5),
                Row(
                  children: [
                    Expanded(child: _KotakSkeleton(tinggi: 48)),
                    SizedBox(width: AppSpacing.s4),
                    Expanded(child: _KotakSkeleton(tinggi: 48)),
                  ],
                ),
                SizedBox(height: AppSpacing.s6),
                Align(
                  alignment: Alignment.centerRight,
                  child: _KotakSkeleton(lebar: 180, tinggi: 44),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _KotakSkeleton extends StatelessWidget {
  final double? lebar;
  final double tinggi;

  const _KotakSkeleton({this.lebar, required this.tinggi});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: lebar,
      height: tinggi,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: AppRadius.mdAll,
      ),
    );
  }
}

/// Efek berkedip lembut. Berhenti jika pengguna mematikan animasi di perangkatnya.
class _Kedip extends StatefulWidget {
  final Widget child;

  const _Kedip({required this.child});

  @override
  State<_Kedip> createState() => _KedipState();
}

class _KedipState extends State<_Kedip> with SingleTickerProviderStateMixin {
  late final AnimationController _kontrol = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late final Animation<double> _opasitas =
      Tween<double>(begin: 0.45, end: 1).animate(_kontrol);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _kontrol.stop();
    } else if (!_kontrol.isAnimating) {
      _kontrol.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _kontrol.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(opacity: _opasitas, child: widget.child);
  }
}