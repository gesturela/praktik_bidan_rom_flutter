import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/obat_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman Tambah Obat (peran Admin). Dipakai oleh app_router.dart:
///   GoRoute(path: AppRoutes.adminObatCreate, builder: (_, __) => const AdminObatCreate())
///
/// Mengikuti CRUD_DESIGN.md bagian 4.A:
///   kartu form selebar area kerja, field disusun 2 kolom (1 kolom di layar
///   sempit), tombol Batal / Simpan di kanan bawah kartu.
///
/// ---------------------------------------------------------------------------
/// KONTRAK VIEW MODEL (tambahan pada AdminObatViewModel dari index.dart)
/// ---------------------------------------------------------------------------
///   Future<bool> tambah(Map<String, dynamic> data)
///       -> pakai kirim(() => _service.tambah(data)); true jika berhasil.
///
/// Data yang dikirim (nama kolom = tabel `obat`):
///   { 'nama_obat': String (maks 150), 'harga_jual': int (>= 0) }
///
/// Error validasi server (422) dibaca lewat vm.kesalahanUntuk('nama_obat')
/// dan vm.kesalahanUntuk('harga_jual'), lalu tampil di bawah field terkait.

const int _maksNama = 150;
const int _maksDigitHarga = 10; // kolom decimal(12,2) -> maksimal 10 digit bulat

// =============================================================================
// FUNGSI BANTU
// =============================================================================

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

/// "15.000" -> 15000 (null jika kosong / bukan angka)
int? _bacaHarga(String teks) {
  final String digit = teks.replaceAll('.', '').trim();
  if (digit.isEmpty) {
    return null;
  }
  return int.tryParse(digit);
}

/// Memformat angka menjadi "15.000" selagi pengguna mengetik,
/// sehingga nominal rupiah mudah dibaca dan tidak salah nol.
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

class AdminObatCreate extends StatelessWidget {
  const AdminObatCreate({super.key});

  @override
  Widget build(BuildContext context) {
    // View model khusus halaman ini; dibuang otomatis saat halaman ditutup.
    return ChangeNotifierProvider<AdminObatViewModel>(
      create: (_) => AdminObatViewModel(),
      child: const _FormTambahObat(),
    );
  }
}

class _FormTambahObat extends StatefulWidget {
  const _FormTambahObat();

  @override
  State<_FormTambahObat> createState() => _FormTambahObatState();
}

class _FormTambahObatState extends State<_FormTambahObat> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _nama = TextEditingController();
  final TextEditingController _harga = TextEditingController();
  final FocusNode _fokusNama = FocusNode();
  final FocusNode _fokusHarga = FocusNode();

  /// true jika pengguna sudah mengisi sesuatu (untuk peringatan "buang isian?").
  bool _kotor = false;

  @override
  void dispose() {
    _nama.dispose();
    _harga.dispose();
    _fokusNama.dispose();
    _fokusHarga.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // VALIDASI (sisi aplikasi; pesan memberi tahu cara memperbaiki)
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

    final bool kotorBaru = _nama.text.isNotEmpty || _harga.text.isNotEmpty;
    if (kotorBaru != _kotor) {
      setState(() {
        _kotor = kotorBaru;
      });
    }
  }

  Future<void> _simpan() async {
    final AdminObatViewModel vm = context.read<AdminObatViewModel>();
    if (vm.sedangMenyimpan) {
      return; // cegah klik ganda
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

    final bool berhasil = await vm.tambah({
      'nama_obat': nama,
      'harga_jual': harga,
    });
    if (!mounted) {
      return;
    }

    if (berhasil) {
      _kotor = false;
      Notifier.sukses(context, 'Obat "$nama" berhasil ditambahkan.');
      // Halaman daftar dibuat ulang sehingga data terbaru otomatis dimuat.
      context.go(AppRoutes.adminObat);
    } else if (vm.error != null && vm.error!.validasiGagal) {
      // 422: tampilkan pesan server di bawah field terkait.
      _form.currentState!.validate();
      Notifier.peringatan(context, 'Periksa kembali isian yang ditandai merah.');
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Obat gagal disimpan.');
    }
  }

  /// Kembali ke daftar. Jika ada isian yang belum disimpan, minta konfirmasi.
  Future<void> _batal() async {
    if (_kotor) {
      final bool yakin = await Notifier.konfirmasi(
        context,
        judul: 'Buang isian?',
        pesan: 'Data yang sudah diisi belum disimpan dan akan hilang.',
        teksYa: 'Buang',
        teksTidak: 'Lanjut mengisi',
        warnaYa: AppColors.danger,
      );
      if (yakin == false) {
        return;
      }
      if (!mounted) {
        return;
      }
    }

    _kotor = false;
    context.go(AppRoutes.adminObat);
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final AdminObatViewModel vm = context.watch<AdminObatViewModel>();
    final bool menyimpan = vm.sedangMenyimpan;

    // Tombol "kembali" bawaan perangkat juga dicegat bila ada isian belum tersimpan.
    return PopScope(
      canPop: !_kotor,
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
              _Header(onKembali: menyimpan ? null : _batal),
              const SizedBox(height: AppSpacing.s6),
              Card(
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
                        const SizedBox(height: AppSpacing.s4),
                        const _CatatanStok(),
                        const SizedBox(height: AppSpacing.s6),
                        const Divider(),
                        const SizedBox(height: AppSpacing.s4),
                        _BarisTombol(
                          menyimpan: menyimpan,
                          onBatal: _batal,
                          onSimpan: _simpan,
                        ),
                      ],
                    ),
                  ),
                ),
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
      autofocus: true,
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
  final VoidCallback? onKembali;

  const _Header({required this.onKembali});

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
                child: Text('Tambah Obat', style: tema.textTheme.headlineSmall),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Daftarkan obat baru beserta harga jualnya.',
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

/// Menjelaskan mengapa tidak ada kolom stok, agar pengguna tidak bingung
/// (menyesuaikan model mental: stok berasal dari pembelian / penyesuaian).
class _CatatanStok extends StatelessWidget {
  const _CatatanStok();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s3),
      decoration: BoxDecoration(
        color: tema.colorScheme.surfaceContainerLow,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 20, color: AppColors.info),
          const SizedBox(width: AppSpacing.s3),
          Expanded(
            child: Text(
              'Stok tidak diisi di sini. Stok obat bertambah lewat Pembelian Obat '
              'dan dikoreksi lewat Penyesuaian Stok.',
              style: tema.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _BarisTombol extends StatelessWidget {
  final bool menyimpan;
  final VoidCallback onBatal;
  final VoidCallback onSimpan;

  const _BarisTombol({
    required this.menyimpan,
    required this.onBatal,
    required this.onSimpan,
  });

  @override
  Widget build(BuildContext context) {
    final skema = Theme.of(context).colorScheme;

    final Widget tombolBatal = OutlinedButton(
      onPressed: menyimpan ? null : onBatal,
      child: const Text('Batal'),
    );

    // Saat menyimpan: tombol dikunci dan menampilkan indikator (umpan balik jelas).
    final Widget tombolSimpan = FilledButton.icon(
      onPressed: menyimpan ? null : onSimpan,
      icon: menyimpan
          ? SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: skema.onSurfaceVariant,
              ),
            )
          : const Icon(Icons.save_outlined, size: 20),
      label: Text(menyimpan ? 'Menyimpan...' : 'Simpan'),
    );

    // Layar sempit: tombol utama di atas, selebar layar (mudah dijangkau ibu jari).
    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          tombolSimpan,
          const SizedBox(height: AppSpacing.s2),
          tombolBatal,
        ],
      );
    }

    // Layar lebar: rata kanan, Batal di kiri Simpan.
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        tombolBatal,
        const SizedBox(width: AppSpacing.s3),
        tombolSimpan,
      ],
    );
  }
}