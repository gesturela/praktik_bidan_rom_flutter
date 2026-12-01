import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/jenis_imunisasi_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman Tambah Jenis Imunisasi (Admin).
///
/// Mengikuti CRUD_DESIGN.md: kartu form FULL-WIDTH, grid 2 kolom (tablet/desktop)
/// atau 1 kolom (mobile), tombol Simpan/Batal di kanan bawah kartu.
///
/// KONTRAK VIEW MODEL (JenisImunisasiViewModel extends BaseViewModel):
///   Future<bool> tambah(Map<String, dynamic> data)   // pakai kirim()
///     data = {'nama_imunisasi': String, 'harga': int}
///   Error 422 dibaca lewat vm.kesalahanUntuk('nama_imunisasi' / 'harga').
class AdminJenisImunisasiCreate extends StatelessWidget {
  const AdminJenisImunisasiCreate({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<JenisImunisasiViewModel>(
      create: (_) => JenisImunisasiViewModel(),
      child: const _IsiForm(),
    );
  }
}

/// 150000 -> "Rp 150.000"
String _rupiah(int nilai) {
  final String angka = nilai.toString();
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

class _IsiForm extends StatefulWidget {
  const _IsiForm();

  @override
  State<_IsiForm> createState() => _IsiFormState();
}

class _IsiFormState extends State<_IsiForm> {
  static const int _maksNama = 100; // varchar(100)
  static const int _maksDigitHarga = 10; // decimal(12,2) -> aman 10 digit

  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _nama = TextEditingController();
  final TextEditingController _harga = TextEditingController();
  final FocusNode _fokusHarga = FocusNode();

  /// true bila pengguna sudah mengisi sesuatu (untuk peringatan "buang perubahan").
  bool get _kotor => _nama.text.trim().isNotEmpty || _harga.text.isNotEmpty;
  bool _sudahSimpan = false;

  @override
  void dispose() {
    _nama.dispose();
    _harga.dispose();
    _fokusHarga.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // VALIDASI
  // ---------------------------------------------------------------------------

  String? _cekNama(String? nilai) {
    final String teks = (nilai ?? '').trim();
    if (teks.isEmpty) {
      return 'Nama imunisasi wajib diisi.';
    }
    if (teks.length > _maksNama) {
      return 'Maksimal $_maksNama karakter.';
    }
    // Tidak ada masalah di sisi aplikasi -> tampilkan error dari server (422).
    return context.read<JenisImunisasiViewModel>().kesalahanUntuk('nama_imunisasi');
  }

  String? _cekHarga(String? nilai) {
    // Kosong dianggap 0 (harga belum ditentukan), jadi tidak error.
    return context.read<JenisImunisasiViewModel>().kesalahanUntuk('harga');
  }

  /// Hapus error server begitu pengguna mengetik ulang.
  void _saatBerubah(String _) {
    context.read<JenisImunisasiViewModel>().bersihkanError();
    setState(() {}); // memperbarui pratinjau harga
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _simpan() async {
    FocusScope.of(context).unfocus();
    final vm = context.read<JenisImunisasiViewModel>();
    if (vm.sedangMenyimpan) {
      return; // cegah kirim ganda
    }

    vm.bersihkanError();
    if (!(_form.currentState?.validate() ?? false)) {
      Notifier.peringatan(context, 'Periksa kembali isian yang ditandai merah.');
      return;
    }

    final String teksHarga = _harga.text.trim();
    final bool berhasil = await vm.tambah({
      'nama_imunisasi': _nama.text.trim(),
      'harga': teksHarga.isEmpty ? 0 : int.parse(teksHarga),
    });
    if (!mounted) {
      return;
    }

    if (berhasil) {
      _sudahSimpan = true;
      Notifier.sukses(context, '"${_nama.text.trim()}" berhasil ditambahkan.');
      context.go(AppRoutes.adminJenisImunisasi);
      return;
    }

    if (vm.error?.validasiGagal ?? false) {
      _form.currentState?.validate(); // tampilkan pesan server di bawah kolom
      Notifier.peringatan(context, 'Periksa kembali isian yang ditandai merah.');
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Data gagal disimpan. Silakan coba lagi.');
    }
  }

  /// Dipakai tombol Batal & tombol kembali di header.
  Future<void> _batal() async {
    if (await _bolehKeluar() && mounted) {
      context.go(AppRoutes.adminJenisImunisasi);
    }
  }

  /// Jika ada isian, minta konfirmasi agar data tidak hilang tanpa sengaja.
  Future<bool> _bolehKeluar() async {
    if (!_kotor || _sudahSimpan) {
      return true;
    }
    return Notifier.konfirmasi(
      context,
      judul: 'Buang isian?',
      pesan: 'Data yang sudah diisi belum disimpan dan akan hilang.',
      teksYa: 'Buang',
      teksTidak: 'Lanjut Mengisi',
      warnaYa: AppColors.danger,
    );
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<JenisImunisasiViewModel>();
    final bool menyimpan = vm.sedangMenyimpan;

    // Tombol kembali sistem (Android) ikut meminta konfirmasi bila ada isian.
    return PopScope(
      canPop: !_kotor || _sudahSimpan,
      onPopInvokedWithResult: (sudahKembali, _) async {
        if (sudahKembali) {
          return;
        }
        if (await _bolehKeluar() && mounted) {
          context.go(AppRoutes.adminJenisImunisasi);
        }
      },
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Header(onKembali: menyimpan ? null : _batal),
              const SizedBox(height: AppSpacing.s6),
              _KartuForm(
                form: _form,
                menyimpan: menyimpan,
                kolomNama: _bangunNama(menyimpan),
                kolomHarga: _bangunHarga(menyimpan),
                onSimpan: _simpan,
                onBatal: menyimpan ? null : _batal,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bangunNama(bool menyimpan) {
    return TextFormField(
      controller: _nama,
      enabled: !menyimpan,
      autofocus: true,
      maxLength: _maksNama,
      textInputAction: TextInputAction.next,
      textCapitalization: TextCapitalization.words,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: _cekNama,
      onChanged: _saatBerubah,
      onFieldSubmitted: (_) => _fokusHarga.requestFocus(),
      decoration: const InputDecoration(
        labelText: 'Nama Imunisasi *',
        hintText: 'Contoh: Hepatitis B',
        helperText: 'Nama vaksin sebagaimana akan muncul saat pemeriksaan.',
        prefixIcon: Icon(Icons.vaccines_outlined),
      ),
    );
  }

  Widget _bangunHarga(bool menyimpan) {
    final String teks = _harga.text.trim();
    final String pratinjau = teks.isEmpty
        ? 'Kosongkan atau isi 0 bila harga belum ditentukan.'
        : 'Akan tersimpan sebagai ${_rupiah(int.tryParse(teks) ?? 0)}';

    return TextFormField(
      controller: _harga,
      focusNode: _fokusHarga,
      enabled: !menyimpan,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(_maksDigitHarga),
      ],
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: _cekHarga,
      onChanged: _saatBerubah,
      onFieldSubmitted: (_) => _simpan(),
      decoration: InputDecoration(
        labelText: 'Harga',
        hintText: '0',
        prefixText: 'Rp ',
        helperText: pratinjau,
        prefixIcon: const Icon(Icons.payments_outlined),
      ),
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
          tooltip: 'Kembali ke daftar jenis imunisasi',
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
                child: Text('Tambah Jenis Imunisasi', style: tema.textTheme.headlineMedium),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Daftarkan vaksin baru beserta harganya.',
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
// KARTU FORM (full-width)
// =============================================================================

class _KartuForm extends StatelessWidget {
  final GlobalKey<FormState> form;
  final bool menyimpan;
  final Widget kolomNama;
  final Widget kolomHarga;
  final VoidCallback onSimpan;
  final VoidCallback? onBatal;

  const _KartuForm({
    required this.form,
    required this.menyimpan,
    required this.kolomNama,
    required this.kolomHarga,
    required this.onSimpan,
    required this.onBatal,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool seluler = context.isMobile;

    final tombolSimpan = FilledButton.icon(
      onPressed: menyimpan ? null : onSimpan,
      icon: menyimpan
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.save_outlined),
      label: Text(menyimpan ? 'Menyimpan...' : 'Simpan'),
    );
    final tombolBatal = OutlinedButton(
      onPressed: onBatal,
      child: const Text('Batal'),
    );

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      clipBehavior: Clip.antiAlias,
      child: Form(
        key: form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Penanda proses simpan tanpa menggeser tata letak.
            SizedBox(
              height: 3,
              child: menyimpan ? const LinearProgressIndicator() : null,
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.s6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Informasi Imunisasi', style: tema.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.s1),
                  Text('Tanda * wajib diisi.', style: tema.textTheme.bodySmall),
                  const SizedBox(height: AppSpacing.s5),

                  // Grid 2 kolom di layar >= md, 1 kolom di mobile.
                  LayoutBuilder(
                    builder: (context, c) {
                      if (c.maxWidth >= Breakpoints.md) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: kolomNama),
                            const SizedBox(width: AppSpacing.s6),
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
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            // Baris tombol: kanan bawah (desktop/tablet), bertumpuk penuh (mobile).
            Padding(
              padding: const EdgeInsets.all(AppSpacing.s4),
              child: seluler
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        tombolSimpan,
                        const SizedBox(height: AppSpacing.s2),
                        tombolBatal,
                      ],
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        tombolBatal,
                        const SizedBox(width: AppSpacing.s3),
                        tombolSimpan,
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}