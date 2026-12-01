import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/staf/transaksi_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// KONTRAK DENGAN VIEW MODEL
// =============================================================================
//
// Transaksi dibuat dari sebuah TAGIHAN (= kunjungan yang belum dibayar).
// Server yang menyusun rincian & menghitung total (detail_transaksi disalin
// dari layanan / resep / imunisasi / KB kunjungan), sedangkan kasir hanya
// memilih tagihan, metode bayar, dan catatan.
//
// StafTransaksiViewModel (extends BaseViewModel) diasumsikan punya:
//
//   List<Map<String, dynamic>> tagihan
//       Daftar tagihan yang menunggu pembayaran (GET /tagihan). Tagihan tidak
//       punya model di tree_file.md, jadi dibaca sebagai JSON mentah dengan
//       bentuk:
//         { "id": 12, "no_antrian": 5, "tanggal": "2026-12-02",
//           "nama_pasien": "Siti", "total": 150000,
//           "rincian": [ { "nama_item": "Pemeriksaan Umum", "jumlah": 1,
//                          "harga_satuan": 50000, "subtotal": 50000 } ] }
//
//   Future<bool> muatTagihan()            // pakai jalankan()
//   Future<bool> simpan(Map<String, dynamic> data)   // pakai kirim()
//       data: { kunjungan_id, metode_bayar, catatan? }
//       (dicatat_oleh diambil server dari token; total dihitung server)
//
// Error validasi 422 ditampilkan di kolom terkait lewat
// vm.kesalahanUntuk('kunjungan_id' | 'metode_bayar' | 'catatan').
//
// Bila nama kunci / method berbeda, ubah di bagian bertanda [SESUAIKAN].
// =============================================================================

/// Form pencatatan pembayaran (peran Staf). Route: AppRoutes.stafTransaksiCreate.
///
/// [kunjunganId] (opsional, dari ?kunjungan_id=) memilih tagihan otomatis,
/// misalnya saat staf menekan "Bayar" dari halaman tagihan.
class StafTransaksiCreate extends StatelessWidget {
  final String? kunjunganId;

  const StafTransaksiCreate({super.key, this.kunjunganId});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<StafTransaksiViewModel>( // [SESUAIKAN]
      create: (_) => StafTransaksiViewModel(),
      child: _HalamanForm(kunjunganId: kunjunganId),
    );
  }
}

// =============================================================================
// DATA TAMPILAN (dibaca dari JSON tagihan di satu tempat saja)
// =============================================================================

class _Rincian {
  final String nama;
  final int jumlah;
  final double harga;
  final double subtotal;

  const _Rincian(this.nama, this.jumlah, this.harga, this.subtotal);
}

class _Tagihan {
  final String id;
  final String noAntrian;
  final String pasien;
  final String tanggal;
  final double total;
  final List<_Rincian> rincian;

  const _Tagihan({
    required this.id,
    required this.noAntrian,
    required this.pasien,
    required this.tanggal,
    required this.total,
    required this.rincian,
  });

  /// Judul satu baris untuk dropdown.
  String get judul => 'Antrian $noAntrian · $pasien';

  // [SESUAIKAN] nama kunci JSON di sini bila API Anda berbeda.
  factory _Tagihan.dariMap(Map<String, dynamic> m) {
    final List<_Rincian> daftar = [];
    final dynamic mentah = m['rincian'];
    if (mentah is List) {
      for (final item in mentah) {
        if (item is Map) {
          daftar.add(
            _Rincian(
              '${item['nama_item'] ?? '-'}',
              _keInt(item['jumlah'], 1),
              _keDouble(item['harga_satuan']),
              _keDouble(item['subtotal']),
            ),
          );
        }
      }
    }

    double total = _keDouble(m['total']);
    if (total == 0) {
      for (final r in daftar) {
        total += r.subtotal;
      }
    }

    return _Tagihan(
      id: '${m['id']}',
      noAntrian: '${m['no_antrian'] ?? '-'}',
      pasien: '${m['nama_pasien'] ?? 'Pasien'}',
      tanggal: '${m['tanggal'] ?? ''}',
      total: total,
      rincian: daftar,
    );
  }
}

// =============================================================================
// HALAMAN
// =============================================================================

class _HalamanForm extends StatefulWidget {
  final String? kunjunganId;

  const _HalamanForm({required this.kunjunganId});

  @override
  State<_HalamanForm> createState() => _HalamanFormState();
}

class _HalamanFormState extends State<_HalamanForm> {
  final GlobalKey<FormState> _kunciForm = GlobalKey<FormState>();
  final TextEditingController _uangDiterima = TextEditingController();
  final TextEditingController _catatan = TextEditingController();

  String? _idTagihan;
  String _metode = 'tunai';
  bool _kiriman404 = false; // tagihan dari ?kunjungan_id tidak ditemukan
  bool _sudahDiisiAwal = false;

  bool get _kotor =>
      _idTagihan != null ||
      _catatan.text.trim().isNotEmpty ||
      _uangDiterima.text.isNotEmpty;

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
  void dispose() {
    _uangDiterima.dispose();
    _catatan.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // DATA
  // ---------------------------------------------------------------------------

  Future<void> _muat() async {
    final vm = context.read<StafTransaksiViewModel>();
    final bool ok = await vm.muatTagihan();
    if (!mounted || !ok || _sudahDiisiAwal) {
      return;
    }

    // Pilih tagihan otomatis bila datang dari ?kunjungan_id=
    final String? dicari = widget.kunjunganId;
    if (dicari != null && dicari.isNotEmpty) {
      final bool ada = _semuaTagihan(vm).any((t) => t.id == dicari);
      setState(() {
        _idTagihan = ada ? dicari : null;
        _kiriman404 = !ada;
        _sudahDiisiAwal = true;
      });
    }
  }

  List<_Tagihan> _semuaTagihan(StafTransaksiViewModel vm) {
    final List<_Tagihan> hasil = [];
    for (final m in vm.tagihan) {
      hasil.add(_Tagihan.dariMap(m));
    }
    return hasil;
  }

  _Tagihan? _terpilih(List<_Tagihan> semua) {
    for (final t in semua) {
      if (t.id == _idTagihan) {
        return t;
      }
    }
    return null;
  }

  int get _uang => int.tryParse(_uangDiterima.text) ?? 0;

  String get _namaMetode {
    if (_metode == 'transfer') {
      return 'Transfer';
    }
    if (_metode == 'qris') {
      return 'QRIS';
    }
    return 'Tunai';
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _batal() async {
    if (_kotor) {
      final bool buang = await Notifier.konfirmasi(
        context,
        judul: 'Buang isian?',
        pesan: 'Isian yang sudah Anda masukkan akan hilang.',
        teksYa: 'Ya, buang',
        teksTidak: 'Lanjut mengisi',
        warnaYa: AppColors.danger,
      );
      if (!buang || !mounted) {
        return;
      }
    }
    context.go(AppRoutes.stafTransaksi);
  }

  Future<void> _simpan(List<_Tagihan> semua) async {
    final vm = context.read<StafTransaksiViewModel>();
    vm.bersihkanError();

    if (!(_kunciForm.currentState?.validate() ?? false)) {
      return;
    }
    final _Tagihan? t = _terpilih(semua);
    if (t == null) {
      return;
    }

    // Pencegahan kesalahan: transaksi tidak bisa diubah, hanya dibatalkan.
    final bool yakin = await Notifier.konfirmasi(
      context,
      judul: 'Catat pembayaran?',
      pesan: 'Pembayaran ${_rupiah(t.total)} via $_namaMetode untuk '
          '${t.judul} akan dicatat. Transaksi tidak dapat diubah, '
          'hanya dapat dibatalkan.',
      teksYa: 'Ya, catat',
      teksTidak: 'Periksa lagi',
    );
    if (!yakin || !mounted) {
      return;
    }

    final String catatan = _catatan.text.trim();
    final bool berhasil = await vm.simpan({
      'kunjungan_id': int.tryParse(t.id) ?? t.id,
      'metode_bayar': _metode,
      if (catatan.isNotEmpty) 'catatan': catatan,
    });
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Pembayaran ${t.judul} berhasil dicatat.');
      context.go(AppRoutes.stafTransaksi);
    } else if (vm.error?.validasiGagal ?? false) {
      Notifier.peringatan(context, 'Periksa kembali isian yang ditandai merah.');
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Pembayaran gagal dicatat.');
    }
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<StafTransaksiViewModel>();
    final List<_Tagihan> semua = _semuaTagihan(vm);
    final bool desktop = context.isDesktop;

    Widget isi;
    if (vm.sedangMemuat && semua.isEmpty) {
      isi = _SkeletonForm(desktop: desktop);
    } else if (vm.adaError && semua.isEmpty) {
      isi = _KeadaanKosong(
        ikon: Icons.cloud_off_outlined,
        judul: 'Tagihan gagal dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        label: 'Coba lagi',
        ikonTombol: Icons.refresh,
        onTekan: _muat,
      );
    } else if (semua.isEmpty) {
      isi = _KeadaanKosong(
        ikon: Icons.task_alt_outlined,
        judul: 'Tidak ada tagihan',
        pesan: 'Semua kunjungan sudah dibayar. Tagihan baru muncul setelah '
            'pemeriksaan pasien selesai.',
        label: 'Kembali ke daftar',
        ikonTombol: Icons.arrow_back,
        onTekan: () => context.go(AppRoutes.stafTransaksi),
      );
    } else {
      isi = _buatForm(vm, semua, desktop);
    }

    return SingleChildScrollView(
      child: AppContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(onKembali: _batal),
            const SizedBox(height: AppSpacing.s6),
            isi,
          ],
        ),
      ),
    );
  }

  Widget _buatForm(StafTransaksiViewModel vm, List<_Tagihan> semua, bool desktop) {
    final _Tagihan? t = _terpilih(semua);
    final bool menyimpan = vm.sedangMenyimpan;

    // ---- Kolom kiri: pilih tagihan + rincian
    final Widget kiri = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_kiriman404) ...[
          const _Pemberitahuan(
            pesan: 'Tagihan dari kunjungan yang dipilih tidak ditemukan. '
                'Mungkin sudah dibayar atau dibatalkan. Pilih tagihan lain.',
          ),
          const SizedBox(height: AppSpacing.s4),
        ],
        _Seksi(
          judul: '1. Pilih tagihan',
          ikon: Icons.assignment_outlined,
          anak: DropdownButtonFormField<String>(
            value: _idTagihan,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: 'Tagihan kunjungan',
              hintText: 'Pilih antrian / pasien',
              errorText: vm.kesalahanUntuk('kunjungan_id'),
            ),
            items: [
              for (final x in semua)
                DropdownMenuItem(
                  value: x.id,
                  child: Text(
                    '${x.judul} · ${_rupiah(x.total)}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            validator: (nilai) =>
                nilai == null ? 'Pilih tagihan terlebih dahulu.' : null,
            onChanged: menyimpan
                ? null
                : (nilai) {
                    vm.bersihkanError();
                    setState(() {
                      _idTagihan = nilai;
                      _kiriman404 = false;
                      _uangDiterima.clear();
                    });
                  },
          ),
        ),
        const SizedBox(height: AppSpacing.s4),
        _Seksi(
          judul: 'Rincian tagihan',
          ikon: Icons.receipt_long_outlined,
          anak: t == null
              ? const _PetunjukKosong(
                  pesan: 'Pilih tagihan di atas untuk melihat rincian biayanya.',
                )
              : _RincianTagihan(tagihan: t),
        ),
      ],
    );

    // ---- Kolom kanan: pembayaran + tombol
    final Widget kanan = _Seksi(
      judul: '2. Pembayaran',
      ikon: Icons.payments_outlined,
      anak: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TotalBesar(total: t?.total),
          const SizedBox(height: AppSpacing.s4),
          Text('Metode bayar', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: AppSpacing.s2),
          _PilihMetode(
            nilai: _metode,
            aktif: !menyimpan,
            onUbah: (m) {
              vm.bersihkanError();
              setState(() => _metode = m);
            },
          ),
          if (vm.kesalahanUntuk('metode_bayar') != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s1),
              child: Text(
                vm.kesalahanUntuk('metode_bayar')!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
                ),
              ),
            ),
          if (_metode == 'tunai') ...[
            const SizedBox(height: AppSpacing.s4),
            _BlokTunai(
              kontrol: _uangDiterima,
              total: t?.total,
              aktif: !menyimpan && t != null,
              onBerubah: () => setState(() {}),
            ),
          ],
          const SizedBox(height: AppSpacing.s4),
          TextFormField(
            controller: _catatan,
            enabled: !menyimpan,
            maxLength: 255,
            maxLines: 2,
            textInputAction: TextInputAction.done,
            onChanged: (_) {
              vm.bersihkanError();
              setState(() {});
            },
            decoration: InputDecoration(
              labelText: 'Catatan (opsional)',
              hintText: 'Contoh: dibayar oleh suami pasien',
              errorText: vm.kesalahanUntuk('catatan'),
            ),
          ),
          const SizedBox(height: AppSpacing.s2),
          _TombolAksi(
            menyimpan: menyimpan,
            bisaSimpan: t != null,
            desktop: desktop,
            onBatal: _batal,
            onSimpan: () => _simpan(semua),
          ),
        ],
      ),
    );

    return Form(
      key: _kunciForm,
      child: desktop
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: kiri),
                const SizedBox(width: AppSpacing.s6),
                Expanded(flex: 2, child: kanan),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [kiri, const SizedBox(height: AppSpacing.s4), kanan],
            ),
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
          tooltip: 'Kembali ke daftar transaksi',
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
                child: Text('Transaksi Baru', style: tema.textTheme.headlineSmall),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Catat pembayaran kunjungan pasien. Total dihitung otomatis oleh sistem.',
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
// KARTU SEKSI
// =============================================================================

class _Seksi extends StatelessWidget {
  final String judul;
  final IconData ikon;
  final Widget anak;

  const _Seksi({required this.judul, required this.ikon, required this.anak});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s4),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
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
          const SizedBox(height: AppSpacing.s4),
          anak,
        ],
      ),
    );
  }
}

// =============================================================================
// RINCIAN TAGIHAN
// =============================================================================

class _RincianTagihan extends StatelessWidget {
  final _Tagihan tagihan;

  const _RincianTagihan({required this.tagihan});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Identitas tagihan
        Wrap(
          spacing: AppSpacing.s4,
          runSpacing: AppSpacing.s1,
          children: [
            _Info(ikon: Icons.person_outline, teks: tagihan.pasien),
            _Info(
              ikon: Icons.format_list_numbered,
              teks: 'Antrian ${tagihan.noAntrian}',
            ),
            if (tagihan.tanggal.isNotEmpty)
              _Info(
                ikon: Icons.event_outlined,
                teks: _tanggal(tagihan.tanggal),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.s3),
        const Divider(),

        if (tagihan.rincian.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.s4),
            child: _PetunjukKosong(pesan: 'Rincian item tidak tersedia.'),
          )
        else
          for (int i = 0; i < tagihan.rincian.length; i++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.s3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tagihan.rincian[i].nama,
                          style: tema.textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          '${tagihan.rincian[i].jumlah} × ${_rupiah(tagihan.rincian[i].harga)}',
                          style: tema.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s3),
                  Text(
                    _rupiah(tagihan.rincian[i].subtotal),
                    style: tema.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            if (i < tagihan.rincian.length - 1) const Divider(),
          ],

        const Divider(),
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.s3),
          child: Row(
            children: [
              Expanded(
                child: Text('Total tagihan', style: tema.textTheme.titleSmall),
              ),
              Text(_rupiah(tagihan.total), style: tema.textTheme.titleMedium),
            ],
          ),
        ),
      ],
    );
  }
}

class _Info extends StatelessWidget {
  final IconData ikon;
  final String teks;

  const _Info({required this.ikon, required this.teks});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(ikon, size: 16, color: tema.colorScheme.onSurfaceVariant),
        const SizedBox(width: AppSpacing.s1),
        Text(teks, style: tema.textTheme.bodySmall),
      ],
    );
  }
}

// =============================================================================
// TOTAL BESAR
// =============================================================================

class _TotalBesar extends StatelessWidget {
  final double? total;

  const _TotalBesar({required this.total});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      container: true,
      label: 'Total yang harus dibayar ${total == null ? 'belum ada' : _rupiah(total!)}',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.s4),
          decoration: BoxDecoration(
            color: tema.colorScheme.primaryContainer,
            borderRadius: AppRadius.lgAll,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Total yang harus dibayar',
                style: tema.textTheme.bodySmall
                    ?.copyWith(color: tema.colorScheme.onPrimaryContainer),
              ),
              const SizedBox(height: AppSpacing.s1),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  total == null ? 'Rp -' : _rupiah(total!),
                  style: tema.textTheme.displaySmall?.copyWith(
                    color: tema.colorScheme.onPrimaryContainer,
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
// PILIH METODE BAYAR (kartu besar, bukan hanya warna)
// =============================================================================

class _PilihMetode extends StatelessWidget {
  final String nilai;
  final bool aktif;
  final ValueChanged<String> onUbah;

  const _PilihMetode({
    required this.nilai,
    required this.aktif,
    required this.onUbah,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _KartuMetode(
            kode: 'tunai',
            label: 'Tunai',
            ikon: Icons.payments_outlined,
            dipilih: nilai == 'tunai',
            aktif: aktif,
            onTekan: onUbah,
          ),
        ),
        const SizedBox(width: AppSpacing.s2),
        Expanded(
          child: _KartuMetode(
            kode: 'transfer',
            label: 'Transfer',
            ikon: Icons.account_balance_outlined,
            dipilih: nilai == 'transfer',
            aktif: aktif,
            onTekan: onUbah,
          ),
        ),
        const SizedBox(width: AppSpacing.s2),
        Expanded(
          child: _KartuMetode(
            kode: 'qris',
            label: 'QRIS',
            ikon: Icons.qr_code_2,
            dipilih: nilai == 'qris',
            aktif: aktif,
            onTekan: onUbah,
          ),
        ),
      ],
    );
  }
}

class _KartuMetode extends StatelessWidget {
  final String kode;
  final String label;
  final IconData ikon;
  final bool dipilih;
  final bool aktif;
  final ValueChanged<String> onTekan;

  const _KartuMetode({
    required this.kode,
    required this.label,
    required this.ikon,
    required this.dipilih,
    required this.aktif,
    required this.onTekan,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final Color warna =
        dipilih ? tema.colorScheme.primary : tema.colorScheme.onSurfaceVariant;

    return Semantics(
      button: true,
      selected: dipilih,
      inMutuallyExclusiveGroup: true,
      label: 'Metode bayar $label',
      child: ExcludeSemantics(
        child: Material(
          color: dipilih ? tema.colorScheme.primaryContainer : tema.colorScheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.lgAll,
            side: BorderSide(
              color: dipilih ? tema.colorScheme.primary : tema.colorScheme.outline,
              width: dipilih ? 2 : 1,
            ),
          ),
          child: InkWell(
            borderRadius: AppRadius.lgAll,
            onTap: aktif ? () => onTekan(kode) : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 76),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s2,
                  vertical: AppSpacing.s3,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Penanda terpilih: ikon centang + garis tebal + teks tebal.
                    Icon(dipilih ? Icons.check_circle : ikon, color: warna),
                    const SizedBox(height: AppSpacing.s1),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: dipilih ? FontWeight.w700 : FontWeight.w500,
                        color: dipilih
                            ? tema.colorScheme.onPrimaryContainer
                            : tema.colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// BLOK TUNAI: uang diterima + kembalian (hanya bantuan hitung, tidak dikirim)
// =============================================================================

class _BlokTunai extends StatelessWidget {
  final TextEditingController kontrol;
  final double? total;
  final bool aktif;
  final VoidCallback onBerubah;

  const _BlokTunai({
    required this.kontrol,
    required this.total,
    required this.aktif,
    required this.onBerubah,
  });

  /// Saran nominal: uang pas + pembulatan ke atas (50 rb / 100 rb).
  List<int> _saran() {
    final int t = (total ?? 0).round();
    if (t <= 0) {
      return const [];
    }
    final Set<int> hasil = {t};
    for (final int langkah in [50000, 100000]) {
      final int bulat = ((t + langkah - 1) ~/ langkah) * langkah;
      hasil.add(bulat);
    }
    return hasil.toList()..sort();
  }

  @override
  Widget build(BuildContext context) {
    final int uang = int.tryParse(kontrol.text) ?? 0;
    final int tagihan = (total ?? 0).round();
    final int selisih = uang - tagihan;

    Widget hasil;
    if (kontrol.text.isEmpty || total == null) {
      hasil = const SizedBox.shrink();
    } else if (selisih >= 0) {
      hasil = _BarisHasil(
        ikon: Icons.change_circle_outlined,
        teks: 'Kembalian ${_rupiah(selisih.toDouble())}',
        warna: AppColors.success,
      );
    } else {
      hasil = _BarisHasil(
        ikon: Icons.error_outline,
        teks: 'Uang kurang ${_rupiah((-selisih).toDouble())}',
        warna: AppColors.danger,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: kontrol,
          enabled: aktif,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (_) => onBerubah(),
          decoration: const InputDecoration(
            labelText: 'Uang diterima',
            prefixText: 'Rp ',
            helperText: 'Hanya untuk menghitung kembalian.',
          ),
          validator: (teks) {
            if (total == null) {
              return null;
            }
            final int nilai = int.tryParse(teks ?? '') ?? 0;
            if (nilai == 0) {
              return 'Isi uang yang diterima dari pasien.';
            }
            if (nilai < (total!).round()) {
              return 'Uang yang diterima kurang dari total.';
            }
            return null;
          },
        ),
        if (_saran().isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s2),
          Wrap(
            spacing: AppSpacing.s2,
            runSpacing: AppSpacing.s2,
            children: [
              for (final int n in _saran())
                ActionChip(
                  label: Text(n == tagihan ? 'Uang pas' : _rupiah(n.toDouble())),
                  onPressed: aktif
                      ? () {
                          kontrol.text = '$n';
                          onBerubah();
                        }
                      : null,
                ),
            ],
          ),
        ],
        if (kontrol.text.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s2),
          hasil,
        ],
      ],
    );
  }
}

class _BarisHasil extends StatelessWidget {
  final IconData ikon;
  final String teks;
  final Color warna;

  const _BarisHasil({required this.ikon, required this.teks, required this.warna});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: teks,
      child: ExcludeSemantics(
        child: Row(
          children: [
            Icon(ikon, size: 18, color: warna),
            const SizedBox(width: AppSpacing.s2),
            Expanded(
              child: Text(
                teks,
                style: TextStyle(
                  color: warna,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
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
// TOMBOL AKSI
// =============================================================================

class _TombolAksi extends StatelessWidget {
  final bool menyimpan;
  final bool bisaSimpan;
  final bool desktop;
  final VoidCallback onBatal;
  final VoidCallback onSimpan;

  const _TombolAksi({
    required this.menyimpan,
    required this.bisaSimpan,
    required this.desktop,
    required this.onBatal,
    required this.onSimpan,
  });

  @override
  Widget build(BuildContext context) {
    final Widget simpan = FilledButton.icon(
      onPressed: (menyimpan || !bisaSimpan) ? null : onSimpan,
      icon: menyimpan
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.check),
      label: Text(menyimpan ? 'Menyimpan...' : 'Catat Pembayaran'),
    );

    final Widget batal = OutlinedButton(
      onPressed: menyimpan ? null : onBatal,
      child: const Text('Batal'),
    );

    // Tombol utama paling menonjol & di sisi kanan (desktop) / paling atas (mobile).
    if (desktop) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [batal, const SizedBox(width: AppSpacing.s3), simpan],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [simpan, const SizedBox(height: AppSpacing.s2), batal],
    );
  }
}

// =============================================================================
// PEMBERITAHUAN, KEADAAN KOSONG, SKELETON
// =============================================================================

class _Pemberitahuan extends StatelessWidget {
  final String pesan;

  const _Pemberitahuan({required this.pesan});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s3),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.12),
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.warning),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, color: AppColors.warning),
          const SizedBox(width: AppSpacing.s3),
          Expanded(child: Text(pesan)),
        ],
      ),
    );
  }
}

class _PetunjukKosong extends StatelessWidget {
  final String pesan;

  const _PetunjukKosong({required this.pesan});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s6),
      child: Column(
        children: [
          Icon(
            Icons.receipt_long_outlined,
            size: 32,
            color: tema.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: AppSpacing.s2),
          Text(
            pesan,
            textAlign: TextAlign.center,
            style: tema.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _KeadaanKosong extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String label;
  final IconData ikonTombol;
  final VoidCallback onTekan;

  const _KeadaanKosong({
    required this.ikon,
    required this.judul,
    required this.pesan,
    required this.label,
    required this.ikonTombol,
    required this.onTekan,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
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
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: tema.colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  ikon,
                  size: 36,
                  color: tema.colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(judul, style: tema.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.s1),
              Text(
                pesan,
                textAlign: TextAlign.center,
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.s4),
              OutlinedButton.icon(
                onPressed: onTekan,
                icon: Icon(ikonTombol),
                label: Text(label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SkeletonForm extends StatefulWidget {
  final bool desktop;

  const _SkeletonForm({required this.desktop});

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

  Widget _kartu(double tinggi) {
    final tema = Theme.of(context);

    return Container(
      height: tinggi,
      decoration: BoxDecoration(
        color: tema.colorScheme.surfaceContainerHighest,
        borderRadius: AppRadius.xlAll,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Widget kiri = Column(
      children: [
        _kartu(110),
        const SizedBox(height: AppSpacing.s4),
        _kartu(260),
      ],
    );
    final Widget kanan = _kartu(430);

    return Semantics(
      label: 'Memuat data tagihan',
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.45, end: 1).animate(_kontrol),
          child: widget.desktop
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: kiri),
                    const SizedBox(width: AppSpacing.s6),
                    Expanded(flex: 2, child: kanan),
                  ],
                )
              : Column(
                  children: [kiri, const SizedBox(height: AppSpacing.s4), kanan],
                ),
        ),
      ),
    );
  }
}

// =============================================================================
// FUNGSI BANTU FORMAT
// =============================================================================

double _keDouble(dynamic nilai) {
  if (nilai is num) {
    return nilai.toDouble();
  }
  if (nilai is String) {
    return double.tryParse(nilai) ?? 0;
  }
  return 0;
}

int _keInt(dynamic nilai, int cadangan) {
  if (nilai is int) {
    return nilai;
  }
  if (nilai is num) {
    return nilai.toInt();
  }
  if (nilai is String) {
    return int.tryParse(nilai) ?? cadangan;
  }
  return cadangan;
}

/// 1250000 -> "Rp 1.250.000"
String _rupiah(double angka) {
  final String digit = angka.round().abs().toString();
  final StringBuffer hasil = StringBuffer();

  for (int i = 0; i < digit.length; i++) {
    final int sisa = digit.length - i;
    hasil.write(digit[i]);
    if (sisa > 1 && sisa % 3 == 1) {
      hasil.write('.');
    }
  }

  return '${angka < 0 ? '-' : ''}Rp $hasil';
}

/// "2026-12-02" -> "02 Des 2026". Gagal membaca -> teks apa adanya.
String _tanggal(String teks) {
  final DateTime? w = DateTime.tryParse(teks);
  if (w == null) {
    return teks;
  }

  const List<String> bulan = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];
  return '${w.day.toString().padLeft(2, '0')} ${bulan[w.month - 1]} ${w.year}';
}