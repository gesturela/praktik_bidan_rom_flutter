import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../app_theme.dart';

/// Kartu grafik siap pakai (fl_chart).
///
/// Contoh:
///   LineChartCard(
///     judul: 'Pendapatan Harian',
///     labels: ['1 Nov', '2 Nov', '3 Nov'],
///     nilai: [150000, 200000, 175000],
///   )
///
///   BarChartCard(judul: 'Kunjungan per Layanan', labels: [...], nilai: [...])
///
///   PieChartCard(
///     judul: 'Metode Bayar',
///     data: [PieItem('Tunai', 12), PieItem('QRIS', 8)],
///   )

// =============================================================================
// FUNGSI BANTU
// =============================================================================

/// Warna yang dipakai bergantian untuk irisan pie.
const List<Color> _paletWarna = [
  AppColors.info,
  AppColors.success,
  AppColors.warning,
  AppColors.danger,
  Color(0xFF8B5CF6),
  Color(0xFF14B8A6),
];

/// Mempersingkat angka agar muat di sumbu: 1500000 -> "1,5 jt".
String _singkat(double angka) {
  if (angka >= 1000000000) {
    return '${_desimal(angka / 1000000000)} M';
  } else if (angka >= 1000000) {
    return '${_desimal(angka / 1000000)} jt';
  } else if (angka >= 1000) {
    return '${_desimal(angka / 1000)} rb';
  } else {
    return _desimal(angka);
  }
}

/// 1.0 -> "1", 1.5 -> "1,5"
String _desimal(double angka) {
  if (angka == angka.roundToDouble()) {
    return angka.toStringAsFixed(0);
  }
  return angka.toStringAsFixed(1).replaceAll('.', ',');
}

/// Nilai terbesar dari daftar (0 jika kosong).
double _nilaiTerbesar(List<double> nilai) {
  double terbesar = 0;
  for (final n in nilai) {
    if (n > terbesar) {
      terbesar = n;
    }
  }
  return terbesar;
}

/// Jarak antar label sumbu X. Jika label banyak, ditampilkan selang-seling.
double _jarakLabel(int jumlah) {
  if (jumlah <= 7) {
    return 1;
  }
  return (jumlah / 6).ceilToDouble();
}

/// Judul sumbu X: menampilkan label berdasarkan nomor urutnya.
Widget _labelBawah(List<String> labels, double nomor, TextStyle? gaya) {
  final int i = nomor.toInt();
  if (i < 0 || i >= labels.length) {
    return const SizedBox.shrink();
  }
  return Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(labels[i], style: gaya),
  );
}

// =============================================================================
// KARTU PEMBUNGKUS (judul + isi)
// =============================================================================

class _KartuGrafik extends StatelessWidget {
  final String judul;
  final double tinggi;
  final bool kosong;
  final Widget isi;

  const _KartuGrafik({
    required this.judul,
    required this.tinggi,
    required this.kosong,
    required this.isi,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s4),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            judul,
            style: tema.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: AppSpacing.s4),
          SizedBox(
            height: tinggi,
            child: kosong
                ? Center(
                    child: Text(
                      'Belum ada data',
                      style: tema.textTheme.bodyMedium,
                    ),
                  )
                : isi,
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// LINE CHART
// =============================================================================

class LineChartCard extends StatelessWidget {
  final String judul;
  final List<String> labels; // sumbu X
  final List<double> nilai; // sumbu Y (jumlahnya sama dengan labels)
  final Color warna;
  final double tinggi;

  const LineChartCard({
    super.key,
    required this.judul,
    required this.labels,
    required this.nilai,
    this.warna = AppColors.info,
    this.tinggi = 240,
  });

  @override
  Widget build(BuildContext context) {
    final gaya = Theme.of(context).textTheme.bodySmall;

    // Ubah daftar nilai menjadi titik (x = urutan, y = nilai).
    final List<FlSpot> titik = [];
    for (int i = 0; i < nilai.length; i++) {
      titik.add(FlSpot(i.toDouble(), nilai[i]));
    }

    return _KartuGrafik(
      judul: judul,
      tinggi: tinggi,
      kosong: nilai.isEmpty,
      isi: LineChart(
        LineChartData(
          minY: 0,
          maxY: _nilaiTerbesar(nilai) * 1.2 + 1,
          borderData: FlBorderData(show: false),
          gridData: const FlGridData(drawVerticalLine: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 48,
                getTitlesWidget: (nilaiSumbu, meta) {
                  return Text(_singkat(nilaiSumbu), style: gaya);
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 32,
                interval: _jarakLabel(labels.length),
                getTitlesWidget: (nomor, meta) {
                  return _labelBawah(labels, nomor, gaya);
                },
              ),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: titik,
              isCurved: true,
              color: warna,
              barWidth: 3,
              dotData: FlDotData(show: nilai.length <= 31),
              belowBarData: BarAreaData(
                show: true,
                color: warna.withValues(alpha: 0.12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// BAR CHART
// =============================================================================

class BarChartCard extends StatelessWidget {
  final String judul;
  final List<String> labels; // sumbu X
  final List<double> nilai; // sumbu Y (jumlahnya sama dengan labels)
  final Color warna;
  final double tinggi;

  const BarChartCard({
    super.key,
    required this.judul,
    required this.labels,
    required this.nilai,
    this.warna = AppColors.success,
    this.tinggi = 240,
  });

  @override
  Widget build(BuildContext context) {
    final gaya = Theme.of(context).textTheme.bodySmall;

    // Ubah daftar nilai menjadi batang.
    final List<BarChartGroupData> batang = [];
    for (int i = 0; i < nilai.length; i++) {
      batang.add(
        BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
              toY: nilai[i],
              color: warna,
              width: 16,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadius.sm),
              ),
            ),
          ],
        ),
      );
    }

    return _KartuGrafik(
      judul: judul,
      tinggi: tinggi,
      kosong: nilai.isEmpty,
      isi: BarChart(
        BarChartData(
          maxY: _nilaiTerbesar(nilai) * 1.2 + 1,
          borderData: FlBorderData(show: false),
          gridData: const FlGridData(drawVerticalLine: false),
          barGroups: batang,
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 48,
                getTitlesWidget: (nilaiSumbu, meta) {
                  return Text(_singkat(nilaiSumbu), style: gaya);
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 32,
                interval: _jarakLabel(labels.length),
                getTitlesWidget: (nomor, meta) {
                  return _labelBawah(labels, nomor, gaya);
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// PIE CHART
// =============================================================================

/// Satu irisan pie: nama + jumlahnya.
class PieItem {
  final String label;
  final double nilai;
  const PieItem(this.label, this.nilai);
}

class PieChartCard extends StatelessWidget {
  final String judul;
  final List<PieItem> data;
  final double tinggi;

  const PieChartCard({
    super.key,
    required this.judul,
    required this.data,
    this.tinggi = 240,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    // Hitung total untuk persentase.
    double total = 0;
    for (final item in data) {
      total = total + item.nilai;
    }

    // Buat irisan dan legenda (keterangan warna) dalam satu putaran.
    final List<PieChartSectionData> irisan = [];
    final List<Widget> legenda = [];

    for (int i = 0; i < data.length; i++) {
      final Color warna = _paletWarna[i % _paletWarna.length];
      final double persen = total == 0 ? 0 : data[i].nilai / total * 100;

      irisan.add(
        PieChartSectionData(
          value: data[i].nilai,
          color: warna,
          radius: 60,
          title: '${_desimal(persen)}%',
          titleStyle: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      );

      legenda.add(
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 10, height: 10, color: warna),
            const SizedBox(width: AppSpacing.s2),
            Text(
              '${data[i].label} (${_desimal(data[i].nilai)})',
              style: tema.textTheme.bodySmall,
            ),
          ],
        ),
      );
    }

    return _KartuGrafik(
      judul: judul,
      tinggi: tinggi,
      kosong: data.isEmpty || total == 0,
      isi: Row(
        children: [
          Expanded(
            child: PieChart(
              PieChartData(
                sections: irisan,
                sectionsSpace: 2,
                centerSpaceRadius: 36,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.s4),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: legenda,
          ),
        ],
      ),
    );
  }
}