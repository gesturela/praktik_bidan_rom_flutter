import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/pasien_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman registrasi pasien baru (Admin).  Rute: AppRoutes.adminPasienCreate
///
/// Mengikuti CRUD_DESIGN.md (bagian 4A, form create/edit):
///   - Kartu form selebar 100% area kerja
///   - Grid 2 kolom di layar lebar, 1 kolom di layar sempit
///   - Tombol Batal / Simpan di kanan bawah kartu (bertumpuk di layar sempit)
///
/// Kontrak yang dibutuhkan dari [PasienViewModel] (extends BaseViewModel):
///   Future<bool> simpan(Map<String, dynamic> data)   // true = berhasil (kirim())
///   bool sedangMenyimpan, bool sibuk, ApiException? error, String? pesanError
///
/// Kunci data yang dikirim (sesuai kolom tabel `pasien` / validasi server):
///   nama, tanggal_lahir (yyyy-MM-dd), alamat, no_hp_pribadi,
///   nama_kontak_darurat, hubungan_kontak_darurat, no_hp_kontak_darurat
///
/// Kesalahan validasi server (422) ditampilkan tepat di bawah kolom terkait.
class AdminPasienCreate extends StatelessWidget {
  const AdminPasienCreate({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PasienViewModel>(
      create: (_) => PasienViewModel(),
      child: const _FormPasien(),
    );
  }
}

// =============================================================================
// KONSTANTA & FUNGSI BANTU
// =============================================================================

const List<String> _namaBulan = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

/// Pilihan cepat untuk hubungan kontak darurat (isian tetap boleh bebas).
const List<String> _pilihanHubungan = [
  'Suami',
  'Ibu',
  'Ayah',
  'Orang tua',
  'Kakak',
  'Adik',
];

/// Urutan kolom (juga urutan fokus saat ada kesalahan).
const List<String> _urutanKolom = [
  'nama',
  'tanggal_lahir',
  'alamat',
  'no_hp_pribadi',
  'nama_kontak_darurat',
  'hubungan_kontak_darurat',
  'no_hp_kontak_darurat',
];

/// 12 Maret 1995
String _teksTanggal(DateTime t) {
  return '${t.day} ${_namaBulan[t.month - 1]} ${t.year}';
}

/// 1995-03-12 (format yang diterima API)
String _tanggalApi(DateTime t) {
  final String b = t.month.toString().padLeft(2, '0');
  final String h = t.day.toString().padLeft(2, '0');
  return '${t.year}-$b-$h';
}

/// Satu elemen grid: [penuh] = true membuatnya selebar satu baris penuh.
class _Sel {
  final Widget isi;
  final bool penuh;

  const _Sel(this.isi, {this.penuh = false});
}

// =============================================================================
// HALAMAN FORM
// =============================================================================

class _FormPasien extends StatefulWidget {
  const _FormPasien();

  @override
  State<_FormPasien> createState() => _FormPasienState();
}

class _FormPasienState extends State<_FormPasien> {
  final GlobalKey<FormState> _kunciForm = GlobalKey<FormState>();

  final TextEditingController _nama = TextEditingController();
  final TextEditingController _tanggalTeks = TextEditingController();
  final TextEditingController _alamat = TextEditingController();
  final TextEditingController _hp = TextEditingController();
  final TextEditingController _kontakNama = TextEditingController();
  final TextEditingController _hubungan = TextEditingController();
  final TextEditingController _kontakHp = TextEditingController();

  DateTime? _tanggalLahir;

  /// Kunci & fokus per kolom (untuk melompat ke kolom pertama yang salah).
  final Map<String, GlobalKey<FormFieldState<String>>> _kunci = {
    for (final String k in _urutanKolom) k: GlobalKey<FormFieldState<String>>(),
  };
  final Map<String, FocusNode> _fokus = {
    for (final String k in _urutanKolom) k: FocusNode(),
  };

  /// Kesalahan dari server (422), per kolom. Dihapus saat kolom diubah.
  final Map<String, String> _galatServer = {};

  /// true setelah berhasil disimpan, agar tidak muncul konfirmasi keluar.
  bool _selesai = false;

  @override
  void dispose() {
    for (final c in [_nama, _tanggalTeks, _alamat, _hp, _kontakNama, _hubungan, _kontakHp]) {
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
        _tanggalLahir != null ||
        _alamat.text.trim().isNotEmpty ||
        _hp.text.trim().isNotEmpty ||
        _kontakNama.text.trim().isNotEmpty ||
        _hubungan.text.trim().isNotEmpty ||
        _kontakHp.text.trim().isNotEmpty;
  }

  // ---------------------------------------------------------------------------
  // VALIDASI
  // ---------------------------------------------------------------------------

  /// Kesalahan lokal didahulukan; bila lolos, tampilkan kesalahan server.
  String? _gabung(String kolom, String? lokal) {
    return lokal ?? _galatServer[kolom];
  }

  String? _wajib(String? nilai, String nama, {int? maks}) {
    final String teks = (nilai ?? '').trim();
    if (teks.isEmpty) {
      return '$nama wajib diisi.';
    }
    if (maks != null && teks.length > maks) {
      return '$nama maksimal $maks karakter.';
    }
    return null;
  }

  String? _validasiHp(String? nilai, String nama) {
    final String teks = (nilai ?? '').trim();
    if (teks.isEmpty) {
      return '$nama wajib diisi.';
    }
    final int jumlahAngka = teks.replaceAll(RegExp(r'[^0-9]'), '').length;
    if (jumlahAngka < 8 || jumlahAngka > 15) {
      return '$nama harus 8–15 angka. Contoh: 081234567890';
    }
    return null;
  }

  void _saatBerubah(String kolom) {
    _galatServer.remove(kolom);
    context.read<PasienViewModel>().bersihkanError();
    setState(() {}); // memperbarui status "belum disimpan"
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _pilihTanggal() async {
    final DateTime sekarang = DateTime.now();
    final DateTime? hasil = await showDatePicker(
      context: context,
      initialDate: _tanggalLahir ?? DateTime(sekarang.year - 25, 1, 1),
      firstDate: DateTime(1900),
      lastDate: sekarang,
      helpText: 'Pilih tanggal lahir',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );

    if (hasil == null || !mounted) {
      return;
    }
    setState(() {
      _tanggalLahir = hasil;
      _tanggalTeks.text = _teksTanggal(hasil);
      _galatServer.remove('tanggal_lahir');
    });
    _kunci['tanggal_lahir']!.currentState?.validate();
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
    final PasienViewModel vm = context.read<PasienViewModel>();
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
    final bool berhasil = await vm.simpan({
      'nama': nama,
      'tanggal_lahir': _tanggalApi(_tanggalLahir!),
      'alamat': _alamat.text.trim(),
      'no_hp_pribadi': _hp.text.trim(),
      'nama_kontak_darurat': _kontakNama.text.trim(),
      'hubungan_kontak_darurat': _hubungan.text.trim(),
      'no_hp_kontak_darurat': _kontakHp.text.trim(),
    });
    if (!mounted) {
      return;
    }

    if (berhasil) {
      _selesai = true;
      Notifier.sukses(context, 'Pasien "$nama" berhasil diregistrasi.');
      context.go(AppRoutes.adminPasien);
      return;
    }

    // Gagal: 422 -> tandai kolom terkait; selain itu -> toast error.
    final error = vm.error;
    if (error != null && error.validasiGagal) {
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
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Gagal menyimpan data pasien.');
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
    context.go(AppRoutes.adminPasien);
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
    TextInputType jenis = TextInputType.text,
    TextCapitalization huruf = TextCapitalization.none,
    List<TextInputFormatter>? format,
    Iterable<String>? autofill,
    int baris = 1,
    bool terakhir = false,
    bool hanyaBaca = false,
    VoidCallback? saatTap,
    Widget? akhiran,
  }) {
    final bool sibuk = context.watch<PasienViewModel>().sibuk;

    return TextFormField(
      key: _kunci[kolom],
      controller: kontrol,
      focusNode: _fokus[kolom],
      enabled: !sibuk,
      readOnly: hanyaBaca,
      onTap: saatTap,
      keyboardType: baris > 1 ? TextInputType.multiline : jenis,
      textCapitalization: huruf,
      textInputAction: terakhir
          ? TextInputAction.done
          : (baris > 1 ? TextInputAction.newline : TextInputAction.next),
      minLines: baris,
      maxLines: baris,
      inputFormatters: format,
      autofillHints: autofill,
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
    final PasienViewModel vm = context.watch<PasienViewModel>();
    final bool sempit = context.isMobile;
    final TextStyle? gayaPetunjuk = tema.textTheme.bodySmall;

    final List<TextInputFormatter> formatHp = [
      FilteringTextInputFormatter.allow(RegExp(r'[0-9+\-\s]')),
      LengthLimitingTextInputFormatter(20),
    ];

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
                    tooltip: 'Kembali ke daftar pasien',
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
                            'Registrasi Pasien',
                            style: tema.textTheme.headlineSmall,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s1),
                        Text(
                          'Isi data pasien baru dan kontak darurat. '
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
                        // ===== Bagian 1: Data pribadi
                        const _JudulBagian(
                          ikon: Icons.person_outline,
                          judul: 'Data Pasien',
                          keterangan: 'Identitas dasar pasien.',
                        ),
                        const SizedBox(height: AppSpacing.s4),
                        _GridForm(
                          sel: [
                            _Sel(_isian(
                              kolom: 'nama',
                              kontrol: _nama,
                              label: 'Nama Lengkap *',
                              petunjuk: 'Contoh: Siti Aminah',
                              ikon: Icons.badge_outlined,
                              huruf: TextCapitalization.words,
                              autofill: const [AutofillHints.name],
                              format: [LengthLimitingTextInputFormatter(100)],
                              validasi: (v) => _wajib(v, 'Nama', maks: 100),
                            )),
                            _Sel(_isian(
                              kolom: 'tanggal_lahir',
                              kontrol: _tanggalTeks,
                              label: 'Tanggal Lahir *',
                              petunjuk: 'Pilih tanggal',
                              ikon: Icons.cake_outlined,
                              hanyaBaca: true,
                              saatTap: _pilihTanggal,
                              akhiran: IconButton(
                                tooltip: 'Buka kalender',
                                icon: const Icon(Icons.calendar_month_outlined),
                                onPressed: vm.sibuk ? null : _pilihTanggal,
                              ),
                              validasi: (_) => _tanggalLahir == null
                                  ? 'Tanggal lahir wajib diisi.'
                                  : null,
                            )),
                            _Sel(
                              _isian(
                                kolom: 'alamat',
                                kontrol: _alamat,
                                label: 'Alamat *',
                                petunjuk: 'Jalan, RT/RW, kelurahan, kecamatan',
                                ikon: Icons.location_on_outlined,
                                baris: 3,
                                huruf: TextCapitalization.sentences,
                                autofill: const [AutofillHints.fullStreetAddress],
                                validasi: (v) => _wajib(v, 'Alamat'),
                              ),
                              penuh: true,
                            ),
                            _Sel(_isian(
                              kolom: 'no_hp_pribadi',
                              kontrol: _hp,
                              label: 'No. HP Pasien *',
                              petunjuk: '081234567890',
                              bantuan: 'Hanya angka, boleh diawali +.',
                              ikon: Icons.phone_outlined,
                              jenis: TextInputType.phone,
                              format: formatHp,
                              autofill: const [AutofillHints.telephoneNumber],
                              validasi: (v) => _validasiHp(v, 'No. HP'),
                            )),
                          ],
                        ),

                        const SizedBox(height: AppSpacing.s6),
                        const Divider(),
                        const SizedBox(height: AppSpacing.s6),

                        // ===== Bagian 2: Kontak darurat
                        const _JudulBagian(
                          ikon: Icons.contact_emergency_outlined,
                          judul: 'Kontak Darurat',
                          keterangan: 'Orang yang dapat dihubungi bila terjadi keadaan darurat.',
                        ),
                        const SizedBox(height: AppSpacing.s4),
                        _GridForm(
                          sel: [
                            _Sel(_isian(
                              kolom: 'nama_kontak_darurat',
                              kontrol: _kontakNama,
                              label: 'Nama Kontak Darurat *',
                              petunjuk: 'Contoh: Budi Santoso',
                              ikon: Icons.person_outline,
                              huruf: TextCapitalization.words,
                              format: [LengthLimitingTextInputFormatter(100)],
                              validasi: (v) => _wajib(v, 'Nama kontak', maks: 100),
                            )),
                            _Sel(Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _isian(
                                  kolom: 'hubungan_kontak_darurat',
                                  kontrol: _hubungan,
                                  label: 'Hubungan dengan Pasien *',
                                  petunjuk: 'Contoh: Suami',
                                  ikon: Icons.family_restroom_outlined,
                                  huruf: TextCapitalization.sentences,
                                  format: [LengthLimitingTextInputFormatter(50)],
                                  validasi: (v) => _wajib(v, 'Hubungan', maks: 50),
                                ),
                                const SizedBox(height: AppSpacing.s2),
                                Text('Pilihan cepat:', style: gayaPetunjuk),
                                const SizedBox(height: AppSpacing.s1),
                                Wrap(
                                  spacing: AppSpacing.s2,
                                  children: [
                                    for (final String p in _pilihanHubungan)
                                      ChoiceChip(
                                        label: Text(p),
                                        selected: _hubungan.text.trim() == p,
                                        onSelected: vm.sibuk
                                            ? null
                                            : (_) {
                                                _hubungan.text = p;
                                                _saatBerubah('hubungan_kontak_darurat');
                                                _kunci['hubungan_kontak_darurat']!
                                                    .currentState
                                                    ?.validate();
                                              },
                                      ),
                                  ],
                                ),
                              ],
                            )),
                            _Sel(_isian(
                              kolom: 'no_hp_kontak_darurat',
                              kontrol: _kontakHp,
                              label: 'No. HP Kontak Darurat *',
                              petunjuk: '081234567890',
                              bantuan: 'Hanya angka, boleh diawali +.',
                              ikon: Icons.phone_in_talk_outlined,
                              jenis: TextInputType.phone,
                              format: formatHp,
                              terakhir: true,
                              validasi: (v) => _validasiHp(v, 'No. HP kontak'),
                            )),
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
      label: Text(menyimpan ? 'Menyimpan...' : 'Simpan Pasien'),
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