import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/supplier_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/supplier_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman ubah supplier (Admin).
///
/// Mengikuti CRUD_DESIGN.md bagian 4A (Halaman Form Input), sama polanya
/// dengan create.dart, ditambah penanganan khusus untuk mode ubah:
///  - data lama dimuat dari server lalu mengisi form (skeleton selama memuat),
///  - state error / data tidak ditemukan dengan tombol "Coba Lagi" / "Kembali",
///  - "ada perubahan" dihitung terhadap data awal (bukan sekadar tidak kosong),
///  - menekan Simpan tanpa perubahan memberi info, bukan memanggil server.
///
/// Prinsip UI/UX: label selalu terlihat, penanda wajib "*", validasi saat
/// pengguna berinteraksi, error server (422) tampil di bawah field,
/// form terkunci + spinner saat menyimpan, konfirmasi sebelum membuang
/// perubahan, target sentuh >= 44 dp, tooltip & Semantics.
///
/// Kontrak yang dibutuhkan dari [SupplierViewModel] (turunan BaseViewModel):
///   SupplierModel? detail                                  // hasil muatDetail
///   Future<bool> muatDetail(int id)                        // GET /admin/supplier/{id}
///   Future<bool> ubah(int id, Map<String, dynamic> data)   // PUT /admin/supplier/{id}
///   kesalahanUntuk('nama_supplier' | 'no_hp' | 'alamat'), sedangMemuat,
///   sedangMenyimpan, adaError, error, pesanError, bersihkanError()  (BaseViewModel)
/// dan dari [SupplierModel]: id, namaSupplier, noHp (String?), alamat (String?).
class AdminSupplierEdit extends StatelessWidget {
  /// ID dari path (/admin/supplier/:id/edit).
  final String id;

  const AdminSupplierEdit({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    // View model dibuat di sini agar halaman berdiri sendiri; app_router.dart
    // cukup memanggil `AdminSupplierEdit(id: ...)`.
    return ChangeNotifierProvider<SupplierViewModel>(
      create: (_) => SupplierViewModel(),
      child: _SupplierEditIsi(idTeks: id),
    );
  }
}

// =============================================================================
// ISI HALAMAN
// =============================================================================

class _SupplierEditIsi extends StatefulWidget {
  final String idTeks;
  const _SupplierEditIsi({required this.idTeks});

  @override
  State<_SupplierEditIsi> createState() => _SupplierEditIsiState();
}

class _SupplierEditIsiState extends State<_SupplierEditIsi> {
  static const int _maksNama = 150;
  static const int _maksHp = 20;

  final GlobalKey<FormState> _kunciForm = GlobalKey<FormState>();
  final TextEditingController _kontrolNama = TextEditingController();
  final TextEditingController _kontrolHp = TextEditingController();
  final TextEditingController _kontrolAlamat = TextEditingController();
  final FocusNode _fokusNama = FocusNode();
  final FocusNode _fokusHp = FocusNode();
  final FocusNode _fokusAlamat = FocusNode();

  late final int? _id = int.tryParse(widget.idTeks);

  /// true setelah data lama berhasil mengisi form (hanya sekali).
  bool _sudahIsi = false;

  /// Nilai awal, pembanding untuk mendeteksi perubahan.
  String _awalNama = '';
  String _awalHp = '';
  String _awalAlamat = '';

  bool _adaPerubahan = false;

  @override
  void initState() {
    super.initState();
    _kontrolNama.addListener(_cekPerubahan);
    _kontrolHp.addListener(_cekPerubahan);
    _kontrolAlamat.addListener(_cekPerubahan);

    // Dimuat setelah frame pertama agar notifyListeners tidak terpanggil
    // di tengah proses build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _muat();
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
  // MEMUAT DATA LAMA
  // ---------------------------------------------------------------------------

  Future<void> _muat() async {
    final int? id = _id;
    if (id == null) {
      return; // ID tidak valid -> tampilan "tidak ditemukan"
    }

    final SupplierViewModel vm = context.read<SupplierViewModel>();
    final bool berhasil = await vm.muatDetail(id);
    if (!mounted || !berhasil) {
      return;
    }

    final SupplierModel? data = vm.detail;
    if (data == null) {
      return;
    }

    // Isi form. Listener dimatikan sementara agar tidak dihitung sebagai perubahan.
    _awalNama = data.namaSupplier.trim();
    _awalHp = (data.noHp ?? '').trim();
    _awalAlamat = (data.alamat ?? '').trim();

    _kontrolNama.removeListener(_cekPerubahan);
    _kontrolHp.removeListener(_cekPerubahan);
    _kontrolAlamat.removeListener(_cekPerubahan);
    _kontrolNama.text = _awalNama;
    _kontrolHp.text = _awalHp;
    _kontrolAlamat.text = _awalAlamat;
    _kontrolNama.addListener(_cekPerubahan);
    _kontrolHp.addListener(_cekPerubahan);
    _kontrolAlamat.addListener(_cekPerubahan);

    setState(() {
      _sudahIsi = true;
      _adaPerubahan = false;
    });
  }

  // ---------------------------------------------------------------------------
  // STATE LOKAL
  // ---------------------------------------------------------------------------

  void _cekPerubahan() {
    final bool beda = _kontrolNama.text.trim() != _awalNama ||
        _kontrolHp.text.trim() != _awalHp ||
        _kontrolAlamat.text.trim() != _awalAlamat;
    if (beda != _adaPerubahan) {
      setState(() => _adaPerubahan = beda);
    }
  }

  /// Saat pengguna mulai mengetik ulang, error server dihapus.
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
    final int? id = _id;
    final SupplierViewModel vm = context.read<SupplierViewModel>();
    if (id == null || vm.sedangMenyimpan) {
      return;
    }

    FocusScope.of(context).unfocus();

    if (!(_kunciForm.currentState?.validate() ?? false)) {
      Notifier.peringatan(context, 'Periksa kembali isian yang ditandai merah.');
      return;
    }

    if (!_adaPerubahan) {
      Notifier.info(context, 'Belum ada perubahan yang perlu disimpan.');
      return;
    }

    final String hp = _kontrolHp.text.trim();
    final String alamat = _kontrolAlamat.text.trim();

    final bool berhasil = await vm.ubah(id, {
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
      Notifier.sukses(context, 'Supplier "$nama" berhasil diperbarui.');
      context.go(AppRoutes.adminSupplier);
      return;
    }

    // Gagal validasi server (422): pesan tampil di bawah masing-masing field.
    if (vm.error?.validasiGagal ?? false) {
      Notifier.peringatan(context, 'Periksa kembali isian yang ditandai merah.');
      return;
    }

    // Data sudah dihapus pihak lain saat sedang diubah.
    if (vm.error?.tidakDitemukan ?? false) {
      final String pesan = vm.pesanError ?? 'Data supplier tidak ditemukan.';
      setState(() => _adaPerubahan = false);
      Notifier.gagal(context, pesan);
      context.go(AppRoutes.adminSupplier);
      return;
    }

    Notifier.gagal(context, vm.pesanError ?? 'Supplier gagal diperbarui. Silakan coba lagi.');
    vm.bersihkanError();
  }

  /// Kembali ke daftar. Bila ada perubahan belum tersimpan, minta konfirmasi.
  Future<void> _kembali() async {
    if (_adaPerubahan) {
      final bool yakin = await Notifier.konfirmasi(
        context,
        judul: 'Buang perubahan?',
        pesan: 'Perubahan yang Anda buat belum disimpan dan akan hilang.',
        teksYa: 'Buang',
        teksTidak: 'Lanjut Mengubah',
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

    Widget isi;
    if (_sudahIsi) {
      isi = _KartuForm(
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
        adaPerubahan: _adaPerubahan,
        onBatal: _kembali,
        onSimpan: _simpan,
      );
    } else if (_id == null || (vm.error?.tidakDitemukan ?? false)) {
      isi = _StateGagal(
        ikon: Icons.search_off_outlined,
        judul: 'Supplier tidak ditemukan',
        pesan: 'Data supplier ini tidak ada atau sudah dihapus.',
        teksTombol: 'Kembali ke Daftar',
        ikonTombol: Icons.arrow_back,
        onTombol: () => context.go(AppRoutes.adminSupplier),
      );
    } else if (vm.adaError && !vm.sedangMemuat) {
      isi = _StateGagal(
        ikon: Icons.cloud_off_outlined,
        judul: 'Data gagal dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        teksTombol: 'Coba Lagi',
        ikonTombol: Icons.refresh,
        onTombol: _muat,
      );
    } else {
      isi = const _SkeletonForm();
    }

    // Tombol kembali sistem (Android) juga memicu konfirmasi bila ada perubahan.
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
              _Header(
                onKembali: menyimpan ? null : _kembali,
                nama: _sudahIsi ? _awalNama : null,
              ),
              const SizedBox(height: AppSpacing.s6),
              isi,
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

  /// Nama supplier yang sedang diubah (null selama data belum dimuat).
  final String? nama;

  const _Header({required this.onKembali, required this.nama});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final String deskripsi = (nama == null || nama!.isEmpty)
        ? 'Perbarui data pemasok obat.'
        : 'Perbarui data pemasok "$nama".';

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
                child: Text('Ubah Supplier', style: tema.textTheme.headlineMedium),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                deskripsi,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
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
  final bool adaPerubahan;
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
    required this.adaPerubahan,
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
      label: Text(menyimpan ? 'Menyimpan...' : 'Simpan Perubahan'),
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
                      // Penanda perubahan: ikon + teks (tidak hanya warna).
                      if (adaPerubahan) const _LencanaBelumDisimpan(),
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

/// Lencana kecil "Belum disimpan" saat ada perubahan.
class _LencanaBelumDisimpan extends StatelessWidget {
  const _LencanaBelumDisimpan();

  @override
  Widget build(BuildContext context) {
    const Color latar = Color(0xFFFEF3C7);
    const Color teks = Color(0xFF92400E);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s2,
        vertical: AppSpacing.s1,
      ),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(999),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.edit_note, size: 14, color: teks),
          SizedBox(width: AppSpacing.s1),
          Text(
            'Belum disimpan',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: teks,
            ),
          ),
        ],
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

// =============================================================================
// 4. STATE: MEMUAT (skeleton) & GAGAL / TIDAK DITEMUKAN
// =============================================================================

/// Kerangka form selama data lama dimuat (lebar 100%, mengikuti bentuk form).
class _SkeletonForm extends StatelessWidget {
  const _SkeletonForm();

  @override
  Widget build(BuildContext context) {
    final Color warna = Theme.of(context).colorScheme.surfaceContainerHighest;
    final bool lebar = !context.isMobile;

    Widget batang({double? lebarBatang, double tinggi = 12}) {
      return Container(
        width: lebarBatang,
        height: tinggi,
        decoration: BoxDecoration(color: warna, borderRadius: AppRadius.smAll),
      );
    }

    Widget kolom({double tinggiInput = 44}) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          batang(lebarBatang: 110),
          const SizedBox(height: AppSpacing.s2),
          Container(
            height: tinggiInput,
            decoration: BoxDecoration(
              color: warna,
              borderRadius: AppRadius.lgAll,
            ),
          ),
        ],
      );
    }

    return Semantics(
      label: 'Memuat data supplier',
      child: ExcludeSemantics(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                batang(lebarBatang: 160, tinggi: 16),
                const SizedBox(height: AppSpacing.s5),
                if (lebar)
                  Row(
                    children: [
                      Expanded(flex: 3, child: kolom()),
                      const SizedBox(width: AppSpacing.s4),
                      Expanded(flex: 2, child: kolom()),
                    ],
                  )
                else ...[
                  kolom(),
                  const SizedBox(height: AppSpacing.s4),
                  kolom(),
                ],
                const SizedBox(height: AppSpacing.s4),
                kolom(tinggiInput: 96),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tampilan di tengah kartu: error memuat / data tidak ditemukan.
class _StateGagal extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String teksTombol;
  final IconData ikonTombol;
  final VoidCallback onTombol;

  const _StateGagal({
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

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s6,
          vertical: AppSpacing.s12,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: tema.colorScheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(ikon, size: 32, color: tema.colorScheme.primary),
                ),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  judul,
                  style: tema.textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.s1),
                Text(
                  pesan,
                  style: tema.textTheme.bodyMedium?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.s4),
                OutlinedButton.icon(
                  onPressed: onTombol,
                  icon: Icon(ikonTombol, size: 18),
                  label: Text(teksTombol),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}