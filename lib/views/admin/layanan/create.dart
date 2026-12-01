import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/layanan_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// KONTRAK DENGAN VIEW MODEL
// =============================================================================
// Halaman ini mengharapkan LayananViewModel (turunan BaseViewModel) memiliki:
//
//   Future<bool> simpan(Map<String, dynamic> data)   // dibungkus kirim()
//
// Data yang dikirim (sesuai kolom tabel `layanan`):
//   { 'nama_layanan': String, 'tarif': int, 'aktif': bool }
//
// Error validasi server (422) dibaca lewat vm.kesalahanUntuk('nama_layanan')
// dan vm.kesalahanUntuk('tarif'), lalu ditampilkan di bawah kolom terkait.
// Bila nama method berbeda (mis. tambah), ubah di _simpan() saja.
// =============================================================================

const int _maksNama = 150; // varchar(150)
const int _maksDigitTarif = 10; // decimal(12,2) -> maks 10 digit bulat

// =============================================================================
// FORMATTER TARIF: 1500000 -> "1.500.000" saat mengetik
// =============================================================================

class _FormatRibuan extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue lama,
    TextEditingValue baru,
  ) {
    String digit = baru.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digit.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    // Buang nol di depan ("007" -> "7"), sisakan satu nol bila hanya nol.
    digit = digit.replaceFirst(RegExp(r'^0+(?=\d)'), '');

    if (digit.length > _maksDigitTarif) {
      return lama;
    }

    final StringBuffer hasil = StringBuffer();
    for (int i = 0; i < digit.length; i++) {
      final int sisa = digit.length - i;
      hasil.write(digit[i]);
      if (sisa > 1 && sisa % 3 == 1) {
        hasil.write('.');
      }
    }

    final String teks = hasil.toString();
    return TextEditingValue(
      text: teks,
      selection: TextSelection.collapsed(offset: teks.length),
    );
  }
}

// =============================================================================
// HALAMAN
// =============================================================================

/// Halaman tambah layanan (Admin). Dipanggil dari app_router.dart.
class AdminLayananCreate extends StatelessWidget {
  const AdminLayananCreate({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<LayananViewModel>(
      create: (_) => LayananViewModel(),
      child: const _FormTambah(),
    );
  }
}

class _FormTambah extends StatefulWidget {
  const _FormTambah();

  @override
  State<_FormTambah> createState() => _FormTambahState();
}

class _FormTambahState extends State<_FormTambah> {
  final GlobalKey<FormState> _kunciForm = GlobalKey<FormState>();
  final TextEditingController _nama = TextEditingController();
  final TextEditingController _tarif = TextEditingController();
  final FocusNode _fokusNama = FocusNode();
  final FocusNode _fokusTarif = FocusNode();

  bool _aktif = true;

  @override
  void initState() {
    super.initState();
    // Memperbarui status "ada perubahan" (untuk peringatan sebelum keluar).
    _nama.addListener(_segarkan);
    _tarif.addListener(_segarkan);
  }

  @override
  void dispose() {
    _nama.dispose();
    _tarif.dispose();
    _fokusNama.dispose();
    _fokusTarif.dispose();
    super.dispose();
  }

  void _segarkan() => setState(() {});

  /// true bila pengguna sudah mengisi / mengubah sesuatu.
  bool get _adaPerubahan =>
      _nama.text.trim().isNotEmpty || _tarif.text.isNotEmpty || _aktif == false;

  // ---------------------------------------------------------------------------
  // VALIDASI (sisi aplikasi; aturan server tetap menjadi acuan akhir)
  // ---------------------------------------------------------------------------

  String? _validasiNama(String? nilai) {
    final String teks = (nilai ?? '').trim();
    if (teks.isEmpty) {
      return 'Nama layanan wajib diisi.';
    }
    if (teks.length > _maksNama) {
      return 'Nama layanan maksimal $_maksNama karakter.';
    }
    return null;
  }

  String? _validasiTarif(String? nilai) {
    if ((nilai ?? '').isEmpty) {
      return 'Tarif wajib diisi. Isi 0 bila belum ditentukan.';
    }
    return null;
  }

  /// "1.500.000" -> 1500000
  int _tarifAngka() {
    return int.tryParse(_tarif.text.replaceAll('.', '')) ?? 0;
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  void _kembaliKeDaftar() => context.go(AppRoutes.adminLayanan);

  /// Batal / kembali: bila ada isian, minta konfirmasi agar tidak kehilangan data.
  Future<void> _batal() async {
    if (!_adaPerubahan) {
      _kembaliKeDaftar();
      return;
    }

    final bool buang = await Notifier.konfirmasi(
      context,
      judul: 'Buang isian?',
      pesan: 'Data yang sudah Anda isi belum disimpan dan akan hilang.',
      teksYa: 'Buang',
      teksTidak: 'Lanjut Mengisi',
      warnaYa: AppColors.danger,
    );

    if (buang && mounted) {
      _kembaliKeDaftar();
    }
  }

  Future<void> _simpan() async {
    final vm = context.read<LayananViewModel>();
    if (vm.sedangMenyimpan) {
      return; // cegah klik ganda
    }

    // 1) Validasi di aplikasi
    final bool lolos = _kunciForm.currentState?.validate() ?? false;
    if (!lolos) {
      if (_validasiNama(_nama.text) != null) {
        _fokusNama.requestFocus();
      } else {
        _fokusTarif.requestFocus();
      }
      return;
    }
    FocusScope.of(context).unfocus();

    // 2) Kirim ke view model
    final String nama = _nama.text.trim();
    final bool berhasil = await vm.simpan({
      'nama_layanan': nama,
      'tarif': _tarifAngka(),
      'aktif': _aktif,
    });
    if (!mounted) {
      return;
    }

    // 3) Beri umpan balik
    if (berhasil) {
      Notifier.sukses(context, 'Layanan "$nama" berhasil ditambahkan.');
      _kembaliKeDaftar();
      return;
    }

    if (vm.error?.validasiGagal == true) {
      // Pesan per kolom tampil di bawah kolom; arahkan fokus ke yang salah.
      Notifier.peringatan(context, 'Periksa kembali isian yang ditandai merah.');
      if (vm.kesalahanUntuk('nama_layanan') != null) {
        _fokusNama.requestFocus();
      } else if (vm.kesalahanUntuk('tarif') != null) {
        _fokusTarif.requestFocus();
      }
    } else {
      Notifier.gagal(
        context,
        vm.error?.pesanLengkap ?? vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
      );
      vm.bersihkanError();
    }
  }

  /// Saat pengguna mengetik ulang, pesan error dari server dihapus.
  void _saatDiubah(LayananViewModel vm) {
    if (vm.adaError) {
      vm.bersihkanError();
    }
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<LayananViewModel>();
    final tema = Theme.of(context);
    final bool menyimpan = vm.sedangMenyimpan;

    // Tombol Kembali (sistem / gestur) ikut meminta konfirmasi bila ada isian.
    return PopScope(
      canPop: !_adaPerubahan,
      onPopInvokedWithResult: (sudahKeluar, hasil) {
        if (!sudahKeluar) {
          _batal();
        }
      },
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Kepala(onKembali: menyimpan ? null : _batal),
              const SizedBox(height: AppSpacing.s6),

              // ---- Kartu form (100% lebar)
              Container(
                padding: const EdgeInsets.all(AppSpacing.s6),
                decoration: BoxDecoration(
                  color: tema.colorScheme.surface,
                  borderRadius: AppRadius.xlAll,
                  border: Border.all(color: tema.colorScheme.outlineVariant),
                  boxShadow: AppShadows.sm,
                ),
                child: Form(
                  key: _kunciForm,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Informasi layanan',
                          style: tema.textTheme.titleMedium),
                      const SizedBox(height: AppSpacing.s1),
                      Text(
                        'Kolom bertanda * wajib diisi.',
                        style: tema.textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.s6),

                      _BarisKolom(
                        kiri: _kolomNama(vm, menyimpan),
                        kanan: _kolomTarif(vm, menyimpan),
                      ),

                      const SizedBox(height: AppSpacing.s6),
                      _KolomStatus(
                        aktif: _aktif,
                        aktifkan: !menyimpan,
                        onUbah: (nilai) => setState(() => _aktif = nilai),
                      ),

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
            ],
          ),
        ),
      ),
    );
  }

  Widget _kolomNama(LayananViewModel vm, bool menyimpan) {
    return TextFormField(
      controller: _nama,
      focusNode: _fokusNama,
      enabled: !menyimpan,
      autofocus: true,
      maxLength: _maksNama,
      textInputAction: TextInputAction.next,
      textCapitalization: TextCapitalization.words,
      onChanged: (_) => _saatDiubah(vm),
      onFieldSubmitted: (_) => _fokusTarif.requestFocus(),
      validator: _validasiNama,
      decoration: InputDecoration(
        labelText: 'Nama layanan *',
        hintText: 'Contoh: Pemeriksaan Kehamilan',
        helperText: 'Nama yang tampil saat memilih layanan kunjungan.',
        prefixIcon: const Icon(Icons.medical_services_outlined),
        errorText: vm.kesalahanUntuk('nama_layanan'),
        errorMaxLines: 2,
      ),
    );
  }

  Widget _kolomTarif(LayananViewModel vm, bool menyimpan) {
    return TextFormField(
      controller: _tarif,
      focusNode: _fokusTarif,
      enabled: !menyimpan,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      inputFormatters: [_FormatRibuan()],
      onChanged: (_) => _saatDiubah(vm),
      onFieldSubmitted: (_) => _simpan(),
      validator: _validasiTarif,
      decoration: InputDecoration(
        labelText: 'Tarif *',
        hintText: '0',
        prefixText: 'Rp ',
        helperText: 'Dalam rupiah, tanpa desimal. Isi 0 bila belum ditentukan.',
        helperMaxLines: 2,
        prefixIcon: const Icon(Icons.payments_outlined),
        errorText: vm.kesalahanUntuk('tarif'),
        errorMaxLines: 2,
      ),
    );
  }
}

// =============================================================================
// KEPALA HALAMAN
// =============================================================================

class _Kepala extends StatelessWidget {
  final VoidCallback? onKembali;
  const _Kepala({required this.onKembali});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget judul = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Tambah Layanan', style: tema.textTheme.headlineMedium),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Isi data layanan baru beserta tarifnya.',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    final Widget kembali = TextButton.icon(
      onPressed: onKembali,
      icon: const Icon(Icons.arrow_back),
      label: const Text('Kembali ke Daftar'),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        kembali,
        const SizedBox(height: AppSpacing.s2),
        judul,
      ],
    );
  }
}

// =============================================================================
// GRID FORM: 2 kolom di layar lebar, 1 kolom di layar sempit
// =============================================================================

class _BarisKolom extends StatelessWidget {
  final Widget kiri;
  final Widget kanan;
  const _BarisKolom({required this.kiri, required this.kanan});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 700) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              kiri,
              const SizedBox(height: AppSpacing.s4),
              kanan,
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 3, child: kiri),
            const SizedBox(width: AppSpacing.s6),
            Expanded(flex: 2, child: kanan),
          ],
        );
      },
    );
  }
}

// =============================================================================
// KOLOM STATUS (saklar + penjelasan akibatnya)
// =============================================================================

class _KolomStatus extends StatelessWidget {
  final bool aktif;
  final bool aktifkan; // false saat sedang menyimpan
  final ValueChanged<bool> onUbah;

  const _KolomStatus({
    required this.aktif,
    required this.aktifkan,
    required this.onUbah,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: tema.colorScheme.outline),
      ),
      child: SwitchListTile(
        value: aktif,
        onChanged: aktifkan ? onUbah : null,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.lgAll),
        secondary: Icon(
          aktif ? Icons.check_circle_outline : Icons.cancel_outlined,
          color: aktif ? AppColors.success : tema.colorScheme.onSurfaceVariant,
        ),
        title: Text(
          aktif ? 'Status: Aktif' : 'Status: Nonaktif',
          style: tema.textTheme.titleSmall,
        ),
        subtitle: Text(
          aktif
              ? 'Layanan muncul di pilihan saat mendaftarkan kunjungan.'
              : 'Layanan disembunyikan dari pilihan kunjungan baru.',
        ),
      ),
    );
  }
}

// =============================================================================
// TOMBOL SIMPAN / BATAL
// =============================================================================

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
    final Widget batal = OutlinedButton(
      onPressed: menyimpan ? null : onBatal,
      child: const Text('Batal'),
    );

    // Saat menyimpan: spinner + teks berubah, tombol nonaktif (tidak bisa klik ganda).
    final Widget simpan = FilledButton.icon(
      onPressed: menyimpan ? null : onSimpan,
      icon: menyimpan
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.save_outlined),
      label: Text(menyimpan ? 'Menyimpan...' : 'Simpan Layanan'),
    );

    // Layar sempit: tombol utama di atas, selebar layar.
    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          simpan,
          const SizedBox(height: AppSpacing.s2),
          batal,
        ],
      );
    }

    // Layar lebar: rata kanan, Batal di kiri Simpan.
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        batal,
        const SizedBox(width: AppSpacing.s3),
        simpan,
      ],
    );
  }
}