#!/usr/bin/env python3
"""
Memperbaiki pemanggil AppRoutes lama -> baru (rute flat) di seluruh lib/.

Jalankan dari ROOT proyek Flutter:
    python perbaiki_rute.py            # pratinjau (daftar perubahan, file tidak diubah)
    python perbaiki_rute.py --jalankan # tulis perubahan

Contoh:
    AppRoutes.toAdminPasienAlergi(id)                -> AppRoutes.toAdminAlergi(pasienId: id)
    AppRoutes.toAdminPasienAlergiShow(id, nama)      -> AppRoutes.toAdminAlergiShow(id, nama)
    AppRoutes.toAdminPasienKehamilan(id)             -> AppRoutes.toAdminKehamilan(pasienId: id)
    AppRoutes.toAdminPasienRiwayat(id)               -> AppRoutes.toAdminRiwayatPasien(pasienId: id)
    AppRoutes.toBidanPemeriksaanResepCreate(pId)     -> AppRoutes.toBidanResepCreate(pemeriksaanId: pId)
    AppRoutes.toStafTransaksiStruk(id)               -> AppRoutes.toStafStruk(transaksiId: id)
Aman dijalankan berulang (panggilan yang sudah berbentuk baru dilewati).
"""
import os, re, sys

JALANKAN = '--jalankan' in sys.argv

# nama lama -> (nama baru, nama parameter bernama untuk argumen PERTAMA bila fungsi cuma menerima 1 argumen, atau None)
FUNGSI = {}
for R in ('Admin', 'Bidan', 'Staf'):
    FUNGSI[f'to{R}PasienAlergi']       = (f'to{R}Alergi',        'pasienId')
    FUNGSI[f'to{R}PasienAlergiCreate'] = (f'to{R}AlergiCreate',  'pasienId')
    FUNGSI[f'to{R}PasienAlergiShow']   = (f'to{R}AlergiShow',    None)
    FUNGSI[f'to{R}PasienAlergiEdit']   = (f'to{R}AlergiEdit',    None)
    FUNGSI[f'to{R}PasienRiwayat']      = (f'to{R}RiwayatPasien', 'pasienId')
    FUNGSI[f'to{R}PasienKehamilan']    = (f'to{R}Kehamilan',     'pasienId')
for nama, baru in (('Resep', 'Resep'), ('Imunisasi', 'Imunisasi')):
    FUNGSI[f'toBidanPemeriksaan{nama}']       = (f'toBidan{baru}',       'pemeriksaanId')
    FUNGSI[f'toBidanPemeriksaan{nama}Create'] = (f'toBidan{baru}Create', 'pemeriksaanId')
    FUNGSI[f'toBidanPemeriksaan{nama}Show']   = (f'toBidan{baru}Show',   None)
    FUNGSI[f'toBidanPemeriksaan{nama}Edit']   = (f'toBidan{baru}Edit',   None)
FUNGSI['toBidanPemeriksaanKbShow']   = ('toBidanKbShow',   None)
FUNGSI['toBidanPemeriksaanKbCreate'] = ('toBidanKbCreate', 'pemeriksaanId')
FUNGSI['toBidanPemeriksaanKbEdit']   = ('toBidanKbEdit',   None)
FUNGSI['toStafKunjunganLayanan']       = ('toStafKunjunganLayanan',       'kunjunganId')
FUNGSI['toStafKunjunganLayananCreate'] = ('toStafKunjunganLayananCreate', 'kunjunganId')
FUNGSI['toStafTransaksiStruk']         = ('toStafStruk',                  'transaksiId')

# konstanta yang berganti nama
KONSTANTA = {}
for r in ('admin', 'bidan', 'staf'):
    R = r.capitalize()
    KONSTANTA.update({f'{r}PasienAlergi': f'{r}Alergi', f'{r}PasienAlergiCreate': f'{r}AlergiCreate',
                      f'{r}PasienAlergiShow': f'{r}AlergiShow', f'{r}PasienAlergiEdit': f'{r}AlergiEdit',
                      f'{r}PasienRiwayat': f'{r}RiwayatPasien', f'{r}PasienKehamilan': f'{r}Kehamilan'})
for n in ('Resep', 'Imunisasi'):
    for sfx in ('', 'Create', 'Show', 'Edit'):
        KONSTANTA[f'bidanPemeriksaan{n}{sfx}'] = f'bidan{n}{sfx}'
for sfx in ('Show', 'Create', 'Edit'):
    KONSTANTA[f'bidanPemeriksaanKb{sfx}'] = f'bidanKb{sfx}'
KONSTANTA['stafTransaksiStruk'] = 'stafStruk'

def pisah_argumen(teks):
    """Pisahkan argumen tingkat-atas (peka kurung/tanda kutip)."""
    hasil, dalam, awal, kutip = [], 0, 0, None
    for i, ch in enumerate(teks):
        if kutip:
            if ch == kutip and teks[i - 1] != '\\':
                kutip = None
        elif ch in '\'"':
            kutip = ch
        elif ch in '([{':
            dalam += 1
        elif ch in ')]}':
            dalam -= 1
        elif ch == ',' and dalam == 0:
            hasil.append(teks[awal:i]); awal = i + 1
    hasil.append(teks[awal:])
    return [a.strip() for a in hasil if a.strip()]

def cari_tutup(s, buka):
    dalam, kutip = 0, None
    for i in range(buka, len(s)):
        ch = s[i]
        if kutip:
            if ch == kutip and s[i - 1] != '\\':
                kutip = None
        elif ch in '\'"':
            kutip = ch
        elif ch == '(':
            dalam += 1
        elif ch == ')':
            dalam -= 1
            if dalam == 0:
                return i
    return -1

POLA = re.compile(r'AppRoutes\.(' + '|'.join(sorted(FUNGSI, key=len, reverse=True)) + r')\(')

def ubah(teks):
    keluar, pos, n = [], 0, 0
    while True:
        m = POLA.search(teks, pos)
        if not m:
            keluar.append(teks[pos:]); break
        buka = m.end() - 1
        tutup = cari_tutup(teks, buka)
        if tutup < 0:
            keluar.append(teks[pos:]); break
        nama = m.group(1)
        baru, param = FUNGSI[nama]
        args = pisah_argumen(teks[buka + 1:tutup])
        if param and len(args) == 1 and ':' not in args[0].split('(')[0]:
            args = [f'{param}: {args[0]}']
        keluar.append(teks[pos:m.start()] + f'AppRoutes.{baru}(' + ', '.join(args) + ')')
        pos = tutup + 1
        n += 1
    return ''.join(keluar), n

POLA_KONST = re.compile(r'AppRoutes\.(' + '|'.join(sorted(KONSTANTA, key=len, reverse=True)) + r')\b(?!\()')

if not os.path.isdir('lib'):
    sys.exit('Jalankan dari root proyek Flutter (folder yang berisi lib/).')

total_f = total_k = 0
for akar, _, files in os.walk('lib'):
    for f in sorted(files):
        if not f.endswith('.dart') or f in ('app_routes.dart',):
            continue
        p = os.path.join(akar, f)
        s = open(p, encoding='utf-8', newline='').read()
        t, n = ubah(s)
        t, k = POLA_KONST.subn(lambda m: f'AppRoutes.{KONSTANTA[m.group(1)]}', t)
        if n or k:
            print(f'  {p}: {n} pemanggilan, {k} konstanta')
            total_f += n; total_k += k
            if JALANKAN:
                open(p, 'w', encoding='utf-8', newline='').write(t)
print(f'\nTotal: {total_f} pemanggilan fungsi, {total_k} konstanta.' + ('' if JALANKAN else '  (pratinjau; tambahkan --jalankan)'))
if JALANKAN:
    print('Selesai. Jalankan: flutter analyze')