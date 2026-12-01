-- phpMyAdmin SQL Dump
-- version 5.2.3
-- https://www.phpmyadmin.net/
--
-- Host: localhost:3306
-- Generation Time: Dec 01, 2026 at 12:49 PM
-- Server version: 10.11.19-MariaDB-log
-- PHP Version: 8.3.30

SET SQL_MODE = "NO_AUTO_VALUE_ON_ZERO";
START TRANSACTION;
SET time_zone = "+00:00";


/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!40101 SET NAMES utf8mb4 */;

--
-- Database: `bidan_mandiri`
--

-- --------------------------------------------------------

--
-- Table structure for table `alergi_pasien`
--

CREATE TABLE `alergi_pasien` (
  `id` int(10) UNSIGNED NOT NULL,
  `pasien_id` int(10) UNSIGNED NOT NULL,
  `nama_alergi` varchar(100) NOT NULL,
  `keterangan` text DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `detail_pembelian_obat`
--

CREATE TABLE `detail_pembelian_obat` (
  `id` int(10) UNSIGNED NOT NULL,
  `pembelian_id` int(10) UNSIGNED NOT NULL,
  `obat_id` int(10) UNSIGNED NOT NULL,
  `jumlah` int(10) UNSIGNED NOT NULL,
  `harga_beli` decimal(12,2) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `detail_transaksi`
--

CREATE TABLE `detail_transaksi` (
  `id` int(10) UNSIGNED NOT NULL,
  `transaksi_id` int(10) UNSIGNED NOT NULL,
  `jenis_item` enum('layanan','obat','imunisasi','kb') NOT NULL,
  `layanan_id` int(10) UNSIGNED DEFAULT NULL,
  `obat_id` int(10) UNSIGNED DEFAULT NULL,
  `jenis_imunisasi_id` int(10) UNSIGNED DEFAULT NULL,
  `metode_kb_id` int(10) UNSIGNED DEFAULT NULL,
  `nama_item` varchar(150) NOT NULL COMMENT 'salinan nama saat pembayaran',
  `jumlah` int(10) UNSIGNED NOT NULL DEFAULT 1,
  `harga_satuan` decimal(12,2) NOT NULL COMMENT 'salinan harga saat pembayaran',
  `subtotal` decimal(12,2) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `jenis_imunisasi`
--

CREATE TABLE `jenis_imunisasi` (
  `id` int(10) UNSIGNED NOT NULL,
  `nama_imunisasi` varchar(100) NOT NULL,
  `harga` decimal(12,2) NOT NULL DEFAULT 0.00
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `kehamilan`
--

CREATE TABLE `kehamilan` (
  `id` int(10) UNSIGNED NOT NULL,
  `pasien_id` int(10) UNSIGNED NOT NULL,
  `hpht` date NOT NULL COMMENT 'hari pertama haid terakhir',
  `kehamilan_ke` tinyint(3) UNSIGNED NOT NULL COMMENT 'hamil yang ke berapa (gravida)',
  `tanggal_berakhir` date DEFAULT NULL COMMENT 'tanggal persalinan/berakhir'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `kunjungan`
--

CREATE TABLE `kunjungan` (
  `id` int(10) UNSIGNED NOT NULL,
  `pasien_id` int(10) UNSIGNED NOT NULL,
  `kehamilan_id` int(10) UNSIGNED DEFAULT NULL,
  `didaftarkan_oleh` int(10) UNSIGNED NOT NULL,
  `tanggal` date NOT NULL DEFAULT curdate(),
  `no_antrian` smallint(5) UNSIGNED NOT NULL,
  `status` enum('menunggu','dipanggil','diperiksa','selesai','batal') NOT NULL DEFAULT 'menunggu',
  `waktu_dipanggil` datetime DEFAULT NULL,
  `waktu_selesai` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `kunjungan_layanan`
--

CREATE TABLE `kunjungan_layanan` (
  `id` int(10) UNSIGNED NOT NULL,
  `kunjungan_id` int(10) UNSIGNED NOT NULL,
  `layanan_id` int(10) UNSIGNED NOT NULL,
  `harga` decimal(12,2) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `layanan`
--

CREATE TABLE `layanan` (
  `id` int(10) UNSIGNED NOT NULL,
  `nama_layanan` varchar(150) NOT NULL,
  `tarif` decimal(12,2) NOT NULL DEFAULT 0.00,
  `aktif` tinyint(1) NOT NULL DEFAULT 1
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `metode_kb`
--

CREATE TABLE `metode_kb` (
  `id` int(10) UNSIGNED NOT NULL,
  `nama_metode` varchar(100) NOT NULL,
  `harga` decimal(12,2) NOT NULL DEFAULT 0.00
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `migrations`
--

CREATE TABLE `migrations` (
  `id` int(10) UNSIGNED NOT NULL,
  `migration` varchar(255) NOT NULL,
  `batch` int(11) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `obat`
--

CREATE TABLE `obat` (
  `id` int(10) UNSIGNED NOT NULL,
  `nama_obat` varchar(150) NOT NULL,
  `harga_jual` decimal(12,2) NOT NULL DEFAULT 0.00
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `pasien`
--

CREATE TABLE `pasien` (
  `id` int(10) UNSIGNED NOT NULL,
  `nama` varchar(100) NOT NULL,
  `tanggal_lahir` date NOT NULL,
  `alamat` text NOT NULL,
  `no_hp_pribadi` varchar(20) NOT NULL,
  `nama_kontak_darurat` varchar(100) NOT NULL,
  `hubungan_kontak_darurat` varchar(50) NOT NULL COMMENT 'misal: suami, ibu, kakak, orang tua',
  `no_hp_kontak_darurat` varchar(20) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `pelayanan_kb`
--

CREATE TABLE `pelayanan_kb` (
  `id` int(10) UNSIGNED NOT NULL,
  `pemeriksaan_id` int(10) UNSIGNED NOT NULL,
  `metode_kb_id` int(10) UNSIGNED NOT NULL,
  `harga` decimal(12,2) NOT NULL DEFAULT 0.00,
  `catatan` varchar(255) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `pembelian_obat`
--

CREATE TABLE `pembelian_obat` (
  `id` int(10) UNSIGNED NOT NULL,
  `supplier_id` int(10) UNSIGNED NOT NULL,
  `dicatat_oleh` int(10) UNSIGNED NOT NULL,
  `no_faktur` varchar(50) DEFAULT NULL,
  `tanggal` date NOT NULL COMMENT 'tanggal pembelian di faktur',
  `catatan` varchar(255) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `pemberian_imunisasi`
--

CREATE TABLE `pemberian_imunisasi` (
  `id` int(10) UNSIGNED NOT NULL,
  `pemeriksaan_id` int(10) UNSIGNED NOT NULL,
  `jenis_imunisasi_id` int(10) UNSIGNED NOT NULL,
  `dosis_ke` tinyint(3) UNSIGNED NOT NULL DEFAULT 1,
  `harga` decimal(12,2) NOT NULL DEFAULT 0.00
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `pemeriksaan`
--

CREATE TABLE `pemeriksaan` (
  `id` int(10) UNSIGNED NOT NULL,
  `kunjungan_id` int(10) UNSIGNED NOT NULL,
  `diperiksa_oleh` int(10) UNSIGNED NOT NULL COMMENT 'bidan',
  `berat_badan_kg` decimal(5,2) DEFAULT NULL,
  `tinggi_badan_cm` decimal(5,1) DEFAULT NULL,
  `tekanan_sistolik` smallint(5) UNSIGNED DEFAULT NULL,
  `tekanan_diastolik` smallint(5) UNSIGNED DEFAULT NULL,
  `keluhan_utama` text DEFAULT NULL COMMENT 'boleh kosong, misal imunisasi',
  `riwayat_sakit` text DEFAULT NULL,
  `diagnosa` text DEFAULT NULL,
  `kontrol_berikutnya` date DEFAULT NULL COMMENT 'jadwal kontrol berikutnya'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `pengguna`
--

CREATE TABLE `pengguna` (
  `id` int(10) UNSIGNED NOT NULL,
  `peran_id` int(10) UNSIGNED NOT NULL,
  `nama` varchar(100) NOT NULL,
  `username` varchar(50) NOT NULL,
  `kata_sandi` varchar(255) NOT NULL COMMENT 'hash bcrypt/argon2, bukan teks asli',
  `no_hp` varchar(20) DEFAULT NULL,
  `aktif` tinyint(1) NOT NULL DEFAULT 1
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `penyesuaian_stok`
--

CREATE TABLE `penyesuaian_stok` (
  `id` int(10) UNSIGNED NOT NULL,
  `obat_id` int(10) UNSIGNED NOT NULL,
  `dicatat_oleh` int(10) UNSIGNED NOT NULL,
  `jumlah` int(11) NOT NULL,
  `alasan` varchar(255) NOT NULL COMMENT 'misal: rusak, kedaluwarsa, stok opname',
  `waktu` datetime NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `peran`
--

CREATE TABLE `peran` (
  `id` int(10) UNSIGNED NOT NULL,
  `nama_peran` varchar(50) NOT NULL,
  `keterangan` varchar(255) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `personal_access_tokens`
--

CREATE TABLE `personal_access_tokens` (
  `id` bigint(20) UNSIGNED NOT NULL,
  `tokenable_type` varchar(255) NOT NULL,
  `tokenable_id` bigint(20) UNSIGNED NOT NULL,
  `name` text NOT NULL,
  `token` varchar(64) NOT NULL,
  `abilities` text DEFAULT NULL,
  `last_used_at` timestamp NULL DEFAULT NULL,
  `expires_at` timestamp NULL DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `resep_obat`
--

CREATE TABLE `resep_obat` (
  `id` int(10) UNSIGNED NOT NULL,
  `pemeriksaan_id` int(10) UNSIGNED NOT NULL,
  `obat_id` int(10) UNSIGNED NOT NULL,
  `dosis` varchar(100) NOT NULL,
  `jumlah` int(10) UNSIGNED NOT NULL,
  `harga_satuan` decimal(12,2) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `supplier`
--

CREATE TABLE `supplier` (
  `id` int(10) UNSIGNED NOT NULL,
  `nama_supplier` varchar(150) NOT NULL,
  `no_hp` varchar(20) DEFAULT NULL,
  `alamat` text DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `transaksi`
--

CREATE TABLE `transaksi` (
  `id` int(10) UNSIGNED NOT NULL,
  `no_transaksi` varchar(30) NOT NULL,
  `kunjungan_id` int(10) UNSIGNED NOT NULL,
  `dicatat_oleh` int(10) UNSIGNED NOT NULL COMMENT 'petugas kasir',
  `metode_bayar` enum('tunai','transfer','qris') NOT NULL DEFAULT 'tunai',
  `status` enum('lunas','batal') NOT NULL DEFAULT 'lunas',
  `total` decimal(12,2) NOT NULL DEFAULT 0.00 COMMENT 'jumlah seluruh subtotal detail_transaksi',
  `waktu_bayar` datetime NOT NULL DEFAULT current_timestamp(),
  `catatan` varchar(255) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Indexes for dumped tables
--

--
-- Indexes for table `alergi_pasien`
--
ALTER TABLE `alergi_pasien`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_alergi_pasien_nama` (`pasien_id`,`nama_alergi`);

--
-- Indexes for table `detail_pembelian_obat`
--
ALTER TABLE `detail_pembelian_obat`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_detail_pembelian_item` (`pembelian_id`,`obat_id`),
  ADD KEY `idx_detail_pembelian_obat` (`obat_id`);

--
-- Indexes for table `detail_transaksi`
--
ALTER TABLE `detail_transaksi`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_detail_transaksi_transaksi` (`transaksi_id`),
  ADD KEY `idx_detail_transaksi_layanan` (`layanan_id`),
  ADD KEY `idx_detail_transaksi_obat` (`obat_id`),
  ADD KEY `idx_detail_transaksi_jenis_imunisasi` (`jenis_imunisasi_id`),
  ADD KEY `idx_detail_transaksi_metode_kb` (`metode_kb_id`);

--
-- Indexes for table `jenis_imunisasi`
--
ALTER TABLE `jenis_imunisasi`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_jenis_imunisasi_nama` (`nama_imunisasi`);

--
-- Indexes for table `kehamilan`
--
ALTER TABLE `kehamilan`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_kehamilan_id_pasien` (`id`,`pasien_id`),
  ADD KEY `idx_kehamilan_pasien` (`pasien_id`);

--
-- Indexes for table `kunjungan`
--
ALTER TABLE `kunjungan`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_kunjungan_antrian` (`tanggal`,`no_antrian`),
  ADD KEY `idx_kunjungan_antrian_status` (`tanggal`,`status`,`no_antrian`),
  ADD KEY `idx_kunjungan_riwayat` (`pasien_id`,`tanggal`),
  ADD KEY `idx_kunjungan_kehamilan` (`kehamilan_id`,`pasien_id`),
  ADD KEY `idx_kunjungan_pengguna` (`didaftarkan_oleh`);

--
-- Indexes for table `kunjungan_layanan`
--
ALTER TABLE `kunjungan_layanan`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_kunjungan_layanan_item` (`kunjungan_id`,`layanan_id`),
  ADD KEY `idx_kunjungan_layanan_layanan` (`layanan_id`);

--
-- Indexes for table `layanan`
--
ALTER TABLE `layanan`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_layanan_nama` (`nama_layanan`);

--
-- Indexes for table `metode_kb`
--
ALTER TABLE `metode_kb`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_metode_kb_nama` (`nama_metode`);

--
-- Indexes for table `migrations`
--
ALTER TABLE `migrations`
  ADD PRIMARY KEY (`id`);

--
-- Indexes for table `obat`
--
ALTER TABLE `obat`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_obat_nama` (`nama_obat`);

--
-- Indexes for table `pasien`
--
ALTER TABLE `pasien`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_pasien_nama` (`nama`);

--
-- Indexes for table `pelayanan_kb`
--
ALTER TABLE `pelayanan_kb`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_pelayanan_kb_pemeriksaan` (`pemeriksaan_id`),
  ADD KEY `idx_pelayanan_kb_metode` (`metode_kb_id`);

--
-- Indexes for table `pembelian_obat`
--
ALTER TABLE `pembelian_obat`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_pembelian_faktur` (`supplier_id`,`no_faktur`),
  ADD KEY `idx_pembelian_tanggal` (`tanggal`),
  ADD KEY `idx_pembelian_pengguna` (`dicatat_oleh`);

--
-- Indexes for table `pemberian_imunisasi`
--
ALTER TABLE `pemberian_imunisasi`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_pemberian_imunisasi_item` (`pemeriksaan_id`,`jenis_imunisasi_id`),
  ADD KEY `idx_pemberian_imunisasi_jenis` (`jenis_imunisasi_id`);

--
-- Indexes for table `pemeriksaan`
--
ALTER TABLE `pemeriksaan`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_pemeriksaan_kunjungan` (`kunjungan_id`),
  ADD KEY `idx_pemeriksaan_pengguna` (`diperiksa_oleh`),
  ADD KEY `idx_pemeriksaan_kontrol` (`kontrol_berikutnya`);

--
-- Indexes for table `pengguna`
--
ALTER TABLE `pengguna`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_pengguna_username` (`username`),
  ADD KEY `idx_pengguna_peran` (`peran_id`);

--
-- Indexes for table `penyesuaian_stok`
--
ALTER TABLE `penyesuaian_stok`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_penyesuaian_obat_waktu` (`obat_id`,`waktu`),
  ADD KEY `idx_penyesuaian_pengguna` (`dicatat_oleh`);

--
-- Indexes for table `peran`
--
ALTER TABLE `peran`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_peran_nama` (`nama_peran`);

--
-- Indexes for table `personal_access_tokens`
--
ALTER TABLE `personal_access_tokens`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `personal_access_tokens_token_unique` (`token`),
  ADD KEY `personal_access_tokens_tokenable_type_tokenable_id_index` (`tokenable_type`,`tokenable_id`),
  ADD KEY `personal_access_tokens_expires_at_index` (`expires_at`);

--
-- Indexes for table `resep_obat`
--
ALTER TABLE `resep_obat`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_resep_obat_item` (`pemeriksaan_id`,`obat_id`),
  ADD KEY `idx_resep_obat_obat` (`obat_id`);

--
-- Indexes for table `supplier`
--
ALTER TABLE `supplier`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_supplier_nama` (`nama_supplier`);

--
-- Indexes for table `transaksi`
--
ALTER TABLE `transaksi`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_transaksi_nomor` (`no_transaksi`),
  ADD UNIQUE KEY `uq_transaksi_kunjungan` (`kunjungan_id`),
  ADD KEY `idx_transaksi_waktu` (`waktu_bayar`),
  ADD KEY `idx_transaksi_pengguna` (`dicatat_oleh`);

--
-- AUTO_INCREMENT for dumped tables
--

--
-- AUTO_INCREMENT for table `alergi_pasien`
--
ALTER TABLE `alergi_pasien`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `detail_pembelian_obat`
--
ALTER TABLE `detail_pembelian_obat`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `detail_transaksi`
--
ALTER TABLE `detail_transaksi`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `jenis_imunisasi`
--
ALTER TABLE `jenis_imunisasi`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `kehamilan`
--
ALTER TABLE `kehamilan`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `kunjungan`
--
ALTER TABLE `kunjungan`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `kunjungan_layanan`
--
ALTER TABLE `kunjungan_layanan`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `layanan`
--
ALTER TABLE `layanan`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `metode_kb`
--
ALTER TABLE `metode_kb`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `migrations`
--
ALTER TABLE `migrations`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `obat`
--
ALTER TABLE `obat`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `pasien`
--
ALTER TABLE `pasien`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `pelayanan_kb`
--
ALTER TABLE `pelayanan_kb`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `pembelian_obat`
--
ALTER TABLE `pembelian_obat`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `pemberian_imunisasi`
--
ALTER TABLE `pemberian_imunisasi`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `pemeriksaan`
--
ALTER TABLE `pemeriksaan`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `pengguna`
--
ALTER TABLE `pengguna`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `penyesuaian_stok`
--
ALTER TABLE `penyesuaian_stok`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `peran`
--
ALTER TABLE `peran`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `personal_access_tokens`
--
ALTER TABLE `personal_access_tokens`
  MODIFY `id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `resep_obat`
--
ALTER TABLE `resep_obat`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `supplier`
--
ALTER TABLE `supplier`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `transaksi`
--
ALTER TABLE `transaksi`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- Constraints for dumped tables
--

--
-- Constraints for table `alergi_pasien`
--
ALTER TABLE `alergi_pasien`
  ADD CONSTRAINT `fk_alergi_pasien` FOREIGN KEY (`pasien_id`) REFERENCES `pasien` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `detail_pembelian_obat`
--
ALTER TABLE `detail_pembelian_obat`
  ADD CONSTRAINT `fk_detail_pembelian_obat` FOREIGN KEY (`obat_id`) REFERENCES `obat` (`id`),
  ADD CONSTRAINT `fk_detail_pembelian_pembelian` FOREIGN KEY (`pembelian_id`) REFERENCES `pembelian_obat` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `detail_transaksi`
--
ALTER TABLE `detail_transaksi`
  ADD CONSTRAINT `fk_detail_transaksi_jenis_imunisasi` FOREIGN KEY (`jenis_imunisasi_id`) REFERENCES `jenis_imunisasi` (`id`),
  ADD CONSTRAINT `fk_detail_transaksi_layanan` FOREIGN KEY (`layanan_id`) REFERENCES `layanan` (`id`),
  ADD CONSTRAINT `fk_detail_transaksi_metode_kb` FOREIGN KEY (`metode_kb_id`) REFERENCES `metode_kb` (`id`),
  ADD CONSTRAINT `fk_detail_transaksi_obat` FOREIGN KEY (`obat_id`) REFERENCES `obat` (`id`),
  ADD CONSTRAINT `fk_detail_transaksi_transaksi` FOREIGN KEY (`transaksi_id`) REFERENCES `transaksi` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `kehamilan`
--
ALTER TABLE `kehamilan`
  ADD CONSTRAINT `fk_kehamilan_pasien` FOREIGN KEY (`pasien_id`) REFERENCES `pasien` (`id`);

--
-- Constraints for table `kunjungan`
--
ALTER TABLE `kunjungan`
  ADD CONSTRAINT `fk_kunjungan_kehamilan` FOREIGN KEY (`kehamilan_id`,`pasien_id`) REFERENCES `kehamilan` (`id`, `pasien_id`),
  ADD CONSTRAINT `fk_kunjungan_pasien` FOREIGN KEY (`pasien_id`) REFERENCES `pasien` (`id`),
  ADD CONSTRAINT `fk_kunjungan_pengguna` FOREIGN KEY (`didaftarkan_oleh`) REFERENCES `pengguna` (`id`);

--
-- Constraints for table `kunjungan_layanan`
--
ALTER TABLE `kunjungan_layanan`
  ADD CONSTRAINT `fk_kunjungan_layanan_kunjungan` FOREIGN KEY (`kunjungan_id`) REFERENCES `kunjungan` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `fk_kunjungan_layanan_layanan` FOREIGN KEY (`layanan_id`) REFERENCES `layanan` (`id`);

--
-- Constraints for table `pelayanan_kb`
--
ALTER TABLE `pelayanan_kb`
  ADD CONSTRAINT `fk_pelayanan_kb_metode` FOREIGN KEY (`metode_kb_id`) REFERENCES `metode_kb` (`id`),
  ADD CONSTRAINT `fk_pelayanan_kb_pemeriksaan` FOREIGN KEY (`pemeriksaan_id`) REFERENCES `pemeriksaan` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `pembelian_obat`
--
ALTER TABLE `pembelian_obat`
  ADD CONSTRAINT `fk_pembelian_pengguna` FOREIGN KEY (`dicatat_oleh`) REFERENCES `pengguna` (`id`),
  ADD CONSTRAINT `fk_pembelian_supplier` FOREIGN KEY (`supplier_id`) REFERENCES `supplier` (`id`);

--
-- Constraints for table `pemberian_imunisasi`
--
ALTER TABLE `pemberian_imunisasi`
  ADD CONSTRAINT `fk_pemberian_imunisasi_jenis` FOREIGN KEY (`jenis_imunisasi_id`) REFERENCES `jenis_imunisasi` (`id`),
  ADD CONSTRAINT `fk_pemberian_imunisasi_pemeriksaan` FOREIGN KEY (`pemeriksaan_id`) REFERENCES `pemeriksaan` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `pemeriksaan`
--
ALTER TABLE `pemeriksaan`
  ADD CONSTRAINT `fk_pemeriksaan_kunjungan` FOREIGN KEY (`kunjungan_id`) REFERENCES `kunjungan` (`id`),
  ADD CONSTRAINT `fk_pemeriksaan_pengguna` FOREIGN KEY (`diperiksa_oleh`) REFERENCES `pengguna` (`id`);

--
-- Constraints for table `pengguna`
--
ALTER TABLE `pengguna`
  ADD CONSTRAINT `fk_pengguna_peran` FOREIGN KEY (`peran_id`) REFERENCES `peran` (`id`);

--
-- Constraints for table `penyesuaian_stok`
--
ALTER TABLE `penyesuaian_stok`
  ADD CONSTRAINT `fk_penyesuaian_obat` FOREIGN KEY (`obat_id`) REFERENCES `obat` (`id`),
  ADD CONSTRAINT `fk_penyesuaian_pengguna` FOREIGN KEY (`dicatat_oleh`) REFERENCES `pengguna` (`id`);

--
-- Constraints for table `resep_obat`
--
ALTER TABLE `resep_obat`
  ADD CONSTRAINT `fk_resep_obat_obat` FOREIGN KEY (`obat_id`) REFERENCES `obat` (`id`),
  ADD CONSTRAINT `fk_resep_obat_pemeriksaan` FOREIGN KEY (`pemeriksaan_id`) REFERENCES `pemeriksaan` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `transaksi`
--
ALTER TABLE `transaksi`
  ADD CONSTRAINT `fk_transaksi_kunjungan` FOREIGN KEY (`kunjungan_id`) REFERENCES `kunjungan` (`id`),
  ADD CONSTRAINT `fk_transaksi_pengguna` FOREIGN KEY (`dicatat_oleh`) REFERENCES `pengguna` (`id`);
COMMIT;

/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
