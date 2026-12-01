import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/jenis_imunisasi_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman Ubah Jenis Imunisasi (Admin).
///
/// Tata letak sama dengan create.dart (kartu form full-width, grid 2 kolom,
/// tombol kanan bawah) ditambah: pemuatan data awal, state "tidak ditemukan",
/// dan tombol Simpan yang aktif hanya bila ada perubahan.
///
/// KONTRAK VIEW MODEL (JenisImunisasiViewModel extends BaseViewModel):
///   JenisImunisasiModel? detail                        // data yang dimuat
///   Future<bool> ambil(int id)                         // pakai jalankan(), isi detail
///   Future<bool> ubah(int id, Map<String, dynamic> data) // pakai kirim()
///     data = {'nama_imunisasi': String, 'harga': int}
/// KONTRAK MODEL: int id, String namaImunisasi, double harga
class AdminJenisImunisasiEdit extends StatelessWidget {
  final String id; // dari path parameter router

  const AdminJenisImunisasiEdit({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    final int? idAngka = int.tryParse(id);

    return ChangeNotifierProvider<JenisImunisasiViewModel>(
      create: (_) {
        final vm = JenisImunisasiViewModel();
        if (idAngka != null) {
          vm.ambil(idAngka);
        }
        return vm;
      },
      child: _IsiForm(id: idAngka),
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
  final int? id; // null = id di URL bukan angka
  const _IsiForm({required this.id});

  @override
  State<_IsiForm> createState() => _IsiFormState();
}

class _IsiFormState extends State<_IsiForm> {
  static const int _maksNama = 100;
  static const int _maksDigitHarga = 10;

  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _nama = TextEditingController();
  final TextEditingController _harga = TextEditingController();
  final FocusNode _fokusHarga = FocusNode();

  // Nilai awal dari server, pembanding untuk mendeteksi perubahan.
  bool _terisi = false;
  String _namaAwal = '';
  int _hargaAwal = 0;
  bool _sudahSimpan = false;

  int get _hargaSekarang => int.tryParse(_harga.text.trim()) ?? 0;
  bool get _kotor =>
      _terisi && (_nama.text.trim() != _namaAwal || _hargaSekarang != _hargaAwal);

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
    return context.read<JenisImunisasiViewModel>().kesalahanUntuk('nama_imunisasi');
  }

  String? _cekHarga(String? nilai) {
    return context.read<JenisImunisasiViewModel>().kesalahanUntuk('harga');
  }

  void _saatBerubah(String _) {
    context.read<JenisImunisasiViewModel>().bersihkanError();
    setState(() {}); // pratinjau harga + status tombol Simpan
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _simpan() async {
    FocusScope.of(context).unfocus();
    final vm = context.read<JenisImunisasiViewModel>();
    final int? id = widget.id;
    if (vm.sedangMenyimpan || id == null) {
      return;
    }

    vm.bersihkanError();
    if (!(_form.currentState?.validate() ?? false)) {
      Notifier.peringatan(context, 'Periksa kembali isian yang ditandai merah.');
      return;
    }

    final String nama = _nama.text.trim();
    final bool berhasil = await vm.ubah(id, {
      'nama_imunisasi': nama,
      'harga': _hargaSekarang,
    });
    if (!mounted) {
      return;
    }

    if (berhasil) {
      _sudahSimpan = true;
      Notifier.sukses(context, '"$nama" berhasil diperbarui.');
      context.go(AppRoutes.adminJenisImunisasi);
      return;
    }

    if (vm.error?.validasiGagal ?? false) {
      _form.currentState?.validate();
      Notifier.peringatan(context, 'Periksa kembali isian yang ditandai merah.');
    } else {
      // Termasuk 404 bila data sudah dihapus pengguna lain.
      Notifier.gagal(context, vm.pesanError ?? 'Perubahan gagal disimpan. Silakan coba lagi.');
    }
  }

  Future<void> _batal() async {
    if (await _bolehKeluar() && mounted) {
      context.go(AppRoutes.adminJenisImunisasi);
    }
  }

  Future<bool> _bolehKeluar() async {
    if (!_kotor || _sudahSimpan) {
      return true;
    }
    return Notifier.konfirmasi(
      context,
      judul: 'Buang perubahan?',
      pesan: 'Perubahan yang belum disimpan akan hilang.',
      teksYa: 'Buang',
      teksTidak: 'Lanjut Mengedit',
      warnaYa: AppColors.danger,
    );
  }

  void _muatUlang() {
    if (widget.id != null) {
      context.read<JenisImunisasiViewModel>().ambil(widget.id!);
    }
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<JenisImunisasiViewModel>();
    final data = vm.detail;

    // Isi form sekali saja, saat data pertama kali tiba (kolom belum tampil).
    if (data != null && !_terisi) {
      _namaAwal = data.namaImunisasi;
      _hargaAwal = data.harga.round();
      _nama.text = _namaAwal;
      _harga.text = '$_hargaAwal';
      _terisi = true;
    }

    final bool menyimpan = vm.sedangMenyimpan;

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
              _Header(
                deskripsi: _terisi
                    ? 'Perbarui data "$_namaAwal".'
                    : 'Perbarui data jenis imunisasi.',
                onKembali: menyimpan ? null : _batal,
              ),
              const SizedBox(height: AppSpacing.s6),
              _bangunIsi(vm, menyimpan),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bangunIsi(JenisImunisasiViewModel vm, bool menyimpan) {
    // Id di URL tidak valid.
    if (widget.id == null) {
      return _KeadaanGagal(
        ikon: Icons.search_off_outlined,
        judul: 'Data tidak ditemukan',
        pesan: 'Alamat halaman tidak valid. Kembali ke daftar dan pilih data lagi.',
        teksTombol: 'Kembali ke Daftar',
        onTombol: () => context.go(AppRoutes.adminJenisImunisasi),
      );
    }

    if (!_terisi) {
      if (vm.adaError && !vm.sedangMemuat) {
        final bool hilang = vm.error?.tidakDitemukan ?? false;
        return _KeadaanGagal(
          ikon: hilang ? Icons.search_off_outlined : Icons.cloud_off_outlined,
          judul: hilang ? 'Data tidak ditemukan' : 'Data gagal dimuat',
          pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
          teksTombol: hilang ? 'Kembali ke Daftar' : 'Coba Lagi',
          onTombol: hilang
              ? () => context.go(AppRoutes.adminJenisImunisasi)
              : _muatUlang,
        );
      }
      return const _SkeletonForm();
    }

    return _KartuForm(
      form: _form,
      menyimpan: menyimpan,
      adaPerubahan: _kotor,
      kolomNama: _bangunNama(menyimpan),
      kolomHarga: _bangunHarga(menyimpan),
      onSimpan: _simpan,
      onBatal: menyimpan ? null : _batal,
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
        helperText: 'Nama vaksin sebagaimana muncul saat pemeriksaan.',
        prefixIcon: Icon(Icons.vaccines_outlined),
      ),
    );
  }

  Widget _bangunHarga(bool menyimpan) {
    final String teks = _harga.text.trim();
    final String pratinjau = teks.isEmpty
        ? 'Kosong dianggap Rp 0 (harga belum ditentukan).'
        : 'Akan tersimpan sebagai ${_rupiah(_hargaSekarang)}';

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
      onFieldSubmitted: (_) {
        if (_kotor) {
          _simpan();
        }
      },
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
  final String deskripsi;
  final VoidCallback? onKembali;
  const _Header({required this.deskripsi, required this.onKembali});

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
                child: Text('Ubah Jenis Imunisasi', style: tema.textTheme.headlineMedium),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                deskripsi,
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
  final bool adaPerubahan;
  final Widget kolomNama;
  final Widget kolomHarga;
  final VoidCallback onSimpan;
  final VoidCallback? onBatal;

  const _KartuForm({
    required this.form,
    required this.menyimpan,
    required this.adaPerubahan,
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
      // Nonaktif bila belum ada perubahan; alasannya ditulis di samping tombol.
      onPressed: (menyimpan || !adaPerubahan) ? null : onSimpan,
      icon: menyimpan
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.save_outlined),
      label: Text(menyimpan ? 'Menyimpan...' : 'Simpan Perubahan'),
    );
    final tombolBatal = OutlinedButton(
      onPressed: onBatal,
      child: const Text('Batal'),
    );
    final catatan = Text(
      adaPerubahan ? 'Ada perubahan yang belum disimpan.' : 'Belum ada perubahan.',
      style: tema.textTheme.bodySmall,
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
            Padding(
              padding: const EdgeInsets.all(AppSpacing.s4),
              child: seluler
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        tombolSimpan,
                        const SizedBox(height: AppSpacing.s2),
                        tombolBatal,
                        const SizedBox(height: AppSpacing.s2),
                        Center(child: catatan),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(child: catatan),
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

// =============================================================================
// STATE: GAGAL / TIDAK DITEMUKAN
// =============================================================================

class _KeadaanGagal extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String teksTombol;
  final VoidCallback onTombol;

  const _KeadaanGagal({
    required this.ikon,
    required this.judul,
    required this.pesan,
    required this.teksTombol,
    required this.onTombol,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s6,
        vertical: AppSpacing.s10,
      ),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 32,
                backgroundColor: tema.colorScheme.primaryContainer,
                foregroundColor: tema.colorScheme.onPrimaryContainer,
                child: Icon(ikon, size: 32),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(judul, style: tema.textTheme.titleMedium, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.s2),
              Text(
                pesan,
                textAlign: TextAlign.center,
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.s5),
              OutlinedButton(onPressed: onTombol, child: Text(teksTombol)),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// LOADING: SKELETON (bentuk sama dengan kartu form)
// =============================================================================

class _SkeletonForm extends StatelessWidget {
  const _SkeletonForm();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      label: 'Memuat data',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.s6),
        decoration: BoxDecoration(
          color: tema.colorScheme.surface,
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: tema.colorScheme.outlineVariant),
        ),
        child: LayoutBuilder(
          builder: (context, c) {
            const kolom = Expanded(child: _Kerangka(tinggi: 48));
            final bool lebar = c.maxWidth >= Breakpoints.md;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _Kerangka(lebar: 160, tinggi: 18),
                const SizedBox(height: AppSpacing.s6),
                if (lebar)
                  const Row(
                    children: [
                      kolom,
                      SizedBox(width: AppSpacing.s6),
                      kolom,
                    ],
                  )
                else
                  const Column(
                    children: [
                      SizedBox(width: double.infinity, child: _Kerangka(tinggi: 48)),
                      SizedBox(height: AppSpacing.s4),
                      SizedBox(width: double.infinity, child: _Kerangka(tinggi: 48)),
                    ],
                  ),
                const SizedBox(height: AppSpacing.s6),
                const Align(
                  alignment: Alignment.centerRight,
                  child: _Kerangka(lebar: 180, tinggi: 44),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Kerangka extends StatefulWidget {
  final double? lebar;
  final double tinggi;
  const _Kerangka({this.lebar, required this.tinggi});

  @override
  State<_Kerangka> createState() => _KerangkaState();
}

class _KerangkaState extends State<_Kerangka>
    with SingleTickerProviderStateMixin {
  late final AnimationController _kontrol = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _kontrol.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final warna = Theme.of(context).colorScheme.surfaceContainerHighest;

    return FadeTransition(
      opacity: Tween<double>(begin: 0.45, end: 1).animate(_kontrol),
      child: Container(
        width: widget.lebar,
        height: widget.tinggi,
        decoration: BoxDecoration(color: warna, borderRadius: AppRadius.smAll),
      ),
    );
  }
}