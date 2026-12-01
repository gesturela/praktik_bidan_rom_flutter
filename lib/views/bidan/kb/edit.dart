import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/metode_kb_model.dart';
import '../../../models/pelayanan_kb_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/bidan/kb_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// HALAMAN: UBAH PELAYANAN KB (BIDAN)
// =============================================================================
//
// Route : AppRoutes.bidanKbEdit -> /bidan/kb/edit?pemeriksaan_id=
// Aturan: 1 pemeriksaan = 1 data KB. Pemeriksaan adalah kunci data, jadi
//         TIDAK BOLEH diubah di halaman ini (hanya ditampilkan terkunci).
//         Yang dapat diubah: metode KB, tarif, dan catatan.
//
// KONTRAK dengan KbViewModel (view_models/bidan/kb_view_model.dart):
//   List<MetodeKbModel> daftarMetode            // id, namaMetode, harga
//   PelayananKbModel?   detail                  // data KB yang sedang diubah
//   Future<void> muatUntukEdit(String pemeriksaanId)
//       // pakai SATU jalankan(): isi daftarMetode + detail sekaligus
//       // (supaya sedangMemuat tidak "padam" lebih awal oleh dua pemanggilan)
//   Future<bool> ubah(String pemeriksaanId, Map<String, dynamic> data)
//       // pakai kirim(); true = berhasil
//       // PUT /bidan/kb/detail?pemeriksaan_id=...
//       // data: {'metode_kb_id', 'harga', 'catatan'}
//   (dari BaseViewModel: sedangMemuat, sedangMenyimpan, adaError, error,
//    pesanError, kesalahanUntuk('kolom'), bersihkanError())
//
// Field model hanya dibaca di _PilihanMetode.dari() dan _isiAwal().
// Nama pasien diambil dari vm.namaPasienDari() (model hanya berisi kolom tabel).

class BidanKbEdit extends StatelessWidget {
  /// Dari query ?pemeriksaan_id= (wajib; kosong -> tampil state gagal).
  final String pemeriksaanId;

  const BidanKbEdit({super.key, required this.pemeriksaanId});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<KbViewModel>(
      create: (_) {
        final KbViewModel vm = KbViewModel();
        if (pemeriksaanId.isNotEmpty) {
          vm.muatUntukEdit(pemeriksaanId);
        }
        return vm;
      },
      child: _IsiHalaman(pemeriksaanId: pemeriksaanId),
    );
  }
}

// =============================================================================
// ADAPTER MODEL -> PILIHAN DROPDOWN
// =============================================================================

class _PilihanMetode {
  final String id;
  final String nama;
  final double harga;

  const _PilihanMetode(this.id, this.nama, this.harga);

  // ---- SESUAIKAN DI SINI bila nama field model berbeda ----
  factory _PilihanMetode.dari(MetodeKbModel m) {
    return _PilihanMetode(
      '${m.id}',
      '${m.namaMetode}',
      double.tryParse('${m.harga}') ?? 0,
    );
  }
}

/// 150000 -> "Rp 150.000"
String _rupiah(double nilai) {
  final String angka = nilai.round().toString();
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
// ISI HALAMAN
// =============================================================================

class _IsiHalaman extends StatefulWidget {
  final String pemeriksaanId;

  const _IsiHalaman({required this.pemeriksaanId});

  @override
  State<_IsiHalaman> createState() => _IsiHalamanState();
}

class _IsiHalamanState extends State<_IsiHalaman> {
  static const int _maksCatatan = 255;

  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _harga = TextEditingController();
  final TextEditingController _catatan = TextEditingController();

  /// Nilai awal dari server -> dipakai untuk mendeteksi perubahan.
  bool _terisi = false;
  String _awalMetode = '';
  String _awalHarga = '';
  String _awalCatatan = '';

  String? _metodeId;

  /// true setelah pengguna mengetik tarif sendiri -> tarif tidak lagi
  /// ditimpa otomatis saat metode diganti.
  bool _hargaManual = false;

  @override
  void dispose() {
    _harga.dispose();
    _catatan.dispose();
    super.dispose();
  }

  /// Ada perubahan dibanding data awal dari server?
  bool get _kotor {
    if (!_terisi) {
      return false;
    }
    return _metodeId != _awalMetode ||
        _harga.text.trim() != _awalHarga ||
        _catatan.text.trim() != _awalCatatan;
  }

  /// Rute tujuan setelah simpan / batal: halaman detail KB yang sama.
  String get _rutePulang => AppRoutes.toBidanKbShow(widget.pemeriksaanId);

  /// Mengisi form SEKALI saat data pertama kali tersedia.
  /// Dipanggil sebelum field dibangun, jadi aman tanpa setState.
  void _isiAwal(PelayananKbModel d) {
    if (_terisi) {
      return;
    }
    // ---- SESUAIKAN DI SINI bila nama field model berbeda ----
    _awalMetode = '${d.metodeKbId}';
    _awalHarga = (double.tryParse('${d.harga}') ?? 0).round().toString();
    _awalCatatan = (d.catatan ?? '').trim();

    _metodeId = _awalMetode;
    _harga.text = _awalHarga;
    _catatan.text = _awalCatatan;
    _terisi = true;
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  void _saatMetodeDipilih(String? id, List<_PilihanMetode> daftar) {
    context.read<KbViewModel>().bersihkanError();
    setState(() {
      _metodeId = id;
      if (!_hargaManual && id != null) {
        for (final _PilihanMetode m in daftar) {
          if (m.id == id) {
            _harga.text = m.harga.round().toString();
          }
        }
      }
    });
  }

  /// Mengembalikan tarif ke tarif standar metode yang dipilih.
  void _pakaiTarifMetode(_PilihanMetode metode) {
    context.read<KbViewModel>().bersihkanError();
    setState(() {
      _harga.text = metode.harga.round().toString();
      _hargaManual = false;
    });
  }

  Future<void> _kembali() async {
    if (_kotor) {
      final bool yakin = await Notifier.konfirmasi(
        context,
        judul: 'Buang perubahan?',
        pesan: 'Perubahan yang sudah dibuat belum disimpan dan akan hilang.',
        teksYa: 'Ya, Buang',
        teksTidak: 'Lanjut Mengubah',
        warnaYa: AppColors.danger,
      );
      if (!yakin || !mounted) {
        return;
      }
    }
    context.go(_rutePulang);
  }

  Future<void> _simpan() async {
    final KbViewModel vm = context.read<KbViewModel>();
    FocusScope.of(context).unfocus();

    if (!(_form.currentState?.validate() ?? false)) {
      Notifier.peringatan(context, 'Periksa kembali isian yang ditandai merah.');
      return;
    }

    if (!_kotor) {
      Notifier.info(context, 'Belum ada perubahan yang perlu disimpan.');
      return;
    }

    final bool berhasil = await vm.ubah(widget.pemeriksaanId, {
      'metode_kb_id': _metodeId,
      'harga': int.parse(_harga.text.trim()),
      'catatan': _catatan.text.trim().isEmpty ? null : _catatan.text.trim(),
    });

    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Pelayanan KB berhasil diperbarui.');
      context.go(_rutePulang);
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Perubahan gagal disimpan.');
    }
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final KbViewModel vm = context.watch<KbViewModel>();

    // Tombol/gestur kembali sistem ikut meminta konfirmasi bila ada perubahan.
    return PopScope(
      canPop: !_kotor || vm.sedangMenyimpan,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _kembali();
        }
      },
      child: SingleChildScrollView(
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(onKembali: _kembali),
              const SizedBox(height: AppSpacing.s6),
              _buatKonten(vm),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buatKonten(KbViewModel vm) {
    // Alamat tanpa pemeriksaan_id -> tidak ada yang bisa diubah.
    if (widget.pemeriksaanId.isEmpty) {
      return _KartuForm(
        child: _StateGagal(
          judul: 'Data tidak ditemukan',
          pesan: 'Alamat halaman tidak lengkap. Buka kembali dari daftar KB.',
          teksTombol: 'Ke Daftar KB',
          ikonTombol: Icons.arrow_back,
          onTombol: () => context.go(AppRoutes.bidanKb),
        ),
      );
    }

    final PelayananKbModel? detail = vm.detail;

    // Memuat pertama kali.
    if (detail == null && !vm.adaError) {
      return const _KartuForm(child: _KerangkaForm());
    }

    // Gagal memuat.
    if (detail == null) {
      final bool hilang = vm.error?.tidakDitemukan ?? false;
      if (hilang) {
        return _KartuForm(
          child: _StateGagal(
            judul: 'Data KB tidak ditemukan',
            pesan: 'Pelayanan KB untuk pemeriksaan ini tidak ada atau sudah dihapus.',
            teksTombol: 'Ke Daftar KB',
            ikonTombol: Icons.arrow_back,
            onTombol: () => context.go(AppRoutes.bidanKb),
          ),
        );
      }
      return _KartuForm(
        child: _StateGagal(
          judul: 'Formulir tidak dapat dimuat',
          pesan: vm.pesanError ?? 'Data pelayanan KB tidak dapat dimuat.',
          teksTombol: 'Coba Lagi',
          ikonTombol: Icons.refresh,
          onTombol: () => vm.muatUntukEdit(widget.pemeriksaanId),
        ),
      );
    }

    _isiAwal(detail);

    final List<_PilihanMetode> metode = [
      for (final MetodeKbModel m in vm.daftarMetode) _PilihanMetode.dari(m),
    ];
    final bool menyimpan = vm.sedangMenyimpan;

    return _KartuForm(
      child: Form(
        key: _form,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _BannerInfo(
              pesan: 'Pemeriksaan tidak dapat diubah karena menjadi kunci data KB. '
                  'Tanda * berarti wajib diisi.',
            ),

            // Galat dari server yang tidak terkait satu kolom pun
            // (mis. 409 / 500) tetap terlihat di dalam form.
            if (vm.adaError && !menyimpan) ...[
              const SizedBox(height: AppSpacing.s3),
              _BannerGalat(pesan: vm.pesanError ?? 'Terjadi kesalahan.'),
            ],
            const SizedBox(height: AppSpacing.s6),

            const _JudulSeksi('Data Pelayanan'),
            const SizedBox(height: AppSpacing.s4),

            // ---- Baris 1: Pemeriksaan (terkunci) | Metode KB
            _DuaKolom(
              kiri: _buatPemeriksaan(vm, detail),
              kanan: _buatMetode(vm, metode, menyimpan),
            ),
            const SizedBox(height: AppSpacing.s4),

            // ---- Baris 2: Tarif | Catatan
            _DuaKolom(
              kiri: _buatTarif(vm, metode, menyimpan),
              kanan: _buatCatatan(vm, menyimpan),
            ),

            const SizedBox(height: AppSpacing.s6),
            const Divider(),
            const SizedBox(height: AppSpacing.s4),
            _BarisTombol(
              menyimpan: menyimpan,
              adaPerubahan: _kotor,
              onBatal: _kembali,
              onSimpan: _simpan,
            ),
          ],
        ),
      ),
    );
  }

  // ---- Pemeriksaan (terkunci)
  Widget _buatPemeriksaan(KbViewModel vm, PelayananKbModel detail) {
    // ---- SESUAIKAN DI SINI bila nama field model berbeda ----
    final String? nama = vm.namaPasienDari(widget.pemeriksaanId);
    final bool adaNama = nama != null && nama.trim().isNotEmpty;
    final String teks = adaNama
        ? '${nama.trim()} (Pemeriksaan #${widget.pemeriksaanId})'
        : 'Pemeriksaan #${widget.pemeriksaanId}';

    return TextFormField(
      key: ValueKey('terkunci-$teks'),
      initialValue: teks,
      enabled: false,
      decoration: InputDecoration(
        labelText: 'Pemeriksaan *',
        prefixIcon: const Icon(Icons.lock_outline),
        helperText: 'Tidak dapat diubah.',
        errorText: vm.kesalahanUntuk('pemeriksaan_id'),
      ),
    );
  }

  // ---- Metode KB
  Widget _buatMetode(KbViewModel vm, List<_PilihanMetode> pilihan, bool menyimpan) {
    // Nilai dropdown wajib ada di dalam daftar item, kalau tidak Flutter error.
    String? nilai = _metodeId;
    bool ada = false;
    for (final _PilihanMetode m in pilihan) {
      if (m.id == nilai) {
        ada = true;
      }
    }
    if (!ada) {
      nilai = null;
    }

    return DropdownButtonFormField<String>(
      // ignore: deprecated_member_use
      value: nilai,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'Metode KB *',
        hintText: 'Pilih metode',
        prefixIcon: const Icon(Icons.family_restroom_outlined),
        helperText: pilihan.isEmpty
            ? 'Belum ada metode KB. Hubungi admin untuk menambahkannya.'
            : 'Mengganti metode akan mengisi tarif standar metode baru.',
        errorText: vm.kesalahanUntuk('metode_kb_id'),
      ),
      items: [
        for (final _PilihanMetode m in pilihan)
          DropdownMenuItem<String>(
            value: m.id,
            child: Text(
              '${m.nama} - ${_rupiah(m.harga)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: menyimpan ? null : (v) => _saatMetodeDipilih(v, pilihan),
      validator: (v) => v == null ? 'Metode KB wajib dipilih.' : null,
    );
  }

  // ---- Tarif
  Widget _buatTarif(KbViewModel vm, List<_PilihanMetode> pilihan, bool menyimpan) {
    // Cari tarif standar metode terpilih (untuk tombol "pakai tarif standar").
    _PilihanMetode? terpilih;
    for (final _PilihanMetode m in pilihan) {
      if (m.id == _metodeId) {
        terpilih = m;
      }
    }
    final bool berbeda =
        terpilih != null && _harga.text.trim() != terpilih.harga.round().toString();

    return TextFormField(
      controller: _harga,
      enabled: !menyimpan,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.next,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(10),
      ],
      decoration: InputDecoration(
        labelText: 'Tarif *',
        hintText: '0',
        prefixText: 'Rp ',
        prefixIcon: const Icon(Icons.payments_outlined),
        suffixIcon: (terpilih != null && berbeda && !menyimpan)
            ? IconButton(
                tooltip: 'Pakai tarif standar metode (${_rupiah(terpilih.harga)})',
                icon: const Icon(Icons.restart_alt),
                onPressed: () => _pakaiTarifMetode(terpilih!),
              )
            : null,
        helperText: terpilih == null
            ? 'Isi 0 bila gratis.'
            : 'Tarif standar metode: ${_rupiah(terpilih.harga)}.',
        errorText: vm.kesalahanUntuk('harga'),
      ),
      onChanged: (_) {
        _hargaManual = true;
        setState(() {}); // memperbarui status "kotor" & tombol tarif standar
        vm.bersihkanError();
      },
      validator: (v) {
        final String teks = (v ?? '').trim();
        if (teks.isEmpty) {
          return 'Tarif wajib diisi (isi 0 bila gratis).';
        }
        if (int.tryParse(teks) == null) {
          return 'Tarif harus berupa angka.';
        }
        return null;
      },
    );
  }

  // ---- Catatan
  Widget _buatCatatan(KbViewModel vm, bool menyimpan) {
    return TextFormField(
      controller: _catatan,
      enabled: !menyimpan,
      minLines: 3,
      maxLines: 3,
      maxLength: _maksCatatan,
      textInputAction: TextInputAction.newline,
      keyboardType: TextInputType.multiline,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(
        labelText: 'Catatan (opsional)',
        hintText: 'Contoh: kontrol ulang 1 bulan lagi',
        alignLabelWithHint: true,
        errorText: vm.kesalahanUntuk('catatan'),
      ),
      onChanged: (_) {
        setState(() {}); // memperbarui status "kotor"
        vm.bersihkanError();
      },
    );
  }
}

// =============================================================================
// KOMPONEN TAMPILAN
// =============================================================================

class _Header extends StatelessWidget {
  final VoidCallback onKembali;

  const _Header({required this.onKembali});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton.outlined(
          tooltip: 'Kembali ke detail KB',
          icon: const Icon(Icons.arrow_back),
          onPressed: onKembali,
        ),
        const SizedBox(width: AppSpacing.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Pelayanan KB / Ubah', style: tema.textTheme.bodySmall),
              Semantics(
                header: true,
                child: Text('Ubah Pelayanan KB',
                    style: tema.textTheme.headlineSmall),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Perbarui metode, tarif, atau catatan keluarga berencana pada pemeriksaan ini.',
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

/// Kartu form full-width (sesuai CRUD_DESIGN.md).
class _KartuForm extends StatelessWidget {
  final Widget child;

  const _KartuForm({required this.child});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.s6),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      child: child,
    );
  }
}

class _JudulSeksi extends StatelessWidget {
  final String teks;

  const _JudulSeksi(this.teks);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Text(teks, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}

class _BannerInfo extends StatelessWidget {
  final String pesan;

  const _BannerInfo({required this.pesan});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s3),
      decoration: BoxDecoration(
        color: AppColors.info.withValues(alpha: 0.1),
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.info.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, color: AppColors.info, size: 20),
          const SizedBox(width: AppSpacing.s3),
          Expanded(child: Text(pesan, style: tema.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

/// Galat dari server yang menetap di dalam form (liveRegion: dibacakan
/// pembaca layar saat muncul). Ikon + teks, tidak hanya warna.
class _BannerGalat extends StatelessWidget {
  final String pesan;

  const _BannerGalat({required this.pesan});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.s3),
        decoration: BoxDecoration(
          color: AppColors.danger.withValues(alpha: 0.1),
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: AppColors.danger.withValues(alpha: 0.35)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.error_outline, color: AppColors.danger, size: 20),
            const SizedBox(width: AppSpacing.s3),
            Expanded(child: Text(pesan, style: tema.textTheme.bodyMedium)),
          ],
        ),
      ),
    );
  }
}

/// Dua kolom sejajar di layar lebar, bertumpuk di layar sempit.
/// Selalu mengisi 100% lebar kartu.
class _DuaKolom extends StatelessWidget {
  final Widget kiri;
  final Widget kanan;

  const _DuaKolom({required this.kiri, required this.kanan});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, ukuran) {
        if (ukuran.maxWidth < 600) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [kiri, const SizedBox(height: AppSpacing.s4), kanan],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: kiri),
            const SizedBox(width: AppSpacing.s4),
            Expanded(child: kanan),
          ],
        );
      },
    );
  }
}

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
      child: const Text('Batal'),
    );

    final Widget simpan = FilledButton.icon(
      onPressed: menyimpan ? null : onSimpan,
      icon: menyimpan
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.save_outlined, size: 20),
      label: Text(menyimpan ? 'Menyimpan...' : 'Simpan Perubahan'),
    );

    // Penanda perubahan belum disimpan (ikon + teks, bukan hanya warna).
    final Widget penanda = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.edit_note, size: 20, color: tema.colorScheme.onSurfaceVariant),
        const SizedBox(width: AppSpacing.s2),
        Text(
          'Ada perubahan yang belum disimpan',
          style: tema.textTheme.bodySmall
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    // Layar sempit: tombol utama di atas, selebar layar.
    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (adaPerubahan) ...[
            Center(child: penanda),
            const SizedBox(height: AppSpacing.s3),
          ],
          simpan,
          const SizedBox(height: AppSpacing.s3),
          batal,
        ],
      );
    }

    return Row(
      children: [
        if (adaPerubahan) Expanded(child: Align(alignment: Alignment.centerLeft, child: penanda)),
        if (!adaPerubahan) const Spacer(),
        batal,
        const SizedBox(width: AppSpacing.s3),
        simpan,
      ],
    );
  }
}

class _StateGagal extends StatelessWidget {
  final String judul;
  final String pesan;
  final String teksTombol;
  final IconData ikonTombol;
  final VoidCallback onTombol;

  const _StateGagal({
    required this.judul,
    required this.pesan,
    required this.teksTombol,
    required this.ikonTombol,
    required this.onTombol,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s10),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: tema.colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.cloud_off_outlined,
                    size: 30, color: tema.colorScheme.primary),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(judul,
                  textAlign: TextAlign.center, style: tema.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.s2),
              Text(pesan,
                  textAlign: TextAlign.center, style: tema.textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.s6),
              OutlinedButton.icon(
                onPressed: onTombol,
                icon: Icon(ikonTombol, size: 20),
                label: Text(teksTombol),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Skeleton loader berbentuk form (grid 2 kolom) yang berdenyut.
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
  )..repeat(reverse: true);

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color warna = Theme.of(context).colorScheme.surfaceContainerHighest;

    Widget kotak(double tinggi) => Container(
          height: tinggi,
          decoration: BoxDecoration(color: warna, borderRadius: AppRadius.lgAll),
        );

    Widget baris(double tinggi) => Row(
          children: [
            Expanded(child: kotak(tinggi)),
            const SizedBox(width: AppSpacing.s4),
            Expanded(child: kotak(tinggi)),
          ],
        );

    return Semantics(
      label: 'Memuat formulir',
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.45, end: 1).animate(_anim),
          child: Column(
            children: [
              kotak(48),
              const SizedBox(height: AppSpacing.s6),
              baris(48),
              const SizedBox(height: AppSpacing.s4),
              baris(96),
              const SizedBox(height: AppSpacing.s6),
              Align(
                alignment: Alignment.centerRight,
                child: SizedBox(width: 200, child: kotak(44)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}