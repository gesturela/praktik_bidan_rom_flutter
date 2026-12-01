import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/kunjungan_layanan_model.dart';
import '../../../models/kunjungan_model.dart';
import '../../../models/pasien_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/kunjungan_view_model.dart';

// =============================================================================
// HALAMAN DETAIL KUNJUNGAN (ADMIN) - READ ONLY
// =============================================================================
//
// Mengikuti CRUD_DESIGN.md bagian 4.B (Halaman Detail):
//   - Header ringkasan 100% lebar (nomor antrian, pasien, status, tombol aksi)
//   - Grid informasi 2 kolom (layar lebar) / 1 kolom (layar sempit)
//   - State: memuat (skeleton), tidak ditemukan (404), error + coba lagi
//
// Admin hanya boleh MELIHAT kunjungan, jadi tidak ada tombol edit / hapus.
//
// ---------------------------------------------------------------------------
// PEMASANGAN DI app_router.dart
// ---------------------------------------------------------------------------
//   GoRoute(
//     path: AppRoutes.adminKunjunganShow,
//     builder: (context, state) =>
//         AdminKunjunganShow(id: state.pathParameters['id']!),
//   ),
//
// ---------------------------------------------------------------------------
// KONTRAK KunjunganViewModel (tambahan di luar yang dipakai index.dart)
// ---------------------------------------------------------------------------
//   KunjunganModel? get detail;               // null selama belum / gagal dimuat
//   PasienModel? get pasien;                  // data pasien dari kunjungan ini
//   List<KunjunganLayananModel> get layanan;  // layanan yang dicatat di kunjungan
//   String namaPasien(KunjunganModel k);
//   String namaPendaftar(KunjunganModel k);   // pengguna yang mendaftarkan
//   String namaLayanan(KunjunganLayananModel l);
//   Future<bool> muatDetail(String id);       // kosongkan detail dulu, lalu muat
//   (dari BaseViewModel) sedangMemuat, adaError, pesanError, error
//
// Field model yang dibaca ada di _Detail.dari di bawah (satu tempat saja).
// =============================================================================

/// Pintu masuk halaman. [id] = id kunjungan dari path /admin/kunjungan/:id.
class AdminKunjunganShow extends StatelessWidget {
  final String id;

  const AdminKunjunganShow({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<KunjunganViewModel>(
      create: (_) => KunjunganViewModel(),
      child: _IsiHalaman(id: id),
    );
  }
}

// =============================================================================
// DATA TAMPILAN
// =============================================================================

const List<String> _namaBulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

DateTime? _keTanggal(dynamic nilai) {
  DateTime? hasil;
  if (nilai is DateTime) {
    hasil = nilai;
  } else if (nilai is String && nilai.isNotEmpty) {
    hasil = DateTime.tryParse(nilai);
  }
  if (hasil != null && hasil.isUtc) {
    return hasil.toLocal();
  }
  return hasil;
}

/// 5 Nov 2026
String _formatTanggal(dynamic nilai) {
  final DateTime? d = _keTanggal(nilai);
  if (d == null) {
    return '-';
  }
  return '${d.day} ${_namaBulan[d.month - 1]} ${d.year}';
}

/// 09:05  ('-' jika kosong)
String _formatJam(dynamic nilai) {
  final DateTime? d = _keTanggal(nilai);
  if (d == null) {
    return '-';
  }
  final String jam = d.hour.toString().padLeft(2, '0');
  final String menit = d.minute.toString().padLeft(2, '0');
  return '$jam:$menit';
}

/// "28 tahun" dari tanggal lahir ('-' jika tidak valid).
String _umur(dynamic tanggalLahir) {
  final DateTime? lahir = _keTanggal(tanggalLahir);
  if (lahir == null) {
    return '-';
  }
  final DateTime kini = DateTime.now();
  int tahun = kini.year - lahir.year;
  final bool belumUlangTahun =
      kini.month < lahir.month || (kini.month == lahir.month && kini.day < lahir.day);
  if (belumUlangTahun) {
    tahun = tahun - 1;
  }
  return tahun < 0 ? '-' : '$tahun tahun';
}

/// 150000 -> "Rp 150.000"
String _rupiah(num nilai) {
  final String angka = nilai.round().abs().toString();
  final StringBuffer hasil = StringBuffer();
  for (int i = 0; i < angka.length; i++) {
    if (i > 0 && (angka.length - i) % 3 == 0) {
      hasil.write('.');
    }
    hasil.write(angka[i]);
  }
  return '${nilai < 0 ? '-' : ''}Rp $hasil';
}

/// Teks kosong / null -> '-'
String _atauStrip(Object? nilai) {
  final String teks = nilai?.toString().trim() ?? '';
  return teks.isEmpty ? '-' : teks;
}

class _ItemLayanan {
  final String nama;
  final num harga;
  const _ItemLayanan(this.nama, this.harga);
}

/// Seluruh data yang ditampilkan halaman ini (sudah berupa teks / angka).
/// Jika nama field model berbeda, ubah HANYA di factory ini.
class _Detail {
  final String id;
  final String noAntrian;
  final String status; // huruf kecil
  final String tanggal;
  final String jamDipanggil;
  final String jamSelesai;
  final String pendaftar;
  final String kehamilan;

  final String idPasien;
  final String namaPasien;
  final String umur;
  final String tanggalLahir;
  final String noHp;
  final String alamat;

  final String kontakNama;
  final String kontakHubungan;
  final String kontakHp;

  final List<_ItemLayanan> layanan;

  const _Detail({
    required this.id,
    required this.noAntrian,
    required this.status,
    required this.tanggal,
    required this.jamDipanggil,
    required this.jamSelesai,
    required this.pendaftar,
    required this.kehamilan,
    required this.idPasien,
    required this.namaPasien,
    required this.umur,
    required this.tanggalLahir,
    required this.noHp,
    required this.alamat,
    required this.kontakNama,
    required this.kontakHubungan,
    required this.kontakHp,
    required this.layanan,
  });

  num get totalLayanan {
    num total = 0;
    for (final item in layanan) {
      total = total + item.harga;
    }
    return total;
  }

  factory _Detail.dari(KunjunganViewModel vm, KunjunganModel k) {
    final PasienModel? p = vm.pasien;

    final List<_ItemLayanan> layanan = [];
    for (final l in vm.layanan) {
      layanan.add(_ItemLayanan(
        _atauStrip(vm.namaLayanan(l)),
        num.tryParse(l.harga.toString()) ?? 0,
      ));
    }

    final String namaPasien = vm.namaPasien(k);

    return _Detail(
      id: k.id.toString(),
      noAntrian: k.noAntrian.toString(),
      // Jika status berupa enum ("Status.selesai"), ambil bagian akhirnya.
      status: k.status.toString().split('.').last.toLowerCase(),
      tanggal: _formatTanggal(k.tanggal),
      jamDipanggil: _formatJam(k.waktuDipanggil),
      jamSelesai: _formatJam(k.waktuSelesai),
      pendaftar: _atauStrip(vm.namaPendaftar(k)),
      kehamilan: k.kehamilanId == null ? 'Tidak terkait kehamilan' : 'Kehamilan #${k.kehamilanId}',
      idPasien: k.pasienId.toString(),
      namaPasien: namaPasien.isEmpty ? 'Pasien #${k.pasienId}' : namaPasien,
      umur: p == null ? '-' : _umur(p.tanggalLahir),
      tanggalLahir: p == null ? '-' : _formatTanggal(p.tanggalLahir),
      noHp: p == null ? '-' : _atauStrip(p.noHpPribadi),
      alamat: p == null ? '-' : _atauStrip(p.alamat),
      kontakNama: p == null ? '-' : _atauStrip(p.namaKontakDarurat),
      kontakHubungan: p == null ? '-' : _atauStrip(p.hubunganKontakDarurat),
      kontakHp: p == null ? '-' : _atauStrip(p.noHpKontakDarurat),
      layanan: layanan,
    );
  }
}

/// Warna + ikon + teks per status (tidak hanya warna: ramah buta warna).
class _GayaStatus {
  final String label;
  final IconData ikon;
  final Color latar;
  final Color teks;

  const _GayaStatus(this.label, this.ikon, this.latar, this.teks);

  static _GayaStatus dari(String status) {
    switch (status) {
      case 'menunggu':
        return const _GayaStatus('Menunggu', Icons.hourglass_empty,
            Color(0xFFFEF3C7), Color(0xFF92400E));
      case 'dipanggil':
        return const _GayaStatus('Dipanggil', Icons.campaign_outlined,
            Color(0xFFE0F2FE), Color(0xFF0369A1));
      case 'diperiksa':
        return const _GayaStatus('Diperiksa', Icons.medical_services_outlined,
            Color(0xFFEDE9FE), Color(0xFF6D28D9));
      case 'selesai':
        return const _GayaStatus('Selesai', Icons.check_circle_outline,
            Color(0xFFD1FAE5), Color(0xFF047857));
      case 'batal':
        return const _GayaStatus('Batal', Icons.cancel_outlined,
            Color(0xFFFEE2E2), Color(0xFFB91C1C));
      default:
        return _GayaStatus(status.isEmpty ? '-' : status, Icons.help_outline,
            const Color(0xFFF1F5F9), const Color(0xFF334155));
    }
  }
}

// =============================================================================
// ISI HALAMAN
// =============================================================================

class _IsiHalaman extends StatefulWidget {
  final String id;
  const _IsiHalaman({required this.id});

  @override
  State<_IsiHalaman> createState() => _IsiHalamanState();
}

class _IsiHalamanState extends State<_IsiHalaman> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _muat();
      }
    });
  }

  @override
  void didUpdateWidget(covariant _IsiHalaman lama) {
    super.didUpdateWidget(lama);
    if (lama.id != widget.id) {
      _muat();
    }
  }

  Future<void> _muat() async {
    await context.read<KunjunganViewModel>().muatDetail(widget.id);
  }

  void _kembali() {
    context.go(AppRoutes.adminKunjungan);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<KunjunganViewModel>();
    final KunjunganModel? k = vm.detail;

    Widget isi;
    if (k != null) {
      isi = _IsiDetail(
        data: _Detail.dari(vm, k),
        onKembali: _kembali,
        onMuatUlang: _muat,
        sedangMemuat: vm.sedangMemuat,
      );
    } else if (vm.adaError) {
      final bool tidakAda = vm.error?.tidakDitemukan ?? false;
      isi = _KeadaanGagal(
        ikon: tidakAda ? Icons.search_off_outlined : Icons.error_outline,
        judul: tidakAda ? 'Kunjungan tidak ditemukan' : 'Data gagal dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        onKembali: _kembali,
        onCobaLagi: tidakAda ? null : _muat,
      );
    } else {
      isi = const _KerangkaDetail();
    }

    return SingleChildScrollView(
      child: AppContainer(child: isi),
    );
  }
}

// =============================================================================
// DETAIL
// =============================================================================

class _IsiDetail extends StatelessWidget {
  final _Detail data;
  final VoidCallback onKembali;
  final VoidCallback onMuatUlang;
  final bool sedangMemuat;

  const _IsiDetail({
    required this.data,
    required this.onKembali,
    required this.onMuatUlang,
    required this.sedangMemuat,
  });

  @override
  Widget build(BuildContext context) {
    final Widget kartuInfo = _Kartu(
      judul: 'Informasi Kunjungan',
      ikon: Icons.event_note_outlined,
      anak: Column(
        children: [
          _BarisInfo('No. Antrian', data.noAntrian),
          _BarisInfo('Tanggal', data.tanggal),
          _BarisInfo('Status', '', widget: _LencanaStatus(status: data.status)),
          _BarisInfo('Didaftarkan oleh', data.pendaftar),
          _BarisInfo('Kehamilan', data.kehamilan, terakhir: true),
        ],
      ),
    );

    final Widget kartuPasien = _Kartu(
      judul: 'Data Pasien',
      ikon: Icons.person_outline,
      anak: Column(
        children: [
          _BarisInfo('Nama', data.namaPasien),
          _BarisInfo('Umur', data.umur),
          _BarisInfo('Tanggal lahir', data.tanggalLahir),
          _BarisInfo('No. HP', data.noHp),
          _BarisInfo('Alamat', data.alamat, terakhir: true),
        ],
      ),
    );

    final Widget kartuAlur = _Kartu(
      judul: 'Alur Waktu',
      ikon: Icons.timeline_outlined,
      anak: _AlurWaktu(data: data),
    );

    final Widget kartuKontak = _Kartu(
      judul: 'Kontak Darurat',
      ikon: Icons.contact_phone_outlined,
      anak: Column(
        children: [
          _BarisInfo('Nama', data.kontakNama),
          _BarisInfo('Hubungan', data.kontakHubungan),
          _BarisInfo('No. HP', data.kontakHp, terakhir: true),
        ],
      ),
    );

    final Widget kartuLayanan = _KartuLayanan(
      item: data.layanan,
      total: data.totalLayanan,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: onKembali,
            icon: const Icon(Icons.arrow_back, size: 20),
            label: const Text('Kembali ke daftar kunjungan'),
          ),
        ),
        const SizedBox(height: AppSpacing.s2),
        _HeaderRingkasan(
          data: data,
          sedangMemuat: sedangMemuat,
          onMuatUlang: onMuatUlang,
        ),
        const SizedBox(height: AppSpacing.s6),
        LayoutBuilder(
          builder: (context, c) {
            // Layar lebar: 2 kolom sama lebar. Layar sempit: 1 kolom.
            if (c.maxWidth >= 900) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        kartuInfo,
                        const SizedBox(height: AppSpacing.s4),
                        kartuPasien,
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s4),
                  Expanded(
                    child: Column(
                      children: [
                        kartuAlur,
                        const SizedBox(height: AppSpacing.s4),
                        kartuKontak,
                      ],
                    ),
                  ),
                ],
              );
            }
            return Column(
              children: [
                kartuInfo,
                const SizedBox(height: AppSpacing.s4),
                kartuPasien,
                const SizedBox(height: AppSpacing.s4),
                kartuAlur,
                const SizedBox(height: AppSpacing.s4),
                kartuKontak,
              ],
            );
          },
        ),
        const SizedBox(height: AppSpacing.s4),
        kartuLayanan,
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Header ringkasan (100% lebar)
// ---------------------------------------------------------------------------

class _HeaderRingkasan extends StatelessWidget {
  final _Detail data;
  final bool sedangMemuat;
  final VoidCallback onMuatUlang;

  const _HeaderRingkasan({
    required this.data,
    required this.sedangMemuat,
    required this.onMuatUlang,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final skema = tema.colorScheme;

    final Widget lencanaAntrian = Container(
      constraints: const BoxConstraints(minWidth: 64),
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s3),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: skema.primaryContainer,
        borderRadius: AppRadius.xlAll,
      ),
      child: Semantics(
        label: 'Nomor antrian ${data.noAntrian}',
        excludeSemantics: true,
        child: Text(
          data.noAntrian,
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: skema.onPrimaryContainer,
          ),
        ),
      ),
    );

    final Widget identitas = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            data.namaPasien,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.isMobile
                ? tema.textTheme.titleLarge
                : tema.textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Kunjungan ${data.tanggal}  |  ID pasien ${data.idPasien}',
          style: tema.textTheme.bodyMedium?.copyWith(color: skema.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacing.s2),
        _LencanaStatus(status: data.status),
      ],
    );

    final Widget aksi = Wrap(
      spacing: AppSpacing.s2,
      runSpacing: AppSpacing.s2,
      children: [
        OutlinedButton.icon(
          onPressed: () =>
              context.go(AppRoutes.toAdminPasienShow(data.idPasien)),
          icon: const Icon(Icons.person_outline, size: 20),
          label: const Text('Data Pasien'),
        ),
        OutlinedButton.icon(
          onPressed: () => context
              .go(AppRoutes.toAdminRiwayatPasien(pasienId: data.idPasien)),
          icon: const Icon(Icons.history, size: 20),
          label: const Text('Riwayat Pasien'),
        ),
        OutlinedButton.icon(
          onPressed: sedangMemuat ? null : onMuatUlang,
          icon: const Icon(Icons.refresh, size: 20),
          label: const Text('Muat Ulang'),
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s4),
      decoration: BoxDecoration(
        color: skema.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: skema.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          if (c.maxWidth >= 720) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                lencanaAntrian,
                const SizedBox(width: AppSpacing.s4),
                Expanded(child: identitas),
                const SizedBox(width: AppSpacing.s4),
                Flexible(child: aksi),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  lencanaAntrian,
                  const SizedBox(width: AppSpacing.s3),
                  Expanded(child: identitas),
                ],
              ),
              const SizedBox(height: AppSpacing.s4),
              aksi,
            ],
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Kartu pembungkus + baris info
// ---------------------------------------------------------------------------

class _Kartu extends StatelessWidget {
  final String judul;
  final IconData ikon;
  final Widget anak;

  const _Kartu({required this.judul, required this.ikon, required this.anak});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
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
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s4,
              vertical: AppSpacing.s3,
            ),
            child: Row(
              children: [
                Icon(ikon, size: 20, color: tema.colorScheme.primary),
                const SizedBox(width: AppSpacing.s2),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(judul, style: tema.textTheme.titleMedium),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4),
            child: anak,
          ),
        ],
      ),
    );
  }
}

/// Satu pasangan label : nilai. Label di kiri (layar lebar) atau di atas
/// nilai (layar sempit). Isi [widget] dipakai bila nilainya bukan teks biasa.
class _BarisInfo extends StatelessWidget {
  final String label;
  final String nilai;
  final Widget? widget;
  final bool terakhir;

  const _BarisInfo(this.label, this.nilai, {this.widget, this.terakhir = false});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget labelTeks = Text(label, style: tema.textTheme.bodySmall);
    final Widget nilaiTeks = widget ??
        SelectableText(
          nilai,
          style: tema.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
        );

    return Semantics(
      container: true,
      label: widget == null ? '$label: $nilai' : label,
      child: Container(
        decoration: BoxDecoration(
          border: terakhir
              ? null
              : Border(bottom: BorderSide(color: tema.colorScheme.outlineVariant)),
        ),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.s3),
        child: LayoutBuilder(
          builder: (context, c) {
            if (c.maxWidth >= 360) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 140, child: labelTeks),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: nilaiTeks,
                    ),
                  ),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                labelTeks,
                const SizedBox(height: 2),
                nilaiTeks,
              ],
            );
          },
        ),
      ),
    );
  }
}

class _LencanaStatus extends StatelessWidget {
  final String status;
  const _LencanaStatus({required this.status});

  @override
  Widget build(BuildContext context) {
    final gaya = _GayaStatus.dari(status);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s2 + 2,
        vertical: AppSpacing.s1,
      ),
      decoration: ShapeDecoration(color: gaya.latar, shape: const StadiumBorder()),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(gaya.ikon, size: 14, color: gaya.teks),
          const SizedBox(width: AppSpacing.s1),
          Text(
            gaya.label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: gaya.teks,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Alur waktu: didaftarkan -> dipanggil -> selesai / dibatalkan
// Langkah yang sudah terjadi ditandai ikon centang (bukan hanya warna).
// ---------------------------------------------------------------------------

class _AlurWaktu extends StatelessWidget {
  final _Detail data;
  const _AlurWaktu({required this.data});

  @override
  Widget build(BuildContext context) {
    final bool batal = data.status == 'batal';
    final bool dipanggil = data.jamDipanggil != '-';
    final bool selesai = data.jamSelesai != '-';

    final List<_LangkahAlur> langkah = [
      _LangkahAlur(
        judul: 'Didaftarkan',
        keterangan: data.tanggal,
        ikon: Icons.check_circle,
        sudah: true,
      ),
      _LangkahAlur(
        judul: 'Dipanggil',
        keterangan: dipanggil ? 'Pukul ${data.jamDipanggil}' : 'Belum dipanggil',
        ikon: dipanggil ? Icons.check_circle : Icons.radio_button_unchecked,
        sudah: dipanggil,
      ),
      if (batal)
        const _LangkahAlur(
          judul: 'Dibatalkan',
          keterangan: 'Kunjungan ini dibatalkan',
          ikon: Icons.cancel,
          sudah: true,
          peringatan: true,
        )
      else
        _LangkahAlur(
          judul: 'Selesai',
          keterangan: selesai ? 'Pukul ${data.jamSelesai}' : 'Belum selesai',
          ikon: selesai ? Icons.check_circle : Icons.radio_button_unchecked,
          sudah: selesai,
        ),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s4),
      child: Column(
        children: [
          for (int i = 0; i < langkah.length; i++)
            _BarisAlur(langkah: langkah[i], terakhir: i == langkah.length - 1),
        ],
      ),
    );
  }
}

class _LangkahAlur {
  final String judul;
  final String keterangan;
  final IconData ikon;
  final bool sudah;
  final bool peringatan;

  const _LangkahAlur({
    required this.judul,
    required this.keterangan,
    required this.ikon,
    required this.sudah,
    this.peringatan = false,
  });
}

class _BarisAlur extends StatelessWidget {
  final _LangkahAlur langkah;
  final bool terakhir;

  const _BarisAlur({required this.langkah, required this.terakhir});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final skema = tema.colorScheme;

    final Color warnaIkon = langkah.peringatan
        ? skema.error
        : (langkah.sudah ? AppColors.success : skema.outline);

    return Semantics(
      container: true,
      label: '${langkah.judul}: ${langkah.keterangan}',
      excludeSemantics: true,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 24,
              child: Column(
                children: [
                  Icon(langkah.ikon, size: 22, color: warnaIkon),
                  if (!terakhir)
                    Expanded(
                      child: Container(width: 2, color: skema.outlineVariant),
                    ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: terakhir ? 0 : AppSpacing.s4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      langkah.judul,
                      style: tema.textTheme.titleSmall?.copyWith(
                        color: langkah.sudah ? null : skema.onSurfaceVariant,
                      ),
                    ),
                    Text(langkah.keterangan, style: tema.textTheme.bodySmall),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Layanan kunjungan (100% lebar) + total
// ---------------------------------------------------------------------------

class _KartuLayanan extends StatelessWidget {
  final List<_ItemLayanan> item;
  final num total;

  const _KartuLayanan({required this.item, required this.total});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    Widget isi;
    if (item.isEmpty) {
      isi = Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
        child: Center(
          child: Column(
            children: [
              Icon(Icons.medical_services_outlined,
                  size: 40, color: tema.colorScheme.onSurfaceVariant),
              const SizedBox(height: AppSpacing.s2),
              Text('Belum ada layanan yang dicatat',
                  style: tema.textTheme.bodyMedium),
            ],
          ),
        ),
      );
    } else {
      isi = Column(
        children: [
          for (final l in item)
            Container(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.s3),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: tema.colorScheme.outlineVariant),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(l.nama, style: tema.textTheme.bodyMedium),
                  ),
                  const SizedBox(width: AppSpacing.s4),
                  Text(
                    _rupiah(l.harga),
                    style: tema.textTheme.bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.s3),
            child: Row(
              children: [
                Expanded(
                  child: Text('Total layanan', style: tema.textTheme.titleSmall),
                ),
                Text(
                  _rupiah(total),
                  style: tema.textTheme.titleMedium
                      ?.copyWith(color: tema.colorScheme.primary),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return _Kartu(
      judul: 'Layanan pada Kunjungan Ini',
      ikon: Icons.medical_services_outlined,
      anak: isi,
    );
  }
}

// =============================================================================
// STATE: GAGAL / MEMUAT
// =============================================================================

class _KeadaanGagal extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final VoidCallback onKembali;
  final VoidCallback? onCobaLagi; // null = tidak perlu (mis. data memang tidak ada)

  const _KeadaanGagal({
    required this.ikon,
    required this.judul,
    required this.pesan,
    required this.onKembali,
    required this.onCobaLagi,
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
      child: Column(
        children: [
          Icon(ikon, size: 48, color: tema.colorScheme.onSurfaceVariant),
          const SizedBox(height: AppSpacing.s3),
          Text(judul, style: tema.textTheme.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: AppSpacing.s1),
          Text(
            pesan,
            style: tema.textTheme.bodyMedium
                ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.s4),
          Wrap(
            spacing: AppSpacing.s2,
            runSpacing: AppSpacing.s2,
            alignment: WrapAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: onKembali,
                icon: const Icon(Icons.arrow_back, size: 20),
                label: const Text('Kembali ke daftar'),
              ),
              if (onCobaLagi != null)
                FilledButton.icon(
                  onPressed: onCobaLagi,
                  icon: const Icon(Icons.refresh, size: 20),
                  label: const Text('Coba Lagi'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Skeleton loader: bentuknya meniru header ringkasan + grid kartu (100% lebar).
class _KerangkaDetail extends StatefulWidget {
  const _KerangkaDetail();

  @override
  State<_KerangkaDetail> createState() => _KerangkaDetailState();
}

class _KerangkaDetailState extends State<_KerangkaDetail>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Hormati pengaturan "kurangi animasi" milik pengguna.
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

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final Color warna = tema.colorScheme.surfaceContainerHighest;

    Widget kotak(double tinggi, {double? lebar}) {
      return Container(
        width: lebar,
        height: tinggi,
        decoration: BoxDecoration(color: warna, borderRadius: AppRadius.mdAll),
      );
    }

    Widget kartu(int baris) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.s4),
        decoration: BoxDecoration(
          color: tema.colorScheme.surface,
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: tema.colorScheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            kotak(18, lebar: 140),
            for (int i = 0; i < baris; i++) ...[
              const SizedBox(height: AppSpacing.s4),
              kotak(14),
            ],
          ],
        ),
      );
    }

    return Semantics(
      label: 'Memuat detail kunjungan',
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.45, end: 1).animate(_anim),
          child: LayoutBuilder(
            builder: (context, c) {
              final bool lebar = c.maxWidth >= 900;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  kartu(2),
                  const SizedBox(height: AppSpacing.s6),
                  if (lebar)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: kartu(5)),
                        const SizedBox(width: AppSpacing.s4),
                        Expanded(child: kartu(5)),
                      ],
                    )
                  else ...[
                    kartu(5),
                    const SizedBox(height: AppSpacing.s4),
                    kartu(5),
                  ],
                  const SizedBox(height: AppSpacing.s4),
                  kartu(3),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}