import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/obat_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/staf/penyesuaian_stok_view_model.dart';
import '../../partials/notifier.dart';

/// Form tambah Penyesuaian Stok (peran Staf).
///
/// Dibuka dari index lewat AppRoutes.stafPenyesuaianStokCreate, atau dari
/// halaman obat lewat ?obat_id=... supaya obatnya langsung terpilih.
///
/// Penyesuaian stok = LOG AUDIT: setelah disimpan tidak bisa diubah / dihapus,
/// karena itu ada dialog konfirmasi sebelum data dikirim.
///
/// ---------------------------------------------------------------------------
/// KONTRAK VIEW MODEL (yang dipakai halaman ini)
/// ---------------------------------------------------------------------------
/// File: lib/view_models/staf/penyesuaian_stok_view_model.dart
/// (view model yang sama dengan index.dart; tambahkan yang belum ada)
///
///   List<ObatModel> daftarObat;           // isi dropdown obat (id, namaObat)
///   Future<void> muatReferensi();         // ambil daftar obat -> pakai jalankan()
///   Future<bool> tambah(Map<String, dynamic> data); // pakai kirim(); true = berhasil
///
/// Data yang dikirim ke API (POST /staf/penyesuaian-stok):
///   { "obat_id": 3, "jumlah": -5, "alasan": "Rusak" }
///   jumlah BERTANDA: positif = penambahan, negatif = pengurangan.
///   (dicatat_oleh dan waktu diisi server dari token login.)
///
/// Error 422 dari server ditampilkan di bawah kolom terkait lewat
/// vm.kesalahanUntuk('obat_id' / 'jumlah' / 'alasan').
class StafPenyesuaianStokCreate extends StatelessWidget {
  /// Dari query ?obat_id= (opsional).
  final String? obatId;

  const StafPenyesuaianStokCreate({super.key, this.obatId});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PenyesuaianStokViewModel>(
      create: (_) => PenyesuaianStokViewModel()..muatReferensi(),
      child: _Halaman(obatIdAwal: int.tryParse(obatId ?? '')),
    );
  }
}

// =============================================================================
// FUNGSI BANTU
// =============================================================================

enum _Arah { tambah, kurang }

const int _batasAlasan = 255; // varchar(255) di tabel penyesuaian_stok

/// Pilihan alasan cepat (contoh dari komentar kolom `alasan` di database).
const List<String> _alasanCepat = [
  'Rusak',
  'Kedaluwarsa',
  'Stok opname',
  'Hilang',
  'Koreksi input',
];

// Warna teks ringkasan (cukup gelap agar kontras terbaca).
const Color _hijauTeks = Color(0xFF15803D);
const Color _merahTeks = Color(0xFFB91C1C);

// =============================================================================
// HALAMAN
// =============================================================================

class _Halaman extends StatefulWidget {
  final int? obatIdAwal;

  const _Halaman({this.obatIdAwal});

  @override
  State<_Halaman> createState() => _HalamanState();
}

class _HalamanState extends State<_Halaman> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _kontrolJumlah = TextEditingController();
  final TextEditingController _kontrolAlasan = TextEditingController();

  int? _obatId;
  _Arah _arah = _Arah.tambah;
  String? _kesalahanObat;
  bool _sudahSimpan = false;

  @override
  void initState() {
    super.initState();
    _obatId = widget.obatIdAwal;
  }

  @override
  void dispose() {
    _kontrolJumlah.dispose();
    _kontrolAlasan.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // STATUS FORM
  // ---------------------------------------------------------------------------

  /// true jika pengguna sudah mengisi sesuatu (untuk peringatan saat keluar).
  bool get _kotor {
    if (_sudahSimpan) {
      return false;
    }
    final bool obatBerubah = _obatId != widget.obatIdAwal;
    return obatBerubah ||
        _kontrolJumlah.text.isNotEmpty ||
        _kontrolAlasan.text.trim().isNotEmpty;
  }

  int? get _jumlah => int.tryParse(_kontrolJumlah.text.trim());

  String? _namaObat(PenyesuaianStokViewModel vm) {
    for (final ObatModel o in vm.daftarObat) {
      if (o.id == _obatId) {
        return o.namaObat;
      }
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  /// Kembali ke daftar (aman dipakai walau halaman dibuka langsung lewat go).
  void _kembali() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.stafPenyesuaianStok);
    }
  }

  /// Dipanggil saat tombol Batal / panah kembali ditekan.
  Future<void> _batal() async {
    if (!_kotor) {
      _kembali();
      return;
    }
    final bool yakin = await Notifier.konfirmasi(
      context,
      judul: 'Batalkan pengisian?',
      pesan: 'Data yang sudah Anda isi akan hilang.',
      teksYa: 'Ya, batalkan',
      teksTidak: 'Lanjut mengisi',
      warnaYa: AppColors.danger,
    );
    if (yakin && mounted) {
      setState(() => _sudahSimpan = true); // lewati peringatan berikutnya
      _kembali();
    }
  }

  Future<void> _simpan() async {
    final vm = context.read<PenyesuaianStokViewModel>();
    vm.bersihkanError();

    final bool formBenar = _form.currentState!.validate();
    if (_obatId == null) {
      setState(() => _kesalahanObat = 'Pilih obat terlebih dahulu.');
    }
    if (!formBenar || _obatId == null) {
      return;
    }

    final int jumlah = _jumlah!;
    final String nama = _namaObat(vm) ?? 'obat ini';
    final String arah = _arah == _Arah.tambah ? 'bertambah' : 'berkurang';

    // Log audit tidak bisa diubah -> minta konfirmasi dulu.
    final bool yakin = await Notifier.konfirmasi(
      context,
      judul: 'Simpan penyesuaian?',
      pesan: 'Stok $nama akan $arah $jumlah. '
          'Penyesuaian stok tidak dapat diubah atau dihapus setelah disimpan.',
      teksYa: 'Simpan',
      warnaYa: AppColors.pink[600]!,
    );
    if (!yakin || !mounted) {
      return;
    }

    final bool berhasil = await vm.tambah({
      'obat_id': _obatId,
      'jumlah': _arah == _Arah.tambah ? jumlah : -jumlah,
      'alasan': _kontrolAlasan.text.trim(),
    });
    if (!mounted) {
      return;
    }

    if (berhasil) {
      setState(() => _sudahSimpan = true);
      Notifier.sukses(context, 'Penyesuaian stok berhasil dicatat.');
      _kembali();
      return;
    }

    // Gagal: error 422 tampil di bawah kolom; selain itu tampil sebagai toast.
    if (vm.error != null && !vm.error!.validasiGagal) {
      Notifier.gagal(context, vm.pesanError ?? 'Gagal menyimpan data.');
    } else {
      Notifier.peringatan(context, 'Periksa kembali isian yang ditandai.');
    }
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PenyesuaianStokViewModel>();
    final tema = Theme.of(context);

    // PopScope: tombol kembali sistem juga meminta konfirmasi bila form terisi.
    return PopScope(
      canPop: !_kotor,
      onPopInvokedWithResult: (didPop, hasil) {
        if (!didPop) {
          _batal();
        }
      },
      child: SingleChildScrollView(
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(onKembali: _batal),
              const SizedBox(height: AppSpacing.s6),
              Container(
                padding: EdgeInsets.all(
                  context.responsive(
                    mobile: AppSpacing.s4,
                    desktop: AppSpacing.s6,
                  ),
                ),
                decoration: BoxDecoration(
                  color: tema.colorScheme.surface,
                  borderRadius: AppRadius.xlAll,
                  border: Border.all(color: tema.colorScheme.outlineVariant),
                  boxShadow: AppShadows.sm,
                ),
                child: Form(
                  key: _form,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: _buatIsiForm(vm),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buatIsiForm(PenyesuaianStokViewModel vm) {
    final bool sibuk = vm.sedangMenyimpan;
    final bool referensiGagal =
        vm.adaError && vm.daftarObat.isEmpty && !vm.sedangMemuat;

    // ---- Kolom obat
    Widget kolomObat;
    if (vm.sedangMemuat && vm.daftarObat.isEmpty) {
      kolomObat = const _PenampungMemuat(label: 'Memuat daftar obat...');
    } else if (referensiGagal) {
      kolomObat = _PesanGagalMuat(
        pesan: vm.pesanError ?? 'Daftar obat gagal dimuat.',
        onUlangi: () => vm.muatReferensi(),
      );
    } else {
      kolomObat = _PilihObat(
        daftar: vm.daftarObat,
        terpilih: _obatId,
        aktif: !sibuk,
        pesanError: _kesalahanObat ?? vm.kesalahanUntuk('obat_id'),
        onPilih: (id) {
          vm.bersihkanError();
          setState(() {
            _obatId = id;
            _kesalahanObat = null;
          });
        },
      );
    }

    // ---- Kolom arah perubahan
    final Widget kolomArah = _PilihArah(
      arah: _arah,
      aktif: !sibuk,
      onUbah: (nilai) => setState(() => _arah = nilai),
    );

    // ---- Kolom jumlah
    final Widget kolomJumlah = TextFormField(
      controller: _kontrolJumlah,
      enabled: !sibuk,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      textInputAction: TextInputAction.next,
      onChanged: (_) {
        vm.bersihkanError();
        setState(() {});
      },
      decoration: InputDecoration(
        labelText: 'Jumlah *',
        hintText: 'Contoh: 10',
        helperText: 'Isi angka saja. Arah perubahan dipilih di sebelah.',
        errorText: vm.kesalahanUntuk('jumlah'),
        prefixIcon: const Icon(Icons.numbers),
      ),
      validator: (teks) {
        final String nilai = (teks ?? '').trim();
        if (nilai.isEmpty) {
          return 'Jumlah wajib diisi.';
        }
        final int? angka = int.tryParse(nilai);
        if (angka == null || angka <= 0) {
          return 'Jumlah harus lebih dari 0.';
        }
        return null;
      },
    );

    // ---- Kolom alasan (+ pilihan cepat)
    final Widget kolomAlasan = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          controller: _kontrolAlasan,
          enabled: !sibuk,
          maxLength: _batasAlasan,
          maxLines: 3,
          minLines: 2,
          textInputAction: TextInputAction.newline,
          onChanged: (_) {
            vm.bersihkanError();
            setState(() {});
          },
          decoration: InputDecoration(
            labelText: 'Alasan *',
            hintText: 'Jelaskan penyebab perubahan stok...',
            alignLabelWithHint: true,
            errorText: vm.kesalahanUntuk('alasan'),
          ),
          validator: (teks) {
            final String nilai = (teks ?? '').trim();
            if (nilai.isEmpty) {
              return 'Alasan wajib diisi.';
            }
            if (nilai.length > _batasAlasan) {
              return 'Alasan maksimal $_batasAlasan karakter.';
            }
            return null;
          },
        ),
        const SizedBox(height: AppSpacing.s2),
        Wrap(
          spacing: AppSpacing.s2,
          runSpacing: AppSpacing.s2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Pilihan cepat:', style: Theme.of(context).textTheme.bodySmall),
            for (final String alasan in _alasanCepat)
              ChoiceChip(
                label: Text(alasan),
                selected: _kontrolAlasan.text.trim() == alasan,
                onSelected: sibuk
                    ? null
                    : (_) {
                        vm.bersihkanError();
                        setState(() => _kontrolAlasan.text = alasan);
                      },
              ),
          ],
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Baris 1 & 2: grid 2 kolom di layar lebar, 1 kolom di layar sempit.
        _DuaKolom(kiri: kolomObat, kanan: kolomArah),
        const SizedBox(height: AppSpacing.s4),
        _DuaKolom(
          kiri: kolomJumlah,
          kanan: _Ringkasan(
            namaObat: _namaObat(vm),
            jumlah: _jumlah,
            arah: _arah,
          ),
        ),
        const SizedBox(height: AppSpacing.s4),
        kolomAlasan,
        const SizedBox(height: AppSpacing.s6),
        const Divider(),
        const SizedBox(height: AppSpacing.s4),
        _BarisTombol(
          sibuk: sibuk,
          onBatal: _batal,
          onSimpan: _simpan,
        ),
      ],
    );
  }
}

// =============================================================================
// HEADER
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
          tooltip: 'Kembali',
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
                child: Text(
                  'Tambah Penyesuaian Stok',
                  style: tema.textTheme.headlineMedium,
                ),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Catat perubahan stok obat karena rusak, kedaluwarsa, atau '
                'hasil stok opname. Data yang tersimpan tidak dapat diubah.',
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
// GRID 2 KOLOM
// =============================================================================

/// Dua kolom sejajar 50% / 50% di layar lebar, ditumpuk di layar sempit.
class _DuaKolom extends StatelessWidget {
  final Widget kiri;
  final Widget kanan;

  const _DuaKolom({required this.kiri, required this.kanan});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < Breakpoints.md) {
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
            Expanded(child: kiri),
            const SizedBox(width: AppSpacing.s4),
            Expanded(child: kanan),
          ],
        );
      },
    );
  }
}

// =============================================================================
// KOLOM-KOLOM FORM
// =============================================================================

/// Dropdown obat yang bisa diketik untuk mencari (daftar obat bisa panjang).
class _PilihObat extends StatelessWidget {
  final List<ObatModel> daftar;
  final int? terpilih;
  final bool aktif;
  final String? pesanError;
  final ValueChanged<int?> onPilih;

  const _PilihObat({
    required this.daftar,
    required this.terpilih,
    required this.aktif,
    required this.pesanError,
    required this.onPilih,
  });

  @override
  Widget build(BuildContext context) {
    final List<DropdownMenuEntry<int>> pilihan = [];
    for (final ObatModel o in daftar) {
      pilihan.add(DropdownMenuEntry<int>(value: o.id, label: o.namaObat));
    }

    return DropdownMenu<int>(
      initialSelection: terpilih,
      enabled: aktif,
      enableFilter: true,
      requestFocusOnTap: true,
      expandedInsets: EdgeInsets.zero, // selebar kolomnya
      label: const Text('Obat *'),
      hintText: 'Ketik untuk mencari obat',
      leadingIcon: const Icon(Icons.medication_outlined),
      errorText: pesanError,
      dropdownMenuEntries: pilihan,
      onSelected: onPilih,
    );
  }
}

/// Pilihan Penambahan / Pengurangan. Memakai ikon + teks, bukan hanya warna.
class _PilihArah extends StatelessWidget {
  final _Arah arah;
  final bool aktif;
  final ValueChanged<_Arah> onUbah;

  const _PilihArah({
    required this.arah,
    required this.aktif,
    required this.onUbah,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Jenis perubahan *', style: tema.textTheme.labelLarge),
        const SizedBox(height: AppSpacing.s2),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<_Arah>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: _Arah.tambah,
                icon: Icon(Icons.add_circle_outline),
                label: Text('Penambahan'),
              ),
              ButtonSegment(
                value: _Arah.kurang,
                icon: Icon(Icons.remove_circle_outline),
                label: Text('Pengurangan'),
              ),
            ],
            selected: {arah},
            onSelectionChanged: aktif ? (pilihan) => onUbah(pilihan.first) : null,
          ),
        ),
      ],
    );
  }
}

/// Pratinjau hasil: membantu pengguna memastikan arah dan jumlahnya benar
/// sebelum menyimpan (pencegahan salah input).
class _Ringkasan extends StatelessWidget {
  final String? namaObat;
  final int? jumlah;
  final _Arah arah;

  const _Ringkasan({
    required this.namaObat,
    required this.jumlah,
    required this.arah,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool lengkap = namaObat != null && jumlah != null && jumlah! > 0;

    Color warna = AppColors.slate[500]!;
    Color warnaTeks = tema.colorScheme.onSurfaceVariant;
    IconData ikon = Icons.info_outline;
    String teks = 'Pilih obat dan isi jumlah untuk melihat ringkasan.';

    if (lengkap) {
      if (arah == _Arah.tambah) {
        warna = AppColors.success;
        warnaTeks = _hijauTeks;
        ikon = Icons.arrow_upward;
        teks = 'Stok $namaObat akan bertambah $jumlah.';
      } else {
        warna = AppColors.danger;
        warnaTeks = _merahTeks;
        ikon = Icons.arrow_downward;
        teks = 'Stok $namaObat akan berkurang $jumlah.';
      }
    }

    return Semantics(
      liveRegion: true, // pembaca layar membacakan perubahan ringkasan
      label: 'Ringkasan: $teks',
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.all(AppSpacing.s3),
        decoration: BoxDecoration(
          color: warna.withValues(alpha: 0.10),
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: warna.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Icon(ikon, size: 20, color: warnaTeks),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Text(
                teks,
                style: tema.textTheme.bodyMedium?.copyWith(
                  color: warnaTeks,
                  fontWeight: lengkap ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// KEADAAN MEMUAT / GAGAL (untuk daftar obat)
// =============================================================================

class _PenampungMemuat extends StatelessWidget {
  final String label;

  const _PenampungMemuat({required this.label});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s3),
      decoration: BoxDecoration(
        color: tema.colorScheme.surfaceContainerLow,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: AppSpacing.s3),
          Text(label, style: tema.textTheme.bodyMedium),
        ],
      ),
    );
  }
}

class _PesanGagalMuat extends StatelessWidget {
  final String pesan;
  final VoidCallback onUlangi;

  const _PesanGagalMuat({required this.pesan, required this.onUlangi});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s3),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.08),
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: _merahTeks),
          const SizedBox(width: AppSpacing.s3),
          Expanded(child: Text(pesan, style: tema.textTheme.bodyMedium)),
          TextButton(onPressed: onUlangi, child: const Text('Coba Lagi')),
        ],
      ),
    );
  }
}

// =============================================================================
// TOMBOL SIMPAN / BATAL
// =============================================================================

class _BarisTombol extends StatelessWidget {
  final bool sibuk;
  final VoidCallback onBatal;
  final VoidCallback onSimpan;

  const _BarisTombol({
    required this.sibuk,
    required this.onBatal,
    required this.onSimpan,
  });

  @override
  Widget build(BuildContext context) {
    final Widget batal = OutlinedButton(
      onPressed: sibuk ? null : onBatal,
      child: const Text('Batal'),
    );

    final Widget simpan = FilledButton.icon(
      onPressed: sibuk ? null : onSimpan,
      icon: sibuk
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : const Icon(Icons.save_outlined),
      label: Text(sibuk ? 'Menyimpan...' : 'Simpan'),
    );

    // Layar lebar: rata kanan. Layar sempit: tombol penuh, Simpan di atas.
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < Breakpoints.sm) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              simpan,
              const SizedBox(height: AppSpacing.s2),
              batal,
            ],
          );
        }
        return Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            batal,
            const SizedBox(width: AppSpacing.s3),
            simpan,
          ],
        );
      },
    );
  }
}