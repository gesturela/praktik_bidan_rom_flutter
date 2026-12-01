import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/supplier_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman tambah supplier (Admin).
///
/// Mengikuti CRUD_DESIGN.md bagian 4A (Halaman Form Input):
///  - kartu form FULL WIDTH mengisi area kerja,
///  - field disusun grid 2 kolom di layar >= md, 1 kolom di mobile,
///  - tombol Batal / Simpan di bawah form (rata kanan; di mobile selebar layar).
///
/// Prinsip UI/UX yang diterapkan:
///  - Header jelas: tombol kembali + judul + deskripsi (orientasi pengguna).
///  - Label SELALU terlihat (bukan hanya placeholder) + penanda wajib "*".
///  - Validasi di sisi klien saat pengguna selesai mengisi (bukan saat baru mengetik),
///    pesan error spesifik dan berbahasa sederhana.
///  - Kesalahan dari server (422) ditampilkan di bawah field yang bersangkutan.
///  - Umpan balik proses: tombol Simpan menampilkan spinner & form dikunci
///    selama menyimpan (mencegah klik ganda).
///  - Pengaman data: konfirmasi bila pengguna keluar saat ada isian belum disimpan.
///  - Aksesibilitas: target sentuh >= 44 dp, tooltip, Semantics, urutan fokus
///    (Enter pada keyboard pindah ke field berikutnya), tidak hanya bergantung warna.
///
/// Kontrak yang dibutuhkan dari [SupplierViewModel] (turunan BaseViewModel):
///   Future<bool> simpan(Map<String, dynamic> data)   // memanggil service.tambah
///        -> true jika berhasil; jika gagal error tersimpan di vm.error
///   kesalahanUntuk('nama_supplier' | 'no_hp' | 'alamat')  (dari BaseViewModel)
///   sedangMenyimpan, error, pesanError, bersihkanError()   (dari BaseViewModel)
///
/// Data yang dikirim (sesuai tabel `supplier`):
///   { "nama_supplier": String (maks 150), "no_hp": String? (maks 20), "alamat": String? }
class AdminSupplierCreate extends StatelessWidget {
  const AdminSupplierCreate({super.key});

  @override
  Widget build(BuildContext context) {
    // View model dibuat di sini agar halaman berdiri sendiri; app_router.dart
    // cukup memanggil `const AdminSupplierCreate()`.
    return ChangeNotifierProvider<SupplierViewModel>(
      create: (_) => SupplierViewModel(),
      child: const _SupplierCreateIsi(),
    );
  }
}

// =============================================================================
// ISI HALAMAN
// =============================================================================

class _SupplierCreateIsi extends StatefulWidget {
  const _SupplierCreateIsi();

  @override
  State<_SupplierCreateIsi> createState() => _SupplierCreateIsiState();
}

class _SupplierCreateIsiState extends State<_SupplierCreateIsi> {
  static const int _maksNama = 150;
  static const int _maksHp = 20;

  final GlobalKey<FormState> _kunciForm = GlobalKey<FormState>();
  final TextEditingController _kontrolNama = TextEditingController();
  final TextEditingController _kontrolHp = TextEditingController();
  final TextEditingController _kontrolAlamat = TextEditingController();
  final FocusNode _fokusNama = FocusNode();
  final FocusNode _fokusHp = FocusNode();
  final FocusNode _fokusAlamat = FocusNode();

  /// true jika ada isian yang belum disimpan.
  bool _adaPerubahan = false;

  @override
  void initState() {
    super.initState();
    _kontrolNama.addListener(_cekPerubahan);
    _kontrolHp.addListener(_cekPerubahan);
    _kontrolAlamat.addListener(_cekPerubahan);

    // Kursor langsung di kolom pertama agar pengguna bisa langsung mengetik.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _fokusNama.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _kontrolNama.dispose();
    _kontrolHp.dispose();
    _kontrolAlamat.dispose();
    _fokusNama.dispose();
    _fokusHp.dispose();
    _fokusAlamat.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // STATE LOKAL
  // ---------------------------------------------------------------------------

  void _cekPerubahan() {
    final bool kotor = _kontrolNama.text.trim().isNotEmpty ||
        _kontrolHp.text.trim().isNotEmpty ||
        _kontrolAlamat.text.trim().isNotEmpty;
    if (kotor != _adaPerubahan) {
      setState(() => _adaPerubahan = kotor);
    }
  }

  /// Saat pengguna mulai mengetik ulang, error server dihapus agar tidak
  /// menempel pada isian yang sudah diperbaiki.
  void _saatBerubah(String _) {
    final SupplierViewModel vm = context.read<SupplierViewModel>();
    if (vm.adaError) {
      vm.bersihkanError();
    }
  }

  // ---------------------------------------------------------------------------
  // VALIDASI (sisi klien)
  // ---------------------------------------------------------------------------

  String? _cekNama(String? nilai) {
    final String teks = (nilai ?? '').trim();
    if (teks.isEmpty) {
      return 'Nama supplier wajib diisi.';
    }
    if (teks.length < 3) {
      return 'Nama supplier minimal 3 karakter.';
    }
    if (teks.length > _maksNama) {
      return 'Nama supplier maksimal $_maksNama karakter.';
    }
    return null;
  }

  String? _cekHp(String? nilai) {
    final String teks = (nilai ?? '').trim();
    if (teks.isEmpty) {
      return null; // opsional
    }
    final int jumlahAngka = teks.replaceAll(RegExp(r'[^0-9]'), '').length;
    if (jumlahAngka < 8) {
      return 'No. HP terlalu pendek (minimal 8 angka).';
    }
    if (teks.length > _maksHp) {
      return 'No. HP maksimal $_maksHp karakter.';
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _simpan() async {
    final SupplierViewModel vm = context.read<SupplierViewModel>();
    if (vm.sedangMenyimpan) {
      return;
    }

    FocusScope.of(context).unfocus();

    if (!(_kunciForm.currentState?.validate() ?? false)) {
      Notifier.peringatan(context, 'Periksa kembali isian yang ditandai merah.');
      return;
    }

    final String hp = _kontrolHp.text.trim();
    final String alamat = _kontrolAlamat.text.trim();

    final bool berhasil = await vm.simpan({
      'nama_supplier': _kontrolNama.text.trim(),
      'no_hp': hp.isEmpty ? null : hp,
      'alamat': alamat.isEmpty ? null : alamat,
    });
    if (!mounted) {
      return;
    }

    if (berhasil) {
      final String nama = _kontrolNama.text.trim();
      setState(() => _adaPerubahan = false); // izinkan keluar tanpa konfirmasi
      Notifier.sukses(context, 'Supplier "$nama" berhasil ditambahkan.');
      context.go(AppRoutes.adminSupplier);
      return;
    }

    // Gagal validasi server (422): pesan tampil di bawah masing-masing field.
    if (vm.error?.validasiGagal ?? false) {
      Notifier.peringatan(context, 'Periksa kembali isian yang ditandai merah.');
      return;
    }

    // Gagal lainnya (jaringan, 403, 5xx, dll).
    Notifier.gagal(context, vm.pesanError ?? 'Supplier gagal disimpan. Silakan coba lagi.');
    vm.bersihkanError();
  }

  /// Kembali ke daftar. Bila ada isian belum tersimpan, minta konfirmasi dulu.
  Future<void> _kembali() async {
    if (_adaPerubahan) {
      final bool yakin = await Notifier.konfirmasi(
        context,
        judul: 'Buang perubahan?',
        pesan: 'Data yang sudah Anda isi belum disimpan dan akan hilang.',
        teksYa: 'Buang',
        teksTidak: 'Lanjut Mengisi',
        warnaYa: AppColors.danger,
      );
      if (!yakin || !mounted) {
        return;
      }
    }
    context.go(AppRoutes.adminSupplier);
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final SupplierViewModel vm = context.watch<SupplierViewModel>();
    final bool menyimpan = vm.sedangMenyimpan;

    // Tombol kembali sistem (Android) juga memicu konfirmasi bila ada isian.
    return PopScope(
      canPop: !_adaPerubahan,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _kembali();
        }
      },
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(onKembali: menyimpan ? null : _kembali),
              const SizedBox(height: AppSpacing.s6),
              _KartuForm(
                kunciForm: _kunciForm,
                vm: vm,
                kontrolNama: _kontrolNama,
                kontrolHp: _kontrolHp,
                kontrolAlamat: _kontrolAlamat,
                fokusNama: _fokusNama,
                fokusHp: _fokusHp,
                fokusAlamat: _fokusAlamat,
                maksNama: _maksNama,
                maksHp: _maksHp,
                cekNama: _cekNama,
                cekHp: _cekHp,
                saatBerubah: _saatBerubah,
                onBatal: _kembali,
                onSimpan: _simpan,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// 1. HEADER
// =============================================================================

class _Header extends StatelessWidget {
  /// null = tombol kembali dinonaktifkan (saat sedang menyimpan).
  final VoidCallback? onKembali;
  const _Header({required this.onKembali});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton.outlined(
          tooltip: 'Kembali ke daftar supplier',
          icon: const Icon(Icons.arrow_back),
          onPressed: onKembali,
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        ),
        const SizedBox(width: AppSpacing.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text('Tambah Supplier', style: tema.textTheme.headlineMedium),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Isi data pemasok obat baru. Supplier ini nantinya dapat dipilih saat mencatat pembelian obat.',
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
// 2. KARTU FORM (full width)
// =============================================================================

class _KartuForm extends StatelessWidget {
  final GlobalKey<FormState> kunciForm;
  final SupplierViewModel vm;
  final TextEditingController kontrolNama;
  final TextEditingController kontrolHp;
  final TextEditingController kontrolAlamat;
  final FocusNode fokusNama;
  final FocusNode fokusHp;
  final FocusNode fokusAlamat;
  final int maksNama;
  final int maksHp;
  final FormFieldValidator<String> cekNama;
  final FormFieldValidator<String> cekHp;
  final ValueChanged<String> saatBerubah;
  final VoidCallback onBatal;
  final VoidCallback onSimpan;

  const _KartuForm({
    required this.kunciForm,
    required this.vm,
    required this.kontrolNama,
    required this.kontrolHp,
    required this.kontrolAlamat,
    required this.fokusNama,
    required this.fokusHp,
    required this.fokusAlamat,
    required this.maksNama,
    required this.maksHp,
    required this.cekNama,
    required this.cekHp,
    required this.saatBerubah,
    required this.onBatal,
    required this.onSimpan,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool menyimpan = vm.sedangMenyimpan;
    final bool lebar = !context.isMobile; // >= md -> grid 2 kolom

    final Widget fieldNama = _Isian(
      label: 'Nama Supplier',
      wajib: true,
      child: TextFormField(
        controller: kontrolNama,
        focusNode: fokusNama,
        enabled: !menyimpan,
        maxLength: maksNama,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.next,
        keyboardType: TextInputType.name,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        validator: cekNama,
        onChanged: saatBerubah,
        onFieldSubmitted: (_) => fokusHp.requestFocus(),
        decoration: InputDecoration(
          hintText: 'Contoh: PT Kimia Farma Apotek',
          prefixIcon: const Icon(Icons.local_shipping_outlined),
          errorText: vm.kesalahanUntuk('nama_supplier'),
        ),
      ),
    );

    final Widget fieldHp = _Isian(
      label: 'No. HP',
      keterangan: 'Opsional',
      child: TextFormField(
        controller: kontrolHp,
        focusNode: fokusHp,
        enabled: !menyimpan,
        maxLength: maksHp,
        textInputAction: TextInputAction.next,
        keyboardType: TextInputType.phone,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        validator: cekHp,
        onChanged: saatBerubah,
        onFieldSubmitted: (_) => fokusAlamat.requestFocus(),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9+\-\s]')),
        ],
        decoration: InputDecoration(
          hintText: 'Contoh: 081234567890',
          prefixIcon: const Icon(Icons.phone_outlined),
          errorText: vm.kesalahanUntuk('no_hp'),
        ),
      ),
    );

    final Widget fieldAlamat = _Isian(
      label: 'Alamat',
      keterangan: 'Opsional',
      child: TextFormField(
        controller: kontrolAlamat,
        focusNode: fokusAlamat,
        enabled: !menyimpan,
        minLines: 3,
        maxLines: 5,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.newline,
        keyboardType: TextInputType.multiline,
        onChanged: saatBerubah,
        decoration: InputDecoration(
          hintText: 'Jalan, nomor, kelurahan, kota...',
          prefixIcon: const Padding(
            padding: EdgeInsets.only(bottom: 56),
            child: Icon(Icons.location_on_outlined),
          ),
          errorText: vm.kesalahanUntuk('alamat'),
        ),
      ),
    );

    // Susunan field: 2 kolom (nama | no. HP) di layar lebar, 1 kolom di mobile.
    final List<Widget> isiForm = [];
    if (lebar) {
      isiForm.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 3, child: fieldNama),
            const SizedBox(width: AppSpacing.s4),
            Expanded(flex: 2, child: fieldHp),
          ],
        ),
      );
    } else {
      isiForm.add(fieldNama);
      isiForm.add(const SizedBox(height: AppSpacing.s4));
      isiForm.add(fieldHp);
    }
    isiForm.add(const SizedBox(height: AppSpacing.s4));
    isiForm.add(fieldAlamat);

    // Tombol: rata kanan di layar lebar; bertumpuk & selebar layar di mobile.
    final Widget tombolBatal = OutlinedButton(
      onPressed: menyimpan ? null : onBatal,
      child: const Text('Batal'),
    );
    final Widget tombolSimpan = FilledButton.icon(
      onPressed: menyimpan ? null : onSimpan,
      icon: menyimpan
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.save_outlined),
      label: Text(menyimpan ? 'Menyimpan...' : 'Simpan Supplier'),
    );

    final Widget barisTombol = lebar
        ? Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              tombolBatal,
              const SizedBox(width: AppSpacing.s3),
              tombolSimpan,
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              tombolSimpan,
              const SizedBox(height: AppSpacing.s2),
              tombolBatal,
            ],
          );

    return Card(
      child: Form(
        key: kunciForm,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Garis kemajuan tipis saat menyimpan.
            SizedBox(
              height: 3,
              child: menyimpan ? const LinearProgressIndicator() : null,
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.s6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.badge_outlined,
                        size: 20,
                        color: tema.colorScheme.primary,
                      ),
                      const SizedBox(width: AppSpacing.s2),
                      Expanded(
                        child: Text(
                          'Informasi Supplier',
                          style: tema.textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s1),
                  Text.rich(
                    TextSpan(
                      style: tema.textTheme.bodySmall,
                      children: const [
                        TextSpan(
                          text: '*',
                          style: TextStyle(
                            color: AppColors.danger,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        TextSpan(text: ' wajib diisi'),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s5),
                  ...isiForm,
                ],
              ),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.s4),
              child: barisTombol,
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// 3. PEMBUNGKUS SATU FIELD (label selalu terlihat di atas input)
// =============================================================================

class _Isian extends StatelessWidget {
  final String label;
  final bool wajib;
  final String? keterangan; // contoh: "Opsional"
  final Widget child;

  const _Isian({
    required this.label,
    required this.child,
    this.wajib = false,
    this.keterangan,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label, style: tema.textTheme.labelLarge),
            if (wajib)
              const Text(
                ' *',
                style: TextStyle(
                  color: AppColors.danger,
                  fontWeight: FontWeight.w700,
                ),
              ),
            if (keterangan != null) ...[
              const SizedBox(width: AppSpacing.s2),
              Text('($keterangan)', style: tema.textTheme.bodySmall),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.s2),
        child,
      ],
    );
  }
}