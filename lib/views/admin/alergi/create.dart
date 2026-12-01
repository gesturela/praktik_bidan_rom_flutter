import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/pasien_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/alergi_pasien_view_model.dart';
import '../../../view_models/admin/pasien_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman tambah alergi pasien (Admin).  Rute: AppRoutes.adminAlergiCreate
///
///   /admin/alergi/create                -> pasien dipilih di form
///   /admin/alergi/create?pasien_id=5    -> pasien 5 sudah terisi
///
/// Mengikuti CRUD_DESIGN.md (bagian 4A, form create/edit):
///   - Kartu form selebar 100% area kerja
///   - Grid 2 kolom di layar lebar, 1 kolom di layar sempit
///   - Tombol Batal / Simpan di kanan bawah kartu (bertumpuk di layar sempit)
///
/// Kontrak yang dibutuhkan dari [AlergiPasienViewModel] (extends BaseViewModel):
///   Future<bool> simpan(Map<String, dynamic> data)   // true = berhasil (kirim())
///   bool sedangMenyimpan, bool sibuk, ApiException? error, String? pesanError
///
/// Kunci data yang dikirim (sesuai kolom tabel `alergi_pasien` / validasi server):
///   pasien_id (int), nama_alergi, keterangan (boleh kosong -> null)
///
/// Kontrak yang dibutuhkan dari [PasienViewModel] (sudah ada):
///   daftar, muat(cari:), muatDetail(id), pasien, sedangMemuat, adaError, pesanError
///
/// Kesalahan validasi server (422) ditampilkan tepat di bawah kolom terkait.
/// Alergi ganda (pasien + nama sama) ditolak server (409 / 422) dan ditampilkan
/// di kolom Nama Alergi.
class AdminAlergiCreate extends StatelessWidget {
  final String? pasienId; // dari ?pasien_id=

  const AdminAlergiCreate({super.key, this.pasienId});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AlergiPasienViewModel>(
          create: (_) => AlergiPasienViewModel(),
        ),
        // Hanya untuk mengambil nama pasien bila pasien_id dikirim lewat query.
        ChangeNotifierProvider<PasienViewModel>(
          create: (_) => PasienViewModel(),
        ),
      ],
      child: _FormAlergi(pasienId: pasienId),
    );
  }
}

// =============================================================================
// KONSTANTA & FUNGSI BANTU
// =============================================================================

/// Jeda pencarian pasien setelah pengguna berhenti mengetik.
const Duration _jedaCari = Duration(milliseconds: 400);

/// Pilihan cepat nama alergi (isian tetap boleh bebas).
const List<String> _pilihanAlergi = [
  'Penisilin',
  'Amoksisilin',
  'Sulfa',
  'Telur',
  'Susu sapi',
  'Udang / seafood',
  'Kacang',
  'Debu',
];

/// Urutan kolom (juga urutan fokus saat ada kesalahan).
const List<String> _urutanKolom = [
  'pasien_id',
  'nama_alergi',
  'keterangan',
];

/// Satu elemen grid: [penuh] = true membuatnya selebar satu baris penuh.
class _Sel {
  final Widget isi;
  final bool penuh;

  const _Sel(this.isi, {this.penuh = false});
}

// =============================================================================
// HALAMAN FORM
// =============================================================================

class _FormAlergi extends StatefulWidget {
  final String? pasienId;

  const _FormAlergi({required this.pasienId});

  @override
  State<_FormAlergi> createState() => _FormAlergiState();
}

class _FormAlergiState extends State<_FormAlergi> {
  final GlobalKey<FormState> _kunciForm = GlobalKey<FormState>();

  final TextEditingController _pasienTeks = TextEditingController();
  final TextEditingController _nama = TextEditingController();
  final TextEditingController _keterangan = TextEditingController();

  /// Pasien terpilih (id sebagai teks) dan pasien awal dari query.
  String? _pasienId;
  String? _pasienAwal;

  /// Kunci & fokus per kolom (untuk melompat ke kolom pertama yang salah).
  final Map<String, GlobalKey<FormFieldState<String>>> _kunci = {
    for (final String k in _urutanKolom) k: GlobalKey<FormFieldState<String>>(),
  };
  final Map<String, FocusNode> _fokus = {
    for (final String k in _urutanKolom) k: FocusNode(),
  };

  /// Kesalahan dari server (422 / 409), per kolom. Dihapus saat kolom diubah.
  final Map<String, String> _galatServer = {};

  /// true setelah berhasil disimpan, agar tidak muncul konfirmasi keluar.
  bool _selesai = false;

  @override
  void initState() {
    super.initState();

    final String awal = (widget.pasienId ?? '').trim();
    if (awal.isNotEmpty) {
      _pasienId = awal;
      _pasienAwal = awal;
      _pasienTeks.text = 'ID $awal'; // diganti nama setelah dimuat
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _muatNamaPasien();
      }
    });
  }

  @override
  void dispose() {
    for (final c in [_pasienTeks, _nama, _keterangan]) {
      c.dispose();
    }
    for (final f in _fokus.values) {
      f.dispose();
    }
    super.dispose();
  }

  /// Ada isian yang belum disimpan?
  bool get _kotor {
    return _nama.text.trim().isNotEmpty ||
        _keterangan.text.trim().isNotEmpty ||
        _pasienId != _pasienAwal;
  }

  // ---------------------------------------------------------------------------
  // DATA
  // ---------------------------------------------------------------------------

  /// Mengganti "ID 5" menjadi nama pasien (bila pasien dari query).
  Future<void> _muatNamaPasien() async {
    final String? id = _pasienId;
    if (id == null) {
      return;
    }
    final PasienViewModel pvm = context.read<PasienViewModel>();
    await pvm.muatDetail(id);
    if (!mounted || _pasienId != id) {
      return;
    }
    final PasienModel? p = pvm.pasien;
    if (p != null) {
      setState(() => _pasienTeks.text = '${p.nama} (ID ${p.id})');
    }
  }

  // ---------------------------------------------------------------------------
  // VALIDASI
  // ---------------------------------------------------------------------------

  /// Kesalahan lokal didahulukan; bila lolos, tampilkan kesalahan server.
  String? _gabung(String kolom, String? lokal) {
    return lokal ?? _galatServer[kolom];
  }

  String? _validasiNama(String? nilai) {
    final String teks = (nilai ?? '').trim();
    if (teks.isEmpty) {
      return 'Nama alergi wajib diisi.';
    }
    if (teks.length > 100) {
      return 'Nama alergi maksimal 100 karakter.';
    }
    return null;
  }

  void _saatBerubah(String kolom) {
    _galatServer.remove(kolom);
    context.read<AlergiPasienViewModel>().bersihkanError();
    setState(() {}); // memperbarui status "belum disimpan"
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _pilihPasien() async {
    final PasienModel? p = await showDialog<PasienModel>(
      context: context,
      builder: (_) => ChangeNotifierProvider<PasienViewModel>(
        create: (_) => PasienViewModel(),
        child: const _DialogPilihPasien(),
      ),
    );

    if (p == null || !mounted) {
      return;
    }
    setState(() {
      _pasienId = p.id.toString();
      _pasienTeks.text = '${p.nama} (ID ${p.id})';
      _galatServer.remove('pasien_id');
    });
    _kunci['pasien_id']!.currentState?.validate();
  }

  /// Fokus ke kolom pertama yang berisi kesalahan.
  void _fokusKeKolomSalah() {
    for (final String k in _urutanKolom) {
      final GlobalKey<FormFieldState<String>> kunci = _kunci[k]!;
      if (kunci.currentState?.hasError == true) {
        _fokus[k]!.requestFocus();
        final BuildContext? ctx = kunci.currentContext;
        if (ctx != null) {
          Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 250),
            alignment: 0.2,
          );
        }
        return;
      }
    }
  }

  Future<void> _simpan() async {
    final AlergiPasienViewModel vm = context.read<AlergiPasienViewModel>();
    if (vm.sibuk) {
      return;
    }
    FocusScope.of(context).unfocus();

    final bool valid = _kunciForm.currentState?.validate() ?? false;
    if (!valid) {
      Notifier.peringatan(context, 'Periksa kembali isian yang ditandai merah.');
      _fokusKeKolomSalah();
      return;
    }

    final String nama = _nama.text.trim();
    final String keterangan = _keterangan.text.trim();
    final String pasienId = _pasienId!;

    final bool berhasil = await vm.simpan({
      'pasien_id': int.tryParse(pasienId) ?? pasienId,
      'nama_alergi': nama,
      'keterangan': keterangan.isEmpty ? null : keterangan,
    });
    if (!mounted) {
      return;
    }

    if (berhasil) {
      _selesai = true;
      Notifier.sukses(context, 'Alergi "$nama" berhasil ditambahkan.');
      context.go(AppRoutes.toAdminAlergi(pasienId: pasienId));
      return;
    }

    final error = vm.error;
    if (error != null && error.validasiGagal) {
      // 422 -> tandai kolom terkait.
      setState(() {
        _galatServer.clear();
        error.kesalahanField.forEach((kolom, daftar) {
          if (daftar.isNotEmpty) {
            _galatServer[kolom] = daftar.first;
          }
        });
      });
      _kunciForm.currentState?.validate();
      Notifier.peringatan(context, 'Data belum diterima. Periksa kolom yang ditandai.');
      _fokusKeKolomSalah();
    } else if (error != null && error.konflik) {
      // 409 -> alergi yang sama sudah tercatat untuk pasien ini.
      setState(() {
        _galatServer['nama_alergi'] =
            'Alergi ini sudah tercatat untuk pasien tersebut.';
      });
      _kunciForm.currentState?.validate();
      Notifier.peringatan(context, vm.pesanError ?? 'Alergi ini sudah tercatat.');
      _fokusKeKolomSalah();
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Gagal menyimpan data alergi.');
    }
  }

  /// Kembali ke daftar. Jika ada isian, minta konfirmasi dulu.
  Future<void> _keluar() async {
    if (_kotor && !_selesai) {
      final bool yakin = await Notifier.konfirmasi(
        context,
        judul: 'Batalkan pengisian?',
        pesan: 'Data yang sudah diisi belum disimpan dan akan hilang.',
        teksYa: 'Keluar',
        teksTidak: 'Lanjut Mengisi',
        warnaYa: AppColors.danger,
      );
      if (!yakin || !mounted) {
        return;
      }
    }
    context.go(AppRoutes.toAdminAlergi(pasienId: _pasienAwal));
  }

  // ---------------------------------------------------------------------------
  // KOMPONEN KOLOM
  // ---------------------------------------------------------------------------

  Widget _isian({
    required String kolom,
    required TextEditingController kontrol,
    required String label,
    required String? Function(String?) validasi,
    IconData? ikon,
    String? petunjuk,
    String? bantuan,
    TextCapitalization huruf = TextCapitalization.none,
    List<TextInputFormatter>? format,
    int baris = 1,
    bool terakhir = false,
    bool hanyaBaca = false,
    VoidCallback? saatTap,
    Widget? akhiran,
  }) {
    final bool sibuk = context.watch<AlergiPasienViewModel>().sibuk;

    return TextFormField(
      key: _kunci[kolom],
      controller: kontrol,
      focusNode: _fokus[kolom],
      enabled: !sibuk,
      readOnly: hanyaBaca,
      onTap: saatTap,
      keyboardType: baris > 1 ? TextInputType.multiline : TextInputType.text,
      textCapitalization: huruf,
      textInputAction: terakhir
          ? TextInputAction.done
          : (baris > 1 ? TextInputAction.newline : TextInputAction.next),
      minLines: baris,
      maxLines: baris,
      inputFormatters: format,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: (v) => _gabung(kolom, validasi(v)),
      onChanged: (_) => _saatBerubah(kolom),
      onFieldSubmitted: terakhir ? (_) => _simpan() : null,
      decoration: InputDecoration(
        labelText: label,
        hintText: petunjuk,
        helperText: bantuan,
        helperMaxLines: 2,
        prefixIcon: ikon == null ? null : Icon(ikon),
        suffixIcon: akhiran,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final AlergiPasienViewModel vm = context.watch<AlergiPasienViewModel>();
    final bool sempit = context.isMobile;
    final TextStyle? gayaPetunjuk = tema.textTheme.bodySmall;

    return PopScope(
      // Tombol kembali sistem: tahan dulu bila ada isian yang belum disimpan.
      canPop: !_kotor || _selesai,
      onPopInvokedWithResult: (sudahKembali, _) {
        if (!sudahKembali) {
          _keluar();
        }
      },
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ---- Header
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconButton(
                    tooltip: 'Kembali ke daftar alergi',
                    icon: const Icon(Icons.arrow_back),
                    onPressed: vm.sibuk ? null : _keluar,
                  ),
                  const SizedBox(width: AppSpacing.s2),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            'Tambah Alergi Pasien',
                            style: tema.textTheme.headlineSmall,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s1),
                        Text(
                          'Catat alergi pasien agar pemberian obat dan tindakan tetap aman. '
                          'Kolom bertanda * wajib diisi.',
                          style: tema.textTheme.bodyMedium?.copyWith(
                            color: tema.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s6),

              // ---- Kartu form (full width)
              Container(
                padding: EdgeInsets.all(sempit ? AppSpacing.s4 : AppSpacing.s6),
                decoration: BoxDecoration(
                  color: tema.colorScheme.surface,
                  borderRadius: AppRadius.xlAll,
                  border: Border.all(color: tema.colorScheme.outlineVariant),
                ),
                child: Form(
                  key: _kunciForm,
                  child: FocusTraversalGroup(
                    policy: OrderedTraversalPolicy(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _JudulBagian(
                          ikon: Icons.report_problem_outlined,
                          judul: 'Catatan Alergi',
                          keterangan: 'Pasien, jenis alergi, dan reaksi yang pernah muncul.',
                        ),
                        const SizedBox(height: AppSpacing.s4),
                        _GridForm(
                          sel: [
                            // Pasien: dipilih dari daftar (bukan diketik bebas)
                            _Sel(_isian(
                              kolom: 'pasien_id',
                              kontrol: _pasienTeks,
                              label: 'Pasien *',
                              petunjuk: 'Pilih pasien',
                              bantuan: 'Ketuk untuk mencari pasien berdasarkan nama atau No. HP.',
                              ikon: Icons.person_search_outlined,
                              hanyaBaca: true,
                              saatTap: _pilihPasien,
                              akhiran: IconButton(
                                tooltip: 'Cari pasien',
                                icon: const Icon(Icons.search),
                                onPressed: vm.sibuk ? null : _pilihPasien,
                              ),
                              validasi: (_) => _pasienId == null
                                  ? 'Pasien wajib dipilih.'
                                  : null,
                            )),

                            // Nama alergi + pilihan cepat
                            _Sel(Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _isian(
                                  kolom: 'nama_alergi',
                                  kontrol: _nama,
                                  label: 'Nama Alergi *',
                                  petunjuk: 'Contoh: Penisilin',
                                  ikon: Icons.warning_amber_rounded,
                                  huruf: TextCapitalization.sentences,
                                  format: [LengthLimitingTextInputFormatter(100)],
                                  validasi: _validasiNama,
                                ),
                                const SizedBox(height: AppSpacing.s2),
                                Text('Pilihan cepat:', style: gayaPetunjuk),
                                const SizedBox(height: AppSpacing.s1),
                                Wrap(
                                  spacing: AppSpacing.s2,
                                  children: [
                                    for (final String p in _pilihanAlergi)
                                      ChoiceChip(
                                        label: Text(p),
                                        selected: _nama.text.trim() == p,
                                        onSelected: vm.sibuk
                                            ? null
                                            : (_) {
                                                _nama.text = p;
                                                _saatBerubah('nama_alergi');
                                                _kunci['nama_alergi']!
                                                    .currentState
                                                    ?.validate();
                                              },
                                      ),
                                  ],
                                ),
                              ],
                            )),

                            // Keterangan (opsional)
                            _Sel(
                              _isian(
                                kolom: 'keterangan',
                                kontrol: _keterangan,
                                label: 'Keterangan',
                                petunjuk: 'Reaksi yang muncul, tingkat keparahan, kapan terjadi...',
                                bantuan: 'Opsional.',
                                ikon: Icons.notes_outlined,
                                baris: 3,
                                huruf: TextCapitalization.sentences,
                                terakhir: true,
                                validasi: (_) => null,
                              ),
                              penuh: true,
                            ),
                          ],
                        ),

                        const SizedBox(height: AppSpacing.s6),
                        const Divider(),
                        const SizedBox(height: AppSpacing.s4),

                        // ===== Tombol aksi
                        _BarisTombol(
                          menyimpan: vm.sedangMenyimpan,
                          sibuk: vm.sibuk,
                          saatBatal: _keluar,
                          saatSimpan: _simpan,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// DIALOG PILIH PASIEN
// =============================================================================

/// Dialog pencarian pasien. Menutup dengan [PasienModel] terpilih,
/// atau null bila dibatalkan.
class _DialogPilihPasien extends StatefulWidget {
  const _DialogPilihPasien();

  @override
  State<_DialogPilihPasien> createState() => _DialogPilihPasienState();
}

class _DialogPilihPasienState extends State<_DialogPilihPasien> {
  final TextEditingController _kontrol = TextEditingController();
  Timer? _jeda;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _cari('');
      }
    });
  }

  @override
  void dispose() {
    _jeda?.cancel();
    _kontrol.dispose();
    super.dispose();
  }

  Future<void> _cari(String teks) {
    final String kata = teks.trim();
    return context.read<PasienViewModel>().muat(
          halaman: 1,
          cari: kata.isEmpty ? null : kata,
        );
  }

  void _saatMengetik(String teks) {
    setState(() {});
    _jeda?.cancel();
    _jeda = Timer(_jedaCari, () => _cari(teks));
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final PasienViewModel vm = context.watch<PasienViewModel>();

    Widget isi;
    if (vm.sedangMemuat && vm.daftar.isEmpty) {
      isi = const Center(child: CircularProgressIndicator());
    } else if (vm.adaError && vm.daftar.isEmpty) {
      isi = _PesanTengah(
        ikon: Icons.cloud_off_outlined,
        teks: vm.pesanError ?? 'Data gagal dimuat.',
      );
    } else if (vm.daftar.isEmpty) {
      isi = const _PesanTengah(
        ikon: Icons.search_off_outlined,
        teks: 'Pasien tidak ditemukan.',
      );
    } else {
      isi = ListView.separated(
        itemCount: vm.daftar.length,
        separatorBuilder: (_, _) => const Divider(),
        itemBuilder: (context, i) {
          final PasienModel p = vm.daftar[i];
          return ListTile(
            leading: ExcludeSemantics(
              child: CircleAvatar(
                backgroundColor: tema.colorScheme.primaryContainer,
                foregroundColor: tema.colorScheme.onPrimaryContainer,
                child: const Icon(Icons.person_outline),
              ),
            ),
            title: Text(p.nama, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(
              '${p.noHpPribadi} · ID ${p.id}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            minTileHeight: 56,
            onTap: () => Navigator.of(context).pop(p),
          );
        },
      );
    }

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480, maxHeight: 560),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text('Pilih Pasien', style: tema.textTheme.titleMedium),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s2),
              TextField(
                controller: _kontrol,
                autofocus: true,
                onChanged: _saatMengetik,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Cari nama atau No. HP pasien...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _kontrol.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Hapus pencarian',
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _kontrol.clear();
                            setState(() {});
                            _cari('');
                          },
                        ),
                ),
              ),
              const SizedBox(height: AppSpacing.s3),
              Expanded(child: isi),
            ],
          ),
        ),
      ),
    );
  }
}

class _PesanTengah extends StatelessWidget {
  final IconData ikon;
  final String teks;

  const _PesanTengah({required this.ikon, required this.teks});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      liveRegion: true,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(ikon, size: 40, color: tema.colorScheme.onSurfaceVariant),
            const SizedBox(height: AppSpacing.s2),
            Text(teks, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// KOMPONEN TAMPILAN
// =============================================================================

class _JudulBagian extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String keterangan;

  const _JudulBagian({
    required this.ikon,
    required this.judul,
    required this.keterangan,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: tema.colorScheme.primaryContainer,
            borderRadius: AppRadius.lgAll,
          ),
          child: Icon(ikon, color: tema.colorScheme.onPrimaryContainer),
        ),
        const SizedBox(width: AppSpacing.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(judul, style: tema.textTheme.titleMedium),
              ),
              Text(keterangan, style: tema.textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}

/// Grid form: 2 kolom bila lebar >= 640, selain itu 1 kolom.
/// Selalu mengisi 100% lebar kartu.
class _GridForm extends StatelessWidget {
  final List<_Sel> sel;

  const _GridForm({required this.sel});

  @override
  Widget build(BuildContext context) {
    const double jarak = AppSpacing.s4;

    return LayoutBuilder(
      builder: (context, c) {
        final int kolom = c.maxWidth >= 640 ? 2 : 1;
        final double lebarSatu = (c.maxWidth - jarak * (kolom - 1)) / kolom;

        return Wrap(
          spacing: jarak,
          runSpacing: jarak,
          children: [
            for (final _Sel s in sel)
              SizedBox(
                width: s.penuh ? c.maxWidth : lebarSatu,
                child: s.isi,
              ),
          ],
        );
      },
    );
  }
}

class _BarisTombol extends StatelessWidget {
  final bool menyimpan;
  final bool sibuk;
  final VoidCallback saatBatal;
  final VoidCallback saatSimpan;

  const _BarisTombol({
    required this.menyimpan,
    required this.sibuk,
    required this.saatBatal,
    required this.saatSimpan,
  });

  @override
  Widget build(BuildContext context) {
    final skema = Theme.of(context).colorScheme;

    final Widget batal = OutlinedButton(
      onPressed: sibuk ? null : saatBatal,
      child: const Text('Batal'),
    );

    // Saat menyimpan: tombol dikunci + spinner agar tidak terkirim dua kali.
    final Widget simpan = FilledButton.icon(
      onPressed: sibuk ? null : saatSimpan,
      icon: menyimpan
          ? SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: skema.onPrimary,
              ),
            )
          : const Icon(Icons.save_outlined),
      label: Text(menyimpan ? 'Menyimpan...' : 'Simpan Alergi'),
    );

    return LayoutBuilder(
      builder: (context, c) {
        // Layar sempit: bertumpuk, Simpan di atas, selebar penuh.
        if (c.maxWidth < 480) {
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