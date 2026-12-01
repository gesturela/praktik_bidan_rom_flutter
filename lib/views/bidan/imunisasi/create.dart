import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/jenis_imunisasi_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/bidan/imunisasi_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman Tambah Pemberian Imunisasi (peran Bidan).
///
/// Route : AppRoutes.bidanImunisasiCreate -> /bidan/imunisasi/create?pemeriksaan_id=
/// Dipakai oleh app_router.dart:
///   BidanImunisasiCreate(pemeriksaanId: state.uri.queryParameters['pemeriksaan_id'])
///
/// Aturan:
///  - Jika [pemeriksaanId] terisi, kolom pemeriksaan dikunci (dibaca saja).
///    Jika tidak, bidan memilih pemeriksaan dari dropdown.
///  - Pasangan (pemeriksaan, jenis imunisasi) harus unik. Pelanggaran dari
///    server (409 / 422) ditampilkan di form.
///
/// Kontrak dari BidanImunisasiViewModel yang dipakai halaman ini:
///   daftarJenis        : List<JenisImunisasiModel>  (id, namaImunisasi, harga)
///   daftarPemeriksaan  : List<PilihanPemeriksaan>   (id, label)
///   muatReferensi({String? pemeriksaanId})          : Future<void>
///   simpan(Map<String, dynamic> data)               : Future<bool>
///   + dari BaseViewModel: sedangMemuat, sedangMenyimpan, adaError,
///     pesanError, error, kesalahanUntuk('kolom'), bersihkanError()
///
/// Kunci data yang dikirim ke API (sesuai tabel pemberian_imunisasi):
///   pemeriksaan_id, jenis_imunisasi_id, dosis_ke, harga
class BidanImunisasiCreate extends StatelessWidget {
  final String? pemeriksaanId;

  const BidanImunisasiCreate({super.key, this.pemeriksaanId});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<BidanImunisasiViewModel>(
      create: (_) => BidanImunisasiViewModel(),
      child: _FormTambah(pemeriksaanId: pemeriksaanId),
    );
  }
}

// =============================================================================
// FUNGSI BANTU
// =============================================================================

/// 150000 -> "Rp 150.000"
String _rupiah(num nilai) {
  final int bulat = nilai.round();
  final String angka = bulat.abs().toString();

  String hasil = '';
  int hitung = 0;
  for (int i = angka.length - 1; i >= 0; i--) {
    hasil = angka[i] + hasil;
    hitung++;
    if (hitung % 3 == 0 && i != 0) {
      hasil = '.$hasil';
    }
  }
  return 'Rp ${bulat < 0 ? '-' : ''}$hasil';
}

// =============================================================================
// FORM
// =============================================================================
class _FormTambah extends StatefulWidget {
  final String? pemeriksaanId;

  const _FormTambah({required this.pemeriksaanId});

  @override
  State<_FormTambah> createState() => _FormTambahState();
}

class _FormTambahState extends State<_FormTambah> {
  final GlobalKey<FormState> _kunciForm = GlobalKey<FormState>();
  final GlobalKey _kunciBanner = GlobalKey();

  final TextEditingController _kontrolDosis = TextEditingController(text: '1');
  final TextEditingController _kontrolHarga = TextEditingController();

  int? _pemeriksaanDipilih;
  int? _jenisDipilih;

  /// true jika bidan sudah mengetik harga sendiri -> harga tidak lagi
  /// ditimpa otomatis saat jenis imunisasi diganti.
  bool _hargaManual = false;

  /// true jika ada isian yang diubah (untuk peringatan sebelum keluar).
  bool _kotor = false;

  bool get _pemeriksaanTerkunci {
    final String? id = widget.pemeriksaanId;
    return id != null && id.isNotEmpty;
  }

  @override
  void initState() {
    super.initState();
    _pemeriksaanDipilih = int.tryParse(widget.pemeriksaanId ?? '');

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _muatReferensi();
      }
    });
  }

  @override
  void dispose() {
    _kontrolDosis.dispose();
    _kontrolHarga.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _muatReferensi() {
    return context
        .read<BidanImunisasiViewModel>()
        .muatReferensi(pemeriksaanId: widget.pemeriksaanId);
  }

  /// Menandai form sudah diubah dan menghapus error server lama.
  void _tandaiUbah() {
    context.read<BidanImunisasiViewModel>().bersihkanError();
    if (!_kotor) {
      setState(() => _kotor = true);
    }
  }

  void _kembali() {
    context.go(AppRoutes.toBidanImunisasi(pemeriksaanId: widget.pemeriksaanId));
  }

  /// Dipanggil tombol Batal / tombol kembali.
  Future<void> _batal() async {
    if (!_kotor) {
      _kembali();
      return;
    }
    final bool yakin = await Notifier.konfirmasi(
      context,
      judul: 'Buang isian?',
      pesan: 'Data yang sudah diisi belum disimpan dan akan hilang.',
      teksYa: 'Buang',
      teksTidak: 'Lanjut Mengisi',
      warnaYa: AppColors.danger,
    );
    if (yakin && mounted) {
      _kembali();
    }
  }

  void _saatJenisBerubah(int? id, List<JenisImunisasiModel> daftar) {
    _tandaiUbah();
    setState(() {
      _jenisDipilih = id;

      // Isi harga otomatis dari tarif jenis imunisasi (jika belum diubah manual).
      if (id != null && !_hargaManual) {
        for (final jenis in daftar) {
          if (jenis.id == id) {
            _kontrolHarga.text = jenis.harga.round().toString();
            break;
          }
        }
      }
    });
  }

  Future<void> _simpan() async {
    FocusScope.of(context).unfocus();

    final bool valid = _kunciForm.currentState?.validate() ?? false;
    if (!valid) {
      Notifier.peringatan(context, 'Periksa kembali isian yang ditandai merah.');
      return;
    }

    final vm = context.read<BidanImunisasiViewModel>();

    final bool berhasil = await vm.simpan({
      'pemeriksaan_id': _pemeriksaanDipilih,
      'jenis_imunisasi_id': _jenisDipilih,
      'dosis_ke': int.parse(_kontrolDosis.text.trim()),
      'harga': int.parse(_kontrolHarga.text.trim()),
    });
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Data imunisasi berhasil ditambahkan.');
      _kembali();
      return;
    }

    // Gagal: gulir ke banner error supaya pasti terlihat.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final BuildContext? c = _kunciBanner.currentContext;
      if (c != null) {
        Scrollable.ensureVisible(
          c,
          duration: const Duration(milliseconds: 250),
          alignment: 0.1,
        );
      }
    });
  }

  // ---------------------------------------------------------------------------
  // VALIDASI (sisi aplikasi; server tetap memvalidasi ulang)
  // ---------------------------------------------------------------------------

  String? _cekPemeriksaan(int? nilai) {
    if (nilai == null) {
      return 'Pemeriksaan wajib dipilih.';
    }
    return null;
  }

  String? _cekJenis(int? nilai) {
    if (nilai == null) {
      return 'Jenis imunisasi wajib dipilih.';
    }
    return null;
  }

  String? _cekDosis(String? nilai) {
    final String teks = (nilai ?? '').trim();
    if (teks.isEmpty) {
      return 'Dosis ke- wajib diisi.';
    }
    final int? angka = int.tryParse(teks);
    if (angka == null || angka < 1) {
      return 'Dosis minimal 1.';
    }
    if (angka > 255) {
      return 'Dosis maksimal 255.';
    }
    return null;
  }

  String? _cekHarga(String? nilai) {
    final String teks = (nilai ?? '').trim();
    if (teks.isEmpty) {
      return 'Harga wajib diisi (isi 0 jika gratis).';
    }
    if (int.tryParse(teks) == null) {
      return 'Harga harus berupa angka.';
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<BidanImunisasiViewModel>();
    final tema = Theme.of(context);

    final bool menyimpan = vm.sedangMenyimpan;
    final bool memuatReferensi = vm.sedangMemuat;
    final bool referensiGagal =
        vm.adaError && vm.daftarJenis.isEmpty && !memuatReferensi;

    // Tombol kembali sistem juga meminta konfirmasi bila ada isian belum tersimpan.
    return PopScope(
      canPop: !_kotor,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _batal();
        }
      },
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: AppContainer(
          child: SizedBox(
            width: double.infinity, // full width (CRUD_DESIGN bagian 1)
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Header(onKembali: menyimpan ? null : _batal),
                const SizedBox(height: AppSpacing.s6),
                Container(
                  width: double.infinity,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: tema.colorScheme.surface,
                    borderRadius: AppRadius.xlAll,
                    border: Border.all(color: tema.colorScheme.outlineVariant),
                    boxShadow: AppShadows.sm,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: 3,
                        child: memuatReferensi
                            ? const LinearProgressIndicator()
                            : null,
                      ),
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.s6),
                        child: Form(
                          key: _kunciForm,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (vm.adaError)
                                Padding(
                                  padding: const EdgeInsets.only(
                                      bottom: AppSpacing.s4),
                                  child: _BannerError(
                                    key: _kunciBanner,
                                    pesan: vm.pesanError ?? 'Terjadi kesalahan.',
                                    onCobaLagi:
                                        referensiGagal ? _muatReferensi : null,
                                  ),
                                ),
                              _bagianPemeriksaan(vm, menyimpan, memuatReferensi),
                              const SizedBox(height: AppSpacing.s6),
                              const Divider(),
                              const SizedBox(height: AppSpacing.s6),
                              _bagianImunisasi(vm, menyimpan, memuatReferensi),
                              const SizedBox(height: AppSpacing.s6),
                              const Divider(),
                              const SizedBox(height: AppSpacing.s4),
                              _TombolForm(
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
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---- Bagian 1: pemeriksaan -------------------------------------------------
  Widget _bagianPemeriksaan(
    BidanImunisasiViewModel vm,
    bool menyimpan,
    bool memuat,
  ) {
    final List<DropdownMenuItem<int>> pilihan = [];
    for (final p in vm.daftarPemeriksaan) {
      pilihan.add(
        DropdownMenuItem<int>(
          value: p.id,
          child: Text(p.label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      );
    }

    // Nilai terpilih hanya valid bila ada di daftar (hindari error Dropdown).
    int? nilai = _pemeriksaanDipilih;
    bool ada = false;
    for (final p in vm.daftarPemeriksaan) {
      if (p.id == nilai) {
        ada = true;
      }
    }
    if (!ada) {
      nilai = null;
    }

    Widget kolom;
    if (_pemeriksaanTerkunci) {
      // Dikunci: pemeriksaan dibawa dari halaman sebelumnya.
      String teks = 'Pemeriksaan #${widget.pemeriksaanId}';
      for (final p in vm.daftarPemeriksaan) {
        if (p.id == _pemeriksaanDipilih) {
          teks = p.label;
        }
      }
      kolom = InputDecorator(
        decoration: InputDecoration(
          labelText: 'Pemeriksaan',
          prefixIcon: const Icon(Icons.lock_outline),
          helperText: 'Terisi otomatis dari halaman sebelumnya.',
          errorText: vm.kesalahanUntuk('pemeriksaan_id'),
          enabled: false,
        ),
        child: Text(
          teks,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      );
    } else {
      kolom = DropdownButtonFormField<int>(
        // ignore: deprecated_member_use
        value: nilai,
        isExpanded: true,
        items: pilihan,
        validator: _cekPemeriksaan,
        onChanged: (menyimpan || memuat)
            ? null
            : (id) {
                _tandaiUbah();
                setState(() => _pemeriksaanDipilih = id);
              },
        decoration: InputDecoration(
          labelText: 'Pemeriksaan *',
          hintText: memuat ? 'Memuat daftar...' : 'Pilih pemeriksaan',
          prefixIcon: const Icon(Icons.monitor_heart_outlined),
          helperText: 'Pemeriksaan pasien tempat imunisasi diberikan.',
          errorText: vm.kesalahanUntuk('pemeriksaan_id'),
        ),
      );
    }

    return _Bagian(
      judul: 'Data Pemeriksaan',
      keterangan: 'Tentukan pemeriksaan yang akan dicatat imunisasinya.',
      anak: kolom,
    );
  }

  // ---- Bagian 2: detail imunisasi --------------------------------------------
  Widget _bagianImunisasi(
    BidanImunisasiViewModel vm,
    bool menyimpan,
    bool memuat,
  ) {
    final List<DropdownMenuItem<int>> pilihanJenis = [];
    for (final j in vm.daftarJenis) {
      pilihanJenis.add(
        DropdownMenuItem<int>(
          value: j.id,
          child: Text(
            j.namaImunisasi,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    }

    int? nilaiJenis = _jenisDipilih;
    num? tarifStandar;
    bool ada = false;
    for (final j in vm.daftarJenis) {
      if (j.id == nilaiJenis) {
        ada = true;
        tarifStandar = j.harga;
      }
    }
    if (!ada) {
      nilaiJenis = null;
    }

    final Widget kolomJenis = DropdownButtonFormField<int>(
      // ignore: deprecated_member_use
      value: nilaiJenis,
      isExpanded: true,
      items: pilihanJenis,
      validator: _cekJenis,
      onChanged: (menyimpan || memuat)
          ? null
          : (id) => _saatJenisBerubah(id, vm.daftarJenis),
      decoration: InputDecoration(
        labelText: 'Jenis Imunisasi *',
        hintText: memuat ? 'Memuat daftar...' : 'Pilih jenis imunisasi',
        prefixIcon: const Icon(Icons.vaccines_outlined),
        errorText: vm.kesalahanUntuk('jenis_imunisasi_id'),
      ),
    );

    final Widget kolomDosis = TextFormField(
      controller: _kontrolDosis,
      enabled: !menyimpan,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.next,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      validator: _cekDosis,
      onChanged: (_) => _tandaiUbah(),
      decoration: InputDecoration(
        labelText: 'Dosis Ke- *',
        prefixIcon: const Icon(Icons.numbers),
        helperText: 'Contoh: 1 untuk dosis pertama.',
        errorText: vm.kesalahanUntuk('dosis_ke'),
      ),
    );

    // Pratinjau format rupiah di bawah kolom harga.
    String bantuHarga = 'Dapat diubah bila harga berbeda dari tarif standar.';
    final int? hargaKetik = int.tryParse(_kontrolHarga.text.trim());
    if (hargaKetik != null) {
      bantuHarga = _rupiah(hargaKetik);
      if (tarifStandar != null) {
        bantuHarga = '$bantuHarga  •  Tarif standar ${_rupiah(tarifStandar)}';
      }
    } else if (tarifStandar != null) {
      bantuHarga = 'Tarif standar ${_rupiah(tarifStandar)}';
    }

    final Widget kolomHarga = TextFormField(
      controller: _kontrolHarga,
      enabled: !menyimpan,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      validator: _cekHarga,
      onFieldSubmitted: (_) => _simpan(),
      onChanged: (_) {
        _hargaManual = true;
        _tandaiUbah();
        setState(() {}); // memperbarui pratinjau rupiah
      },
      decoration: InputDecoration(
        labelText: 'Harga *',
        prefixIcon: const Icon(Icons.payments_outlined),
        prefixText: 'Rp ',
        helperText: bantuHarga,
        errorText: vm.kesalahanUntuk('harga'),
      ),
    );

    return _Bagian(
      judul: 'Detail Imunisasi',
      keterangan: 'Pilih vaksin, urutan dosis, dan harga yang dibebankan.',
      anak: _Grid2(
        kiri: kolomJenis,
        kanan: kolomDosis,
        bawah: kolomHarga,
      ),
    );
  }
}

// =============================================================================
// KOMPONEN
// =============================================================================

/// Kepala halaman: tombol kembali + judul + deskripsi.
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
          tooltip: 'Kembali ke daftar imunisasi',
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
                child: Text('Tambah Imunisasi', style: tema.textTheme.headlineMedium),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Catat pemberian imunisasi baru pada pemeriksaan pasien. '
                'Tanda * berarti wajib diisi.',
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

/// Satu bagian form: judul + keterangan + isi.
class _Bagian extends StatelessWidget {
  final String judul;
  final String keterangan;
  final Widget anak;

  const _Bagian({
    required this.judul,
    required this.keterangan,
    required this.anak,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(judul, style: tema.textTheme.titleMedium),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(keterangan, style: tema.textTheme.bodySmall),
        const SizedBox(height: AppSpacing.s4),
        anak,
      ],
    );
  }
}

/// Grid form: 2 kolom di layar lebar (kiri | kanan), baris bawah selebar penuh.
/// Di layar sempit semuanya menumpuk satu kolom.
class _Grid2 extends StatelessWidget {
  final Widget kiri;
  final Widget kanan;
  final Widget bawah;

  const _Grid2({required this.kiri, required this.kanan, required this.bawah});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 600) {
          return Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 2, child: kiri),
                  const SizedBox(width: AppSpacing.s4),
                  Expanded(flex: 1, child: kanan),
                ],
              ),
              const SizedBox(height: AppSpacing.s4),
              bawah,
            ],
          );
        }

        return Column(
          children: [
            kiri,
            const SizedBox(height: AppSpacing.s4),
            kanan,
            const SizedBox(height: AppSpacing.s4),
            bawah,
          ],
        );
      },
    );
  }
}

/// Banner kesalahan di atas form (ikon + teks, bukan hanya warna).
class _BannerError extends StatelessWidget {
  final String pesan;
  final VoidCallback? onCobaLagi;

  const _BannerError({super.key, required this.pesan, this.onCobaLagi});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      liveRegion: true, // pembaca layar langsung membacakan saat muncul
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.s3),
        decoration: BoxDecoration(
          color: const Color(0xFFFEE2E2), // red-100
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: const Color(0xFFFCA5A5)), // red-300
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.error_outline, color: Color(0xFF991B1B)),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Text(
                pesan,
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: const Color(0xFF991B1B)), // red-800
              ),
            ),
            if (onCobaLagi != null) ...[
              const SizedBox(width: AppSpacing.s2),
              TextButton(onPressed: onCobaLagi, child: const Text('Coba Lagi')),
            ],
          ],
        ),
      ),
    );
  }
}

/// Baris tombol Batal / Simpan.
/// Layar lebar: rata kanan. Layar sempit: menumpuk, Simpan di atas, selebar layar.
class _TombolForm extends StatelessWidget {
  final bool menyimpan;
  final VoidCallback onBatal;
  final VoidCallback onSimpan;

  const _TombolForm({
    required this.menyimpan,
    required this.onBatal,
    required this.onSimpan,
  });

  @override
  Widget build(BuildContext context) {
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
      label: Text(menyimpan ? 'Menyimpan...' : 'Simpan'),
    );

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