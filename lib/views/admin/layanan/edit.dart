import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/layanan_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/layanan_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// KONTRAK DENGAN VIEW MODEL & MODEL
// =============================================================================
// Halaman ini mengharapkan:
//
//   LayananModel      : int id, String namaLayanan, double tarif, bool aktif
//
//   LayananViewModel  : extends BaseViewModel
//     LayananModel? detail                              // hasil muatDetail
//     Future<void> muatDetail(int id)                   // dibungkus jalankan()
//     Future<bool> perbarui(int id, Map<String, dynamic> data) // dibungkus kirim()
//
// Data yang dikirim (sesuai kolom tabel `layanan`):
//   { 'nama_layanan': String, 'tarif': int, 'aktif': bool }
//
// Error validasi server (422) dibaca lewat vm.kesalahanUntuk('nama_layanan')
// dan vm.kesalahanUntuk('tarif'). Error 404 -> vm.error.tidakDitemukan.
// Bila nama anggota berbeda, ubah di "PEMETAAN DATA" dan di _simpan().
// =============================================================================

const int _maksNama = 150; // varchar(150)
const int _maksDigitTarif = 10; // decimal(12,2) -> maks 10 digit bulat

// =============================================================================
// PEMETAAN DATA
// =============================================================================

String _namaDari(LayananModel l) => l.namaLayanan;
int _tarifDari(LayananModel l) => l.tarif.toDouble().round();
bool _aktifDari(LayananModel l) => l.aktif;

// =============================================================================
// FUNGSI BANTU
// =============================================================================

/// 1500000 -> "1.500.000"
String _ribuan(String digit) {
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

/// Formatter tarif: otomatis memberi titik ribuan saat mengetik.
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

    digit = digit.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    if (digit.length > _maksDigitTarif) {
      return lama;
    }

    final String teks = _ribuan(digit);
    return TextEditingValue(
      text: teks,
      selection: TextSelection.collapsed(offset: teks.length),
    );
  }
}

// =============================================================================
// HALAMAN
// =============================================================================

/// Halaman ubah layanan (Admin). [id] berasal dari path /admin/layanan/:id/edit.
class AdminLayananEdit extends StatelessWidget {
  final String id;

  const AdminLayananEdit({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    final int? idAngka = int.tryParse(id);

    return ChangeNotifierProvider<LayananViewModel>(
      create: (_) {
        final vm = LayananViewModel();
        if (idAngka != null) {
          vm.muatDetail(idAngka);
        }
        return vm;
      },
      child: _FormUbah(idAngka: idAngka),
    );
  }
}

class _FormUbah extends StatefulWidget {
  final int? idAngka; // null bila id di URL bukan angka

  const _FormUbah({required this.idAngka});

  @override
  State<_FormUbah> createState() => _FormUbahState();
}

class _FormUbahState extends State<_FormUbah> {
  final GlobalKey<FormState> _kunciForm = GlobalKey<FormState>();
  final TextEditingController _nama = TextEditingController();
  final TextEditingController _tarif = TextEditingController();
  final FocusNode _fokusNama = FocusNode();
  final FocusNode _fokusTarif = FocusNode();

  bool _aktif = true;

  // Nilai awal dari server -> pembanding untuk mendeteksi perubahan.
  bool _terisi = false;
  String _awalNama = '';
  String _awalTarif = '';
  bool _awalAktif = true;

  @override
  void initState() {
    super.initState();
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

  // ---------------------------------------------------------------------------
  // PERUBAHAN
  // ---------------------------------------------------------------------------

  bool get _namaBerubah => _nama.text.trim() != _awalNama;
  bool get _tarifBerubah => _tarif.text != _awalTarif;
  bool get _aktifBerubah => _aktif != _awalAktif;

  bool get _adaPerubahan =>
      _terisi && (_namaBerubah || _tarifBerubah || _aktifBerubah);

  /// Mengisi form SEKALI saat data dari server pertama kali tiba.
  void _isiDariServer(LayananModel l) {
    _awalNama = _namaDari(l);
    _awalTarif = _ribuan('${_tarifDari(l)}');
    _awalAktif = _aktifDari(l);

    _nama.text = _awalNama;
    _tarif.text = _awalTarif;
    _aktif = _awalAktif;
    _terisi = true;
    setState(() {});
  }

  // ---------------------------------------------------------------------------
  // VALIDASI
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

  int _tarifAngka() => int.tryParse(_tarif.text.replaceAll('.', '')) ?? 0;

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  void _kembaliKeDaftar() => context.go(AppRoutes.adminLayanan);

  Future<void> _batal() async {
    if (!_adaPerubahan) {
      _kembaliKeDaftar();
      return;
    }

    final bool buang = await Notifier.konfirmasi(
      context,
      judul: 'Buang perubahan?',
      pesan: 'Perubahan yang Anda buat belum disimpan dan akan hilang.',
      teksYa: 'Buang',
      teksTidak: 'Lanjut Mengubah',
      warnaYa: AppColors.danger,
    );

    if (buang && mounted) {
      _kembaliKeDaftar();
    }
  }

  Future<void> _simpan() async {
    final vm = context.read<LayananViewModel>();
    final int? id = widget.idAngka;
    if (vm.sedangMenyimpan || id == null || !_adaPerubahan) {
      return;
    }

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

    final String nama = _nama.text.trim();
    final bool berhasil = await vm.perbarui(id, {
      'nama_layanan': nama,
      'tarif': _tarifAngka(),
      'aktif': _aktif,
    });
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Perubahan "$nama" berhasil disimpan.');
      _kembaliKeDaftar();
      return;
    }

    if (vm.error?.validasiGagal == true) {
      Notifier.peringatan(context, 'Periksa kembali isian yang ditandai merah.');
      if (vm.kesalahanUntuk('nama_layanan') != null) {
        _fokusNama.requestFocus();
      } else if (vm.kesalahanUntuk('tarif') != null) {
        _fokusTarif.requestFocus();
      }
    } else if (vm.error?.tidakDitemukan == true) {
      Notifier.gagal(
        context,
        'Layanan ini sudah tidak ada. Mungkin dihapus oleh pengguna lain.',
      );
      vm.bersihkanError();
      _kembaliKeDaftar();
    } else {
      Notifier.gagal(
        context,
        vm.error?.pesanLengkap ?? vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
      );
      vm.bersihkanError();
    }
  }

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

    // Isi form sekali setelah data tiba (ditunda sampai frame selesai
    // supaya tidak memanggil setState saat build).
    if (!_terisi && vm.detail != null) {
      final LayananModel data = vm.detail!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_terisi) {
          _isiDariServer(data);
        }
      });
    }

    // ---- Keadaan sebelum form siap
    if (!_terisi) {
      return _KeadaanAwal(
        vm: vm,
        idValid: widget.idAngka != null,
        onKembali: _kembaliKeDaftar,
        onCobaLagi: () {
          final int? id = widget.idAngka;
          if (id != null) {
            vm.muatDetail(id);
          }
        },
      );
    }

    // ---- Form siap
    final tema = Theme.of(context);
    final bool menyimpan = vm.sedangMenyimpan;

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
              _Kepala(
                namaAwal: _awalNama,
                onKembali: menyimpan ? null : _batal,
              ),
              const SizedBox(height: AppSpacing.s6),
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

                      // Penjelasan akibat mengubah tarif (muncul hanya saat tarif diubah).
                      if (_tarifBerubah) ...[
                        const SizedBox(height: AppSpacing.s4),
                        const _CatatanTarif(),
                      ],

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
                        adaPerubahan: _adaPerubahan,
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
// KEADAAN SEBELUM FORM SIAP (memuat / tidak ditemukan / gagal)
// =============================================================================

class _KeadaanAwal extends StatelessWidget {
  final LayananViewModel vm;
  final bool idValid;
  final VoidCallback onKembali;
  final VoidCallback onCobaLagi;

  const _KeadaanAwal({
    required this.vm,
    required this.idValid,
    required this.onKembali,
    required this.onCobaLagi,
  });

  @override
  Widget build(BuildContext context) {
    // Alamat tidak valid atau server menjawab 404.
    if (!idValid || vm.error?.tidakDitemukan == true) {
      return _PesanTengah(
        ikon: Icons.search_off,
        judul: 'Layanan tidak ditemukan',
        pesan: 'Data ini mungkin sudah dihapus atau alamatnya salah.',
        teksTombol: 'Kembali ke Daftar',
        ikonTombol: Icons.arrow_back,
        onTombol: onKembali,
      );
    }

    // Gagal memuat (jaringan / server).
    if (vm.adaError && !vm.sedangMemuat) {
      return _PesanTengah(
        ikon: vm.error?.masalahJaringan == true
            ? Icons.wifi_off_outlined
            : Icons.error_outline,
        judul: 'Data layanan belum bisa dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        teksTombol: 'Coba Lagi',
        ikonTombol: Icons.refresh,
        onTombol: onCobaLagi,
      );
    }

    // Sedang memuat -> kerangka berbentuk form.
    return const _KerangkaForm();
  }
}

class _PesanTengah extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String teksTombol;
  final IconData ikonTombol;
  final VoidCallback onTombol;

  const _PesanTengah({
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

    return SingleChildScrollView(
      child: AppContainer(
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s6,
            vertical: AppSpacing.s12,
          ),
          decoration: BoxDecoration(
            color: tema.colorScheme.surface,
            borderRadius: AppRadius.xlAll,
            border: Border.all(color: tema.colorScheme.outlineVariant),
          ),
          child: Column(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: tema.colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(ikon, size: 30, color: tema.colorScheme.primary),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(judul, style: tema.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.s1),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Text(
                  pesan,
                  textAlign: TextAlign.center,
                  style: tema.textTheme.bodyMedium
                      ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                ),
              ),
              const SizedBox(height: AppSpacing.s6),
              FilledButton.icon(
                onPressed: onTombol,
                icon: Icon(ikonTombol),
                label: Text(teksTombol),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kerangka (skeleton) yang meniru bentuk form agar tampilan tidak "loncat".
class _KerangkaForm extends StatefulWidget {
  const _KerangkaForm();

  @override
  State<_KerangkaForm> createState() => _KerangkaFormState();
}

class _KerangkaFormState extends State<_KerangkaForm>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _anim.stop();
    } else if (!_anim.isAnimating) {
      _anim.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Widget _batang(Color warna, {double? lebar, required double tinggi}) {
    return Container(
      width: lebar,
      height: tinggi,
      decoration: BoxDecoration(color: warna, borderRadius: AppRadius.lgAll),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final Color warna = tema.colorScheme.surfaceContainerHighest;

    return Semantics(
      label: 'Memuat data layanan',
      liveRegion: true,
      child: ExcludeSemantics(
        child: SingleChildScrollView(
          child: AppContainer(
            child: FadeTransition(
              opacity: Tween<double>(begin: 0.45, end: 1).animate(_anim),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _batang(warna, lebar: 140, tinggi: 20),
                  const SizedBox(height: AppSpacing.s4),
                  _batang(warna, lebar: 220, tinggi: 28),
                  const SizedBox(height: AppSpacing.s6),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.s6),
                    decoration: BoxDecoration(
                      color: tema.colorScheme.surface,
                      borderRadius: AppRadius.xlAll,
                      border:
                          Border.all(color: tema.colorScheme.outlineVariant),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(flex: 3, child: _batang(warna, tinggi: 52)),
                            const SizedBox(width: AppSpacing.s6),
                            Expanded(flex: 2, child: _batang(warna, tinggi: 52)),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.s6),
                        _batang(warna, tinggi: 64),
                        const SizedBox(height: AppSpacing.s6),
                        Align(
                          alignment: Alignment.centerRight,
                          child: _batang(warna, lebar: 200, tinggi: 44),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// KEPALA HALAMAN
// =============================================================================

class _Kepala extends StatelessWidget {
  final String namaAwal;
  final VoidCallback? onKembali;

  const _Kepala({required this.namaAwal, required this.onKembali});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextButton.icon(
          onPressed: onKembali,
          icon: const Icon(Icons.arrow_back),
          label: const Text('Kembali ke Daftar'),
        ),
        const SizedBox(height: AppSpacing.s2),
        Semantics(
          header: true,
          child: Text('Ubah Layanan', style: tema.textTheme.headlineMedium),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Memperbarui "$namaAwal". Perubahan berlaku setelah disimpan.',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

// =============================================================================
// GRID FORM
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
// CATATAN TARIF (info, ikon + teks)
// =============================================================================

class _CatatanTarif extends StatelessWidget {
  const _CatatanTarif();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.s3),
        decoration: BoxDecoration(
          color: const Color(0xFFE0F2FE),
          borderRadius: AppRadius.lgAll,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.info_outline, size: 20, color: Color(0xFF0369A1)),
            const SizedBox(width: AppSpacing.s2),
            Expanded(
              child: Text(
                'Tarif baru hanya berlaku untuk kunjungan berikutnya. '
                'Kunjungan yang sudah tercatat tetap memakai tarif lamanya.',
                style: tema.textTheme.bodySmall
                    ?.copyWith(color: const Color(0xFF0C4A6E)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// KOLOM STATUS
// =============================================================================

class _KolomStatus extends StatelessWidget {
  final bool aktif;
  final bool aktifkan;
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
  final bool adaPerubahan;
  final VoidCallback onBatal;
  final VoidCallback onSimpan;

  const _BarisTombol({
    required this.menyimpan,
    required this.adaPerubahan,
    required this.onBatal,
    required this.onSimpan,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget batal = OutlinedButton(
      onPressed: menyimpan ? null : onBatal,
      child: Text(adaPerubahan ? 'Batal' : 'Kembali'),
    );

    // Simpan aktif hanya bila ada perubahan; alasannya dijelaskan di teks bantuan.
    final Widget simpan = FilledButton.icon(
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

    final Widget petunjuk = Text(
      adaPerubahan
          ? 'Ada perubahan yang belum disimpan.'
          : 'Belum ada perubahan.',
      style: tema.textTheme.bodySmall,
    );

    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          petunjuk,
          const SizedBox(height: AppSpacing.s3),
          simpan,
          const SizedBox(height: AppSpacing.s2),
          batal,
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: petunjuk),
        batal,
        const SizedBox(width: AppSpacing.s3),
        simpan,
      ],
    );
  }
}