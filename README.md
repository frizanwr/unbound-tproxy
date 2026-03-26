🚀 Unbound-TPROXY
=======================================

**Unbound-TPROXY** adalah solusi modular untuk implementasi *Transparent DNS Proxy* pada sistem Linux. Project ini mengintersepsi trafik DNS (Port 53 UDP/TCP) dan mengalihkannya secara transparan ke resolver **Unbound** tanpa memerlukan konfigurasi manual di sisi klien.

* * * * *

### 📦 Dependensi Sistem

Pastikan paket-paket berikut sudah terinstal agar seluruh fungsi berjalan optimal:

-   **Unbound**: DNS Resolver utama yang mendukung fungsionalitas TPROXY.

-   **NFTables**: Framework firewall modern untuk *mangle* dan *intercept* paket.

-   **iproute2**: Manajemen policy routing (`ip rule`, `ip route`).

-   **Bash & Systemd**: Interpreter script dan manajemen service otomatis.

**Instalasi (Debian/Ubuntu):**

Bash

```
sudo apt update && sudo apt install unbound nftables iproute2 bash -y
```

* * * * *

### 📂 Struktur Project (Modular)

Project dipusatkan di `/opt/unbound-tproxy/` untuk pemisahan logika yang bersih:

-   **`bin/`** : Script utama & logika *rollback* (`unbound-tproxy.sh`).

-   **`config/`** : Pusat variabel, ID tabel, & path binary (`settings.conf`).

-   **`systemd/`** : Unit file untuk integrasi service OS.

-   **`templates/`** : Blueprint konfigurasi Unbound & NFTables rules.

* * * * *

### ⚙️ Langkah Instalasi

**1\. Clone Repository** Letakkan project di direktori standar sistem:

Bash

```
sudo git clone https://github.com/frizanwr/unbound-tproxy.git /opt/unbound-tproxy/
```

**2\. (Opsional) Konfigurasi Variabel** Sesuaikan parameter jaringan. Pastikan `TPROXY_MARK` (Desimal) selaras dengan nilai hex di `templates/unbound-tproxy.nft` (Misal: `1` = `0x1`).

Bash

```
sudo nano /opt/unbound-tproxy/config/settings.conf
```

**3\. Deploy ke Systemd** Daftarkan script ke dalam manajemen service sistem agar bisa dikelola via `systemctl`:

Bash

```
# Berikan izin eksekusi pada script utama
sudo chmod +x /opt/unbound-tproxy/bin/unbound-tproxy.sh

# Link file service ke direktori systemd
sudo ln -sf /opt/unbound-tproxy/systemd/unbound-tproxy.service /etc/systemd/system/unbound-tproxy.service

# Muat ulang konfigurasi systemd
sudo systemctl daemon-reload
```

* * * * *

### 🛰️ Alur Kerja (TPROXY Path)

Bagaimana paket DNS "dibelokkan" secara transparan?

1.  **Intercept**: Paket DNS (port 53) masuk ke server.

2.  **Mangle**: NFTables menandai paket dengan `fwmark 0x1` di tahap *prerouting*.

3.  **Routing**: Kernel mencocokkan mark tersebut dengan `ip rule`.

4.  **Redirection**: Paket diarahkan ke tabel routing 100 yang memiliki rute `local` ke loopback.

5.  **Processing**: Unbound menerima paket secara transparan dan memberikan jawaban DNS ke klien.

* * * * *

### 🚀 Panduan Penggunaan

**Manajemen Service:**

Bash

```
# Menjalankan TPROXY (Otomatis load routing, NFT, & config)
sudo systemctl start unbound-tproxy

# Menghentikan TPROXY (Pembersihan total rule & config)
sudo systemctl stop unbound-tproxy

# Mengaktifkan auto-start saat boot
sudo systemctl enable unbound-tproxy

# Melihat status service
sudo systemctl status unbound-tproxy
```

**Verifikasi Operasional:**

Bash

```
# 1. Cek Aturan NFTables (Pastikan counter paket bertambah)
sudo nft list table ip unbound_tproxy

# 2. Cek Policy Routing (IP Rule & Route Table 100)
sudo ip rule show
sudo ip route show table 100

# 3. Monitoring Log secara Real-time
sudo journalctl -u unbound-tproxy -f
```

* * * * *

### 🛡️ Keamanan & Auto-Rollback

Script ini dibangun dengan prinsip **"Fail-Safe"** menggunakan pengaman `set -euo pipefail`.

Jika terjadi kesalahan (misal: syntax error pada template Unbound), script akan mendeteksi kegagalan tersebut dan menjalankan **Auto-Rollback** secara instan:

-   Menghapus rule Firewall (NFTables).

-   Mencabut Policy Routing.

-   Menghapus file konfigurasi temporary di `/etc/unbound/`.

Hal ini menjamin jaringan Anda tetap stabil dan tidak mengalami *blackhole* DNS meskipun terjadi kesalahan konfigurasi pada sisi admin.