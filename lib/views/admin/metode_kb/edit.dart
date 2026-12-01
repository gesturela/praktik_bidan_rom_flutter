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
//   MetodeKbModel? detail                                   // data yang sedang diubah
//   Future<bool> muatDetail(String id)                      // pakai jalankan()
//   Future<bool> ubah(String id, Map<String, dynamic> data) // pakai kirim()
//
// MetodeKbModel: int id, String namaMetode, double harga
//
// Kunci data yang dikirim (kolom tabel `metode_kb`):
//   'nama_metode' : String  (wajib, maks 100 karakter, unik)
//   'harga'       : int     (wajib, >= 0)
//
// Dari BaseViewModel dipakai: sedangMemuat, sedangMenyimpan, adaError, error,
// pesanError, kesalahanUntuk(), bersihkanError().
//
// Pola halaman mengikuti CRUD_DESIGN.md bagian 4A (form full-width, grid 2 kolom,
// tombol Simpan/Batal rata kanan), sama seperti create.dart.
// =============================================================================

/// Halaman ubah Metode KB (peran Admin). [id] berasal dari path router.
class AdminMetodeKbEdit extends StatelessWidget {
  final String id;

  const AdminMetodeKbEdit({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<MetodeKbViewModel>(
      create: (_) => MetodeKbViewModel()..muatDetail(id),
      child: _FormUbah(id: id),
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

class _FormUbah extends StatefulWidget {
  final String id;

  const _FormUbah({required this.id});

  @override
  State<_FormUbah> createState() => _FormUbahState();
}

class _FormUbahState extends State<_FormUbah> {
  static const int _maksNama = 100;
  static const int _maksDigitHarga = 10; // kolom decimal(12,2)

  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _nama = TextEditingController();
  final TextEditingController _harga = TextEditingController();

  // Nilai awal dari server, dipakai untuk mendeteksi perubahan.
  String _namaAwal = '';
  String _hargaAwal = '';
  bool _sudahTerisi = false;

  bool get _adaPerubahan =>
      _nama.text.trim() != _namaAwal || _harga.text.trim() != _hargaAwal;

  @override
  void dispose() {
    _nama.dispose();
    _harga.dispose();
    super.dispose();
  }

  /// Mengisi kolom satu kali saat data dari server sudah tiba.
  /// Dipanggil sebelum kolom dibangun (saat itu masih tampil skeleton).
  void _isiDariServer(MetodeKbViewModel vm) {
    final detail = vm.detail;
    if (_sudahTerisi || detail == null) {
      return;
    }
    _namaAwal = detail.namaMetode;
    _hargaAwal = detail.harga.round().toString();
    _nama.text = _namaAwal;
    _harga.text = _hargaAwal;
    _sudahTerisi = true;
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  /// Kembali ke daftar; jika ada perubahan, minta konfirmasi dulu.
  Future<void> _batal() async {
    if (_adaPerubahan) {
      final bool yakin = await Notifier.konfirmasi(
        context,
        judul: 'Buang perubahan?',
        pesan: 'Perubahan yang belum disimpan akan hilang.',
        teksYa: 'Buang',
        teksTidak: 'Lanjut mengubah',
        warnaYa: AppColors.danger,
      );
      if (!yakin || !mounted) {
        return;
      }
    }
    context.go(AppRoutes.adminMetodeKb);
  }

  Future<void> _simpan(MetodeKbViewModel vm) async {
    if (vm.sedangMenyimpan || !_adaPerubahan) {
      return;
    }
    if (!(_form.currentState?.validate() ?? false)) {
      return;
    }

    final bool berhasil = await vm.ubah(widget.id, {
      'nama_metode': _nama.text.trim(),
      'harga': int.parse(_harga.text.trim()),
    });
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Metode KB "${_nama.text.trim()}" diperbarui.');
      // Samakan nilai awal agar PopScope tidak meminta konfirmasi lagi.
      _namaAwal = _nama.text.trim();
      _hargaAwal = _harga.text.trim();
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
        _isiDariServer(vm);

        final bool memuat = !_sudahTerisi && vm.sedangMemuat;
        final bool gagalMuat = !_sudahTerisi && !vm.sedangMemuat;

        Widget isi;
        if (memuat) {
          isi = const _SkeletonForm();
        } else if (gagalMuat) {
          isi = _GagalMuat(
            tidakDitemukan: vm.error?.tidakDitemukan ?? false,
            pesan: vm.pesanError ?? 'Data tidak dapat dimuat.',
            saatCobaLagi: () => vm.muatDetail(widget.id),
            saatKembali: () => context.go(AppRoutes.adminMetodeKb),
          );
        } else {
          isi = _KartuForm(
            vm: vm,
            form: _form,
            nama: _nama,
            harga: _harga,
            maksNama: _maksNama,
            maksDigitHarga: _maksDigitHarga,
            adaPerubahan: _adaPerubahan,
            saatBerubah: () {
              // Menghapus pesan error server begitu pengguna mengetik ulang.
              vm.bersihkanError();
              setState(() {});
            },
            saatSimpan: () => _simpan(vm),
            saatBatal: _batal,
          );
        }

        // Tombol back sistem ikut meminta konfirmasi bila ada perubahan.
        return PopScope(
          canPop: !_adaPerubahan,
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
                  _Header(
                    id: widget.id,
                    namaSaatIni: _namaAwal,
                    saatKembali: _batal,
                  ),
                  const SizedBox(height: AppSpacing.s6),
                  isi,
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
  final String id;
  final String namaSaatIni;
  final VoidCallback saatKembali;

  const _Header({
    required this.id,
    required this.namaSaatIni,
    required this.saatKembali,
  });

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
                  'Ubah Metode KB',
                  style: tema.textTheme.headlineMedium,
                ),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                namaSaatIni.isEmpty
                    ? 'Perbarui data metode kontrasepsi. Kolom bertanda * wajib diisi.'
                    : 'Memperbarui "$namaSaatIni" (ID $id). Kolom bertanda * wajib diisi.',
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
  final bool adaPerubahan;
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
    required this.adaPerubahan,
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

    // ---- Tombol (Simpan baru aktif bila ada perubahan)
    final Widget tombolBatal = OutlinedButton(
      onPressed: menyimpan ? null : saatBatal,
      child: const Text('Batal'),
    );
    final Widget tombolSimpan = FilledButton.icon(
      onPressed: (menyimpan || !adaPerubahan) ? null : saatSimpan,
      icon: menyimpan
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.save_outlined),
      label: Text(menyimpan ? 'Menyimpan...' : 'Simpan Perubahan'),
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
              'Perubahan harga tidak mengubah transaksi yang sudah tercatat.',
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

            // Petunjuk mengapa Simpan nonaktif (agar tidak membingungkan).
            if (!adaPerubahan && !menyimpan) ...[
              Text(
                'Belum ada perubahan untuk disimpan.',
                textAlign: dua ? TextAlign.right : TextAlign.center,
                style: tema.textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.s2),
            ],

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

// =============================================================================
// STATE MEMUAT & GAGAL MEMUAT
// =============================================================================

/// Kerangka form berdenyut pelan selama data diambil dari server.
class _SkeletonForm extends StatefulWidget {
  const _SkeletonForm();

  @override
  State<_SkeletonForm> createState() => _SkeletonFormState();
}

class _SkeletonFormState extends State<_SkeletonForm>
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

  Widget _kotak(Color warna, double tinggi, {double? lebar}) {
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
    final bool dua = !context.isMobile;

    final Widget kolom = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _kotak(warna, 14, lebar: 110),
        const SizedBox(height: AppSpacing.s2),
        _kotak(warna, 44),
      ],
    );

    return Semantics(
      label: 'Memuat data metode KB',
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.45, end: 1).animate(_kontrol),
          child: Container(
            padding:
                EdgeInsets.all(context.isMobile ? AppSpacing.s4 : AppSpacing.s6),
            decoration: BoxDecoration(
              color: tema.colorScheme.surface,
              borderRadius: AppRadius.xlAll,
              border: Border.all(color: tema.colorScheme.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _kotak(warna, 18, lebar: 160),
                const SizedBox(height: AppSpacing.s6),
                if (dua)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: kolom),
                      const SizedBox(width: AppSpacing.s4),
                      Expanded(child: kolom),
                    ],
                  )
                else ...[
                  kolom,
                  const SizedBox(height: AppSpacing.s4),
                  kolom,
                ],
                const SizedBox(height: AppSpacing.s6),
                Align(
                  alignment: Alignment.centerRight,
                  child: _kotak(warna, 44, lebar: 180),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tampil bila data gagal dimuat (404, jaringan, server).
class _GagalMuat extends StatelessWidget {
  final bool tidakDitemukan;
  final String pesan;
  final VoidCallback saatCobaLagi;
  final VoidCallback saatKembali;

  const _GagalMuat({
    required this.tidakDitemukan,
    required this.pesan,
    required this.saatCobaLagi,
    required this.saatKembali,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s12,
      ),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Semantics(
        liveRegion: true,
        child: Column(
          children: [
            Icon(
              tidakDitemukan ? Icons.search_off_outlined : Icons.cloud_off_outlined,
              size: 48,
              color: tema.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: AppSpacing.s3),
            Text(
              tidakDitemukan ? 'Metode KB tidak ditemukan' : 'Data gagal dimuat',
              style: tema.textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.s1),
            Text(
              pesan,
              textAlign: TextAlign.center,
              style: tema.textTheme.bodyMedium
                  ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpacing.s4),
            Wrap(
              spacing: AppSpacing.s3,
              runSpacing: AppSpacing.s2,
              alignment: WrapAlignment.center,
              children: [
                OutlinedButton(
                  onPressed: saatKembali,
                  child: const Text('Kembali ke daftar'),
                ),
                // Mencoba ulang tidak berguna bila datanya memang tidak ada.
                if (!tidakDitemukan)
                  FilledButton.icon(
                    onPressed: saatCobaLagi,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Coba lagi'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}