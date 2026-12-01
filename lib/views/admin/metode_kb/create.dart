import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/metode_kb_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// KONTRAK DENGAN VIEW MODEL (sesuaikan nama bila berbeda)
// =============================================================================
//
// MetodeKbViewModel extends BaseViewModel:
//   Future<bool> tambah(Map<String, dynamic> data)   // pakai kirim(); true = berhasil
//
// Kunci data yang dikirim (sesuai kolom tabel `metode_kb`):
//   'nama_metode' : String  (wajib, maks 100 karakter, unik)
//   'harga'       : int     (wajib, >= 0)
//
// Dari BaseViewModel dipakai: sedangMenyimpan, error, kesalahanUntuk(), pesanError,
// bersihkanError(). Kesalahan 422 dari server tampil di bawah kolom terkait.
//
// Pola halaman mengikuti CRUD_DESIGN.md bagian 4A:
//   kartu form full-width, grid 2 kolom, tombol Simpan/Batal rata kanan.
// =============================================================================

/// Halaman tambah Metode KB (peran Admin).
class AdminMetodeKbCreate extends StatelessWidget {
  const AdminMetodeKbCreate({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<MetodeKbViewModel>(
      create: (_) => MetodeKbViewModel(),
      child: const _FormTambah(),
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

// =============================================================================
// FORM
// =============================================================================

class _FormTambah extends StatefulWidget {
  const _FormTambah();

  @override
  State<_FormTambah> createState() => _FormTambahState();
}

class _FormTambahState extends State<_FormTambah> {
  static const int _maksNama = 100;
  static const int _maksDigitHarga = 10; // kolom decimal(12,2)

  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _nama = TextEditingController();
  final TextEditingController _harga = TextEditingController();

  /// true jika pengguna sudah mengisi sesuatu (untuk peringatan saat keluar).
  bool get _sudahDiisi =>
      _nama.text.trim().isNotEmpty || _harga.text.trim().isNotEmpty;

  @override
  void dispose() {
    _nama.dispose();
    _harga.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  /// Kembali ke daftar; jika ada isian, minta konfirmasi dulu.
  Future<void> _batal() async {
    if (_sudahDiisi) {
      final bool yakin = await Notifier.konfirmasi(
        context,
        judul: 'Buang perubahan?',
        pesan: 'Data yang sudah diisi belum disimpan dan akan hilang.',
        teksYa: 'Buang',
        teksTidak: 'Lanjut mengisi',
        warnaYa: AppColors.danger,
      );
      if (!yakin || !mounted) {
        return;
      }
    }
    context.go(AppRoutes.adminMetodeKb);
  }

  Future<void> _simpan(MetodeKbViewModel vm) async {
    if (vm.sedangMenyimpan) {
      return;
    }
    if (!(_form.currentState?.validate() ?? false)) {
      return;
    }

    final bool berhasil = await vm.tambah({
      'nama_metode': _nama.text.trim(),
      'harga': int.parse(_harga.text.trim()),
    });
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Metode KB "${_nama.text.trim()}" ditambahkan.');
      context.go(AppRoutes.adminMetodeKb);
      return;
    }

    // 422: pesan per kolom sudah tampil di bawah kolom; cukup beri tahu singkat.
    if (vm.error?.validasiGagal ?? false) {
      Notifier.peringatan(context, 'Periksa kembali isian yang ditandai.');
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Data gagal disimpan.');
    }
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Consumer<MetodeKbViewModel>(
      builder: (context, vm, _) {
        // Tombol back sistem ikut meminta konfirmasi bila ada isian.
        return PopScope(
          canPop: !_sudahDiisi,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) {
              _batal();
            }
          },
          child: SingleChildScrollView(
            child: AppContainer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Header(saatKembali: _batal),
                  const SizedBox(height: AppSpacing.s6),
                  _KartuForm(
                    vm: vm,
                    form: _form,
                    nama: _nama,
                    harga: _harga,
                    maksNama: _maksNama,
                    maksDigitHarga: _maksDigitHarga,
                    saatBerubah: () {
                      // Menghapus pesan error server begitu pengguna mengetik ulang.
                      vm.bersihkanError();
                      setState(() {});
                    },
                    saatSimpan: () => _simpan(vm),
                    saatBatal: _batal,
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
// HEADER
// =============================================================================

class _Header extends StatelessWidget {
  final VoidCallback saatKembali;

  const _Header({required this.saatKembali});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton.outlined(
          tooltip: 'Kembali ke daftar Metode KB',
          icon: const Icon(Icons.arrow_back),
          onPressed: saatKembali,
        ),
        const SizedBox(width: AppSpacing.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'Tambah Metode KB',
                  style: tema.textTheme.headlineMedium,
                ),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Isi data metode kontrasepsi baru. Kolom bertanda * wajib diisi.',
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
// KARTU FORM (full-width, grid 2 kolom)
// =============================================================================

class _KartuForm extends StatelessWidget {
  final MetodeKbViewModel vm;
  final GlobalKey<FormState> form;
  final TextEditingController nama;
  final TextEditingController harga;
  final int maksNama;
  final int maksDigitHarga;
  final VoidCallback saatBerubah;
  final VoidCallback saatSimpan;
  final VoidCallback saatBatal;

  const _KartuForm({
    required this.vm,
    required this.form,
    required this.nama,
    required this.harga,
    required this.maksNama,
    required this.maksDigitHarga,
    required this.saatBerubah,
    required this.saatSimpan,
    required this.saatBatal,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool menyimpan = vm.sedangMenyimpan;
    final bool dua = !context.isMobile;

    // ---- Kolom Nama Metode
    final Widget kolomNama = TextFormField(
      controller: nama,
      enabled: !menyimpan,
      autofocus: true,
      maxLength: maksNama,
      textInputAction: TextInputAction.next,
      textCapitalization: TextCapitalization.words,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      onChanged: (_) => saatBerubah(),
      decoration: InputDecoration(
        labelText: 'Nama Metode *',
        hintText: 'Contoh: Suntik 3 Bulan',
        prefixIcon: const Icon(Icons.family_restroom_outlined),
        helperText: 'Nama harus unik, tidak boleh sama dengan metode lain.',
        errorText: vm.kesalahanUntuk('nama_metode'),
      ),
      validator: (nilai) {
        if (nilai == null || nilai.trim().isEmpty) {
          return 'Nama metode wajib diisi.';
        }
        return null;
      },
    );

    // ---- Kolom Harga
    final int? hargaAngka = int.tryParse(harga.text.trim());
    final Widget kolomHarga = TextFormField(
      controller: harga,
      enabled: !menyimpan,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(maksDigitHarga),
      ],
      onChanged: (_) => saatBerubah(),
      onFieldSubmitted: (_) => saatSimpan(),
      decoration: InputDecoration(
        labelText: 'Harga *',
        hintText: '0',
        prefixIcon: const Icon(Icons.payments_outlined),
        prefixText: 'Rp ',
        // Pratinjau angka agar mudah dibaca (mis. 150000 -> Rp 150.000).
        helperText: hargaAngka == null
            ? 'Isi 0 jika harga belum ditentukan.'
            : 'Tampil sebagai ${_rupiah(hargaAngka)}',
        errorText: vm.kesalahanUntuk('harga'),
      ),
      validator: (nilai) {
        if (nilai == null || nilai.trim().isEmpty) {
          return 'Harga wajib diisi (isi 0 jika belum ditentukan).';
        }
        if (int.tryParse(nilai.trim()) == null) {
          return 'Harga harus berupa angka.';
        }
        return null;
      },
    );

    // ---- Tombol
    final Widget tombolBatal = OutlinedButton(
      onPressed: menyimpan ? null : saatBatal,
      child: const Text('Batal'),
    );
    final Widget tombolSimpan = FilledButton.icon(
      onPressed: menyimpan ? null : saatSimpan,
      icon: menyimpan
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.save_outlined),
      label: Text(menyimpan ? 'Menyimpan...' : 'Simpan'),
    );

    return Container(
      padding: EdgeInsets.all(context.isMobile ? AppSpacing.s4 : AppSpacing.s6),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Form(
        key: form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Informasi Metode', style: tema.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.s1),
            Text(
              'Harga akan disalin ke transaksi saat pembayaran.',
              style: tema.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.s6),

            // Grid: 2 kolom di layar lebar, 1 kolom di ponsel.
            if (dua)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: kolomNama),
                  const SizedBox(width: AppSpacing.s4),
                  Expanded(child: kolomHarga),
                ],
              )
            else ...[
              kolomNama,
              const SizedBox(height: AppSpacing.s4),
              kolomHarga,
            ],

            const SizedBox(height: AppSpacing.s6),
            const Divider(),
            const SizedBox(height: AppSpacing.s4),

            // Tombol: rata kanan di layar lebar, bertumpuk selebar layar di ponsel.
            if (dua)
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  tombolBatal,
                  const SizedBox(width: AppSpacing.s3),
                  tombolSimpan,
                ],
              )
            else ...[
              tombolSimpan,
              const SizedBox(height: AppSpacing.s2),
              tombolBatal,
            ],
          ],
        ),
      ),
    );
  }
}