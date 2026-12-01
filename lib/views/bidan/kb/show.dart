import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/pelayanan_kb_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/bidan/kb_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// HALAMAN: DETAIL PELAYANAN KB (BIDAN)
// =============================================================================
//
// Route : AppRoutes.bidanKbShow -> /bidan/kb/detail?pemeriksaan_id=
// Pola  : mengikuti CRUD_DESIGN.md bagian "Halaman Detail": header ringkasan
//         full-width + grid informasi 2 kolom + state loading / error / 404.
// Aksi  : Ubah (-> halaman edit) dan Hapus (konfirmasi dulu, lalu kembali
//         ke daftar).
//
// KONTRAK dengan KbViewModel (view_models/bidan/kb_view_model.dart):
//   extends BaseViewModel
//   PelayananKbModel? detail                     // data KB yang ditampilkan
//   Future<void> muatDetail(String pemeriksaanId)
//       // pakai jalankan(); GET /bidan/kb/detail?pemeriksaan_id=...
//       // (BIASANYA sudah ada karena dipakai juga oleh halaman edit; bila
//       //  belum, edit.dart memakai muatUntukEdit() yang juga mengisi detail)
//   Future<bool> hapus(String pemeriksaanId)     // pakai kirim(); true = berhasil
//       // (sudah dipakai index.dart)
//   (dari BaseViewModel: sedangMemuat, sedangMenyimpan, adaError, error,
//    pesanError)
//
// Field model hanya dibaca di _DataKb.dari(). Jika nama field berbeda,
// ubah di sana saja.

class BidanKbShow extends StatelessWidget {
  /// Dari query ?pemeriksaan_id= (wajib; kosong -> tampil state gagal).
  final String pemeriksaanId;

  const BidanKbShow({super.key, required this.pemeriksaanId});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<KbViewModel>(
      create: (_) {
        final KbViewModel vm = KbViewModel();
        if (pemeriksaanId.isNotEmpty) {
          vm.muatDetail(pemeriksaanId);
        }
        return vm;
      },
      child: _IsiHalaman(pemeriksaanId: pemeriksaanId),
    );
  }
}

// =============================================================================
// ADAPTER MODEL -> DATA TAMPILAN
// =============================================================================

class _DataKb {
  final String pemeriksaanId;
  final String metodeId;
  final String? namaPasien;
  final String? namaMetode;
  final String? catatan;
  final double harga;

  const _DataKb({
    required this.pemeriksaanId,
    required this.metodeId,
    required this.harga,
    this.namaPasien,
    this.namaMetode,
    this.catatan,
  });

  // ---- SESUAIKAN DI SINI bila nama field model berbeda ----
  /// Model hanya berisi kolom tabel, jadi nama pasien & nama metode diambil
  /// dari kamus di view model (vm.namaPasienDari / vm.namaMetodeDari).
  factory _DataKb.dari(PelayananKbModel m, KbViewModel vm) {
    return _DataKb(
      pemeriksaanId: '${m.pemeriksaanId}',
      metodeId: '${m.metodeKbId}',
      harga: double.tryParse('${m.harga}') ?? 0,
      catatan: m.catatan,
      namaPasien: vm.namaPasienDari('${m.pemeriksaanId}'),
      namaMetode: vm.namaMetodeDari('${m.metodeKbId}'),
    );
  }

  /// Judul utama (identitas).
  String get judul => _isi(namaPasien) ?? 'Pemeriksaan #$pemeriksaanId';

  /// Nama pasien, atau strip bila tidak diketahui.
  String get pasien => _isi(namaPasien) ?? '-';

  /// Nama metode untuk badge.
  String get metode => _isi(namaMetode) ?? 'Metode #$metodeId';

  /// Catatan, atau null bila kosong.
  String? get catatanIsi => _isi(catatan);

  static String? _isi(String? teks) {
    if (teks == null || teks.trim().isEmpty) {
      return null;
    }
    return teks.trim();
  }
}

// =============================================================================
// FUNGSI BANTU TAMPILAN
// =============================================================================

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

/// Warna badge (latar pastel, teks gelap) dipilih dari nama metode, jadi
/// metode yang sama selalu berwarna sama.
(Color, Color) _warnaBadge(String nama) {
  const List<(Color, Color)> palet = [
    (Color(0xFFE0F2FE), Color(0xFF075985)), // sky
    (Color(0xFFD1FAE5), Color(0xFF065F46)), // emerald
    (Color(0xFFFEF3C7), Color(0xFF92400E)), // amber
    (Color(0xFFFCE7F3), Color(0xFF9D174D)), // pink
    (Color(0xFFEDE9FE), Color(0xFF5B21B6)), // violet
    (Color(0xFFCCFBF1), Color(0xFF115E59)), // teal
  ];
  int jumlah = 0;
  for (final int kode in nama.toLowerCase().codeUnits) {
    jumlah = jumlah + kode;
  }
  return palet[jumlah % palet.length];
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
  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  void _kembali() => context.go(AppRoutes.bidanKb);

  void _ubah() => context.go(AppRoutes.toBidanKbEdit(widget.pemeriksaanId));

  Future<void> _muatUlang() {
    return context.read<KbViewModel>().muatDetail(widget.pemeriksaanId);
  }

  Future<void> _hapus(_DataKb data) async {
    final KbViewModel vm = context.read<KbViewModel>();

    final bool yakin = await Notifier.konfirmasiHapus(context, nama: data.judul);
    if (!yakin || !mounted) {
      return;
    }

    final bool berhasil = await vm.hapus(widget.pemeriksaanId);
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Pelayanan KB berhasil dihapus.');
      context.go(AppRoutes.bidanKb);
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Data gagal dihapus.');
    }
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final KbViewModel vm = context.watch<KbViewModel>();
    final PelayananKbModel? model = vm.detail;
    final _DataKb? data = model == null ? null : _DataKb.dari(model, vm);

    // Tarik ke bawah untuk memuat ulang (berguna di layar sentuh).
    return RefreshIndicator(
      onRefresh: _muatUlang,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(
                onKembali: _kembali,
                aksi: data == null
                    ? null
                    : _TombolAksi(
                        menyimpan: vm.sedangMenyimpan,
                        onUbah: _ubah,
                        onHapus: () => _hapus(data),
                      ),
              ),
              const SizedBox(height: AppSpacing.s6),
              _buatKonten(vm, data),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buatKonten(KbViewModel vm, _DataKb? data) {
    // Alamat tanpa pemeriksaan_id -> tidak ada yang bisa ditampilkan.
    if (widget.pemeriksaanId.isEmpty) {
      return _KartuKosong(
        child: _StateGagal(
          judul: 'Data tidak ditemukan',
          pesan: 'Alamat halaman tidak lengkap. Buka kembali dari daftar KB.',
          teksTombol: 'Ke Daftar KB',
          ikonTombol: Icons.arrow_back,
          onTombol: _kembali,
        ),
      );
    }

    // Memuat pertama kali.
    if (data == null && !vm.adaError) {
      return const _KerangkaDetail();
    }

    // Gagal memuat.
    if (data == null) {
      if (vm.error?.tidakDitemukan ?? false) {
        return _KartuKosong(
          child: _StateGagal(
            judul: 'Data KB tidak ditemukan',
            pesan: 'Pelayanan KB untuk pemeriksaan ini tidak ada atau sudah dihapus.',
            teksTombol: 'Ke Daftar KB',
            ikonTombol: Icons.arrow_back,
            onTombol: _kembali,
          ),
        );
      }
      return _KartuKosong(
        child: _StateGagal(
          judul: 'Data tidak dapat dimuat',
          pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
          teksTombol: 'Coba Lagi',
          ikonTombol: Icons.refresh,
          onTombol: _muatUlang,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _KartuRingkasan(data: data),
        const SizedBox(height: AppSpacing.s4),
        _DuaKolom(
          kiri: _KartuRincian(data: data),
          kanan: _KartuCatatan(catatan: data.catatanIsi),
        ),
      ],
    );
  }
}

// =============================================================================
// KOMPONEN TAMPILAN
// =============================================================================

class _Header extends StatelessWidget {
  final VoidCallback onKembali;
  final Widget? aksi;

  const _Header({required this.onKembali, required this.aksi});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget judul = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton.outlined(
          tooltip: 'Kembali ke daftar KB',
          icon: const Icon(Icons.arrow_back),
          onPressed: onKembali,
        ),
        const SizedBox(width: AppSpacing.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Pelayanan KB / Detail', style: tema.textTheme.bodySmall),
              Semantics(
                header: true,
                child: Text('Detail Pelayanan KB',
                    style: tema.textTheme.headlineSmall),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Ringkasan metode keluarga berencana yang diberikan pada pemeriksaan ini.',
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );

    if (aksi == null) {
      return judul;
    }

    // Layar sempit: tombol aksi di bawah judul, selebar layar.
    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [judul, const SizedBox(height: AppSpacing.s4), aksi!],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: judul),
        const SizedBox(width: AppSpacing.s4),
        aksi!,
      ],
    );
  }
}

/// Tombol Ubah (utama) dan Hapus (berbahaya, bergaris tepi merah + ikon).
class _TombolAksi extends StatelessWidget {
  final bool menyimpan;
  final VoidCallback onUbah;
  final VoidCallback onHapus;

  const _TombolAksi({
    required this.menyimpan,
    required this.onUbah,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    final Widget hapus = OutlinedButton.icon(
      onPressed: menyimpan ? null : onHapus,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.danger,
        side: BorderSide(
          color: menyimpan ? Colors.transparent : AppColors.danger,
        ),
      ),
      icon: menyimpan
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.delete_outline, size: 20),
      label: Text(menyimpan ? 'Memproses...' : 'Hapus'),
    );

    final Widget ubah = FilledButton.icon(
      onPressed: menyimpan ? null : onUbah,
      icon: const Icon(Icons.edit_outlined, size: 20),
      label: const Text('Ubah'),
    );

    if (context.isMobile) {
      return Row(
        children: [
          Expanded(child: hapus),
          const SizedBox(width: AppSpacing.s3),
          Expanded(child: ubah),
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [hapus, const SizedBox(width: AppSpacing.s3), ubah],
    );
  }
}

/// Bingkai kartu putih full-width (sesuai CRUD_DESIGN.md).
class _Kartu extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const _Kartu({
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.s6),
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: padding,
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

class _KartuKosong extends StatelessWidget {
  final Widget child;

  const _KartuKosong({required this.child});

  @override
  Widget build(BuildContext context) => _Kartu(child: child);
}

/// Header ringkasan: avatar, nama pasien, badge metode, dan tarif.
class _KartuRingkasan extends StatelessWidget {
  final _DataKb data;

  const _KartuRingkasan({required this.data});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget identitas = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: tema.colorScheme.primaryContainer,
            borderRadius: AppRadius.xlAll,
          ),
          child: Icon(
            Icons.family_restroom_outlined,
            size: 28,
            color: tema.colorScheme.onPrimaryContainer,
          ),
        ),
        const SizedBox(width: AppSpacing.s4),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                data.judul,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: tema.textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Pemeriksaan #${data.pemeriksaanId}',
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.s2),
              _Lencana(teks: data.metode),
            ],
          ),
        ),
      ],
    );

    final Widget tarif = Semantics(
      label: 'Tarif ${_rupiah(data.harga)}',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment:
              context.isMobile ? CrossAxisAlignment.start : CrossAxisAlignment.end,
          children: [
            Text(
              'Tarif',
              style: tema.textTheme.bodySmall
                  ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpacing.s1),
            Text(
              data.harga == 0 ? 'Gratis' : _rupiah(data.harga),
              style: tema.textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );

    if (context.isMobile) {
      return _Kartu(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            identitas,
            const SizedBox(height: AppSpacing.s4),
            const Divider(height: 1),
            const SizedBox(height: AppSpacing.s4),
            tarif,
          ],
        ),
      );
    }

    return _Kartu(
      child: Row(
        children: [
          Expanded(child: identitas),
          const SizedBox(width: AppSpacing.s6),
          tarif,
        ],
      ),
    );
  }
}

/// Kartu "Rincian Pelayanan": daftar label - nilai.
class _KartuRincian extends StatelessWidget {
  final _DataKb data;

  const _KartuRincian({required this.data});

  @override
  Widget build(BuildContext context) {
    return _Kartu(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _JudulSeksi(Icons.assignment_outlined, 'Rincian Pelayanan'),
          const SizedBox(height: AppSpacing.s4),
          _BarisInfo(label: 'Pasien', nilai: Text(data.pasien)),
          _BarisInfo(
            label: 'No. Pemeriksaan',
            nilai: Text('#${data.pemeriksaanId}'),
          ),
          _BarisInfo(label: 'Metode KB', nilai: _Lencana(teks: data.metode)),
          _BarisInfo(
            label: 'Tarif',
            nilai: Text(data.harga == 0 ? 'Gratis' : _rupiah(data.harga)),
            terakhir: true,
          ),
        ],
      ),
    );
  }
}

/// Kartu "Catatan": teks catatan atau keterangan kosong.
class _KartuCatatan extends StatelessWidget {
  final String? catatan;

  const _KartuCatatan({required this.catatan});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return _Kartu(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _JudulSeksi(Icons.sticky_note_2_outlined, 'Catatan'),
          const SizedBox(height: AppSpacing.s4),
          if (catatan == null)
            Row(
              children: [
                Icon(Icons.notes_outlined,
                    size: 20, color: tema.colorScheme.onSurfaceVariant),
                const SizedBox(width: AppSpacing.s2),
                Expanded(
                  child: Text(
                    'Tidak ada catatan untuk pelayanan ini.',
                    style: tema.textTheme.bodyMedium
                        ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                  ),
                ),
              ],
            )
          else
            SelectableText(catatan!, style: tema.textTheme.bodyLarge),
        ],
      ),
    );
  }
}

class _JudulSeksi extends StatelessWidget {
  final IconData ikon;
  final String teks;

  const _JudulSeksi(this.ikon, this.teks);

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Row(
      children: [
        Icon(ikon, size: 22, color: tema.colorScheme.primary),
        const SizedBox(width: AppSpacing.s2),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(teks, style: tema.textTheme.titleMedium),
          ),
        ),
      ],
    );
  }
}

/// Satu baris label (kiri, redup) dan nilai (kanan) di dalam kartu rincian.
/// Di layar sempit label dan nilai bertumpuk agar nilai panjang tidak terpotong.
class _BarisInfo extends StatelessWidget {
  final String label;
  final Widget nilai;
  final bool terakhir;

  const _BarisInfo({
    required this.label,
    required this.nilai,
    this.terakhir = false,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget teksLabel = Text(
      label,
      style: tema.textTheme.bodyMedium
          ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
    );
    final Widget teksNilai = DefaultTextStyle.merge(
      style: tema.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
      child: nilai,
    );

    final Widget isi = context.isMobile
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              teksLabel,
              const SizedBox(height: AppSpacing.s1),
              teksNilai,
            ],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(width: 140, child: teksLabel),
              Expanded(child: Align(alignment: Alignment.centerLeft, child: teksNilai)),
            ],
          );

    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.s3),
        decoration: BoxDecoration(
          border: terakhir
              ? null
              : Border(
                  bottom: BorderSide(color: tema.colorScheme.outlineVariant),
                ),
        ),
        child: isi,
      ),
    );
  }
}

/// Badge metode: latar pastel + teks gelap + ikon (tidak hanya warna).
class _Lencana extends StatelessWidget {
  final String teks;

  const _Lencana({required this.teks});

  @override
  Widget build(BuildContext context) {
    final (Color latar, Color huruf) = _warnaBadge(teks);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s3,
        vertical: AppSpacing.s1,
      ),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.verified_outlined, size: 14, color: huruf),
          const SizedBox(width: AppSpacing.s1),
          Flexible(
            child: Text(
              teks,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: huruf,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dua kolom sejajar di layar lebar, bertumpuk di layar sempit.
/// Selalu mengisi 100% lebar.
class _DuaKolom extends StatelessWidget {
  final Widget kiri;
  final Widget kanan;

  const _DuaKolom({required this.kiri, required this.kanan});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, ukuran) {
        if (ukuran.maxWidth < 720) {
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

/// Skeleton loader berbentuk halaman detail (ringkasan + 2 kartu) yang berdenyut.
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
  )..repeat(reverse: true);

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color warna = Theme.of(context).colorScheme.surfaceContainerHighest;

    Widget kotak(double tinggi, {double? lebar}) => Container(
          height: tinggi,
          width: lebar,
          decoration: BoxDecoration(color: warna, borderRadius: AppRadius.lgAll),
        );

    Widget garis() => Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.s2),
          child: kotak(20),
        );

    final Widget ringkasan = _Kartu(
      child: Row(
        children: [
          kotak(56, lebar: 56),
          const SizedBox(width: AppSpacing.s4),
          Expanded(
            child: Column(
              children: [
                kotak(22),
                const SizedBox(height: AppSpacing.s2),
                kotak(16),
              ],
            ),
          ),
        ],
      ),
    );

    final Widget kartuDaftar = _Kartu(
      child: Column(
        children: [kotak(24), const SizedBox(height: AppSpacing.s4), garis(), garis(), garis(), garis()],
      ),
    );

    final Widget kartuCatatan = _Kartu(
      child: Column(
        children: [kotak(24), const SizedBox(height: AppSpacing.s4), kotak(72)],
      ),
    );

    return Semantics(
      label: 'Memuat detail pelayanan KB',
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.45, end: 1).animate(_anim),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ringkasan,
              const SizedBox(height: AppSpacing.s4),
              _DuaKolom(kiri: kartuDaftar, kanan: kartuCatatan),
            ],
          ),
        ),
      ),
    );
  }
}