# Panduan Build LineageOS 20 (Android 13) untuk Redmi 9A (`dandelion` / `blossom`) di Server Linux

Panduan ini disusun untuk build **LineageOS 20 (Android 13)** dari source di server Linux (`x86_64`), lengkap dengan **tweak ringan untuk `dandelion`** dan pemasangan **MindTheGapps 13.0** (untuk Google Maps).

---

## 1. Spesifikasi Server yang Dibutuhkan

- **OS:** Ubuntu **22.04 LTS** (`x86_64`, paling direkomendasikan) dengan akses `sudo`
- **CPU:** Minimal 8 vCPU (16+ vCPU jauh lebih cepat; build pertama memakan 1–4 jam)
- **RAM:** Minimal **16 GB RAM** (direkomendasikan **32 GB RAM** atau 16 GB RAM + 32 GB swap)
- **Storage:** Minimal **300–350 GB SSD/NVMe kosong** (`--depth=1` tetap butuh ~120 GB source + ~120–150 GB `out/` + ~50 GB `ccache`)

> **Jika RAM server 16 GB**, buat swapfile 32 GB sebelum build agar kompilasi Java/Soong tidak kena *Out of Memory (OOM)*:
> ```bash
> sudo fallocate -l 32G /swapfile
> sudo chmod 600 /swapfile
> sudo mkswap /swapfile
> sudo swapon /swapfile
> echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab
> free -h
> ```

---

## 2. Upload File ke Server

Dari Windows (PowerShell / Git Bash) kirim seluruh folder `dandelion_buildrom` (termasuk `local_manifests/` dan `tweaks/`) ke server:

```powershell
scp -r d:\dandelion_buildrom user@IP_SERVER:~/dandelion_buildrom
```

Lalu SSH ke server:

```bash
ssh user@IP_SERVER
cd ~/dandelion_buildrom
chmod +x build_rom.sh tweaks/apply_dandelion_tweaks.sh
```

> **Catatan:** Jika script pernah dibuka/diedit di Windows dan muncul error `\r: command not found`, jalankan:
> `sed -i 's/\r$//' build_rom.sh tweaks/*.sh local_manifests/*.xml`

---

## 3. Jalankan Build (Wajib via `tmux`)

Selalu jalankan di dalam `tmux` atau `screen` agar build tidak berhenti saat koneksi SSH putus:

```bash
sudo apt-get update && sudo apt-get install -y tmux
tmux new -s rombuild
```

Di dalam sesi `tmux`:

```bash
cd ~/dandelion_buildrom
./build_rom.sh
```

### Opsi Tambahan `build_rom.sh`

- Batasi jumlah thread compile jika RAM 16 GB:
  ```bash
  ./build_rom.sh --jobs 6
  ```
- Build tanpa modifikasi tweak (pure tree bawaan):
  ```bash
  ./build_rom.sh --no-tweaks
  ```
- Rebuild setelah source sudah ter-sync:
  ```bash
  ./build_rom.sh --skip-deps --skip-sync
  ```
- Bersihkan output sebelum rebuild:
  ```bash
  ./build_rom.sh --skip-deps --skip-sync --clean
  ```

Keluar sementara dari `tmux`: tekan **`Ctrl+B`**, lepas, lalu tekan **`D`**. Masuk lagi: `tmux attach -t rombuild`.

---

## 4. Langkah Manual (Jika Tidak Pakai Script)

```bash
mkdir -p ~/android/lineage-20/.repo/local_manifests
cd ~/android/lineage-20
repo init -u https://github.com/LineageOS/android.git -b lineage-20.0 --git-lfs --depth=1

cp ~/dandelion_buildrom/local_manifests/lineage-20.xml .repo/local_manifests/blossom.xml
repo sync -c --no-clone-bundle --no-tags -j8

# Opsional: terapkan tweak ringan dandelion
bash ~/dandelion_buildrom/tweaks/apply_dandelion_tweaks.sh ~/android/lineage-20

export USE_CCACHE=1
export CCACHE_EXEC=/usr/bin/ccache
ccache -M 50G

source build/envsetup.sh
breakfast blossom userdebug
mka bacon -j$(nproc)
```

---

## 5. Lokasi Output & Cara Flash (ROM + MindTheGapps 13.0)

Jika build sukses, file hasil compile berada di:

```text
~/android/lineage-20/out/target/product/blossom/
├── lineage-20.0-YYYYMMDD-UNOFFICIAL-blossom.zip
├── boot.img
├── recovery.img
└── dtbo.img
```

### Siapkan Paket GApps Paling Ringan
Unduh **`MindTheGapps-13.0.0-arm64-*.zip`** (paket GApps paling minimal dan direkomendasikan LineageOS 20).

### Urutan Flash ke Redmi 9A (`dandelion`)

> **Peringatan:** Bootloader harus sudah **Unlocked**, dan backup semua data penting terlebih dahulu.

1. Masuk mode **Fastboot** (`Power + Volume Down`), lalu flash recovery:
   ```bash
   fastboot flash recovery recovery.img
   fastboot reboot recovery
   ```
   *(Jika tidak otomatis masuk recovery, tahan `Power + Volume Up` saat reboot).*
2. Di Recovery:
   - Pilih **Factory Reset -> Format Data / Factory Reset** (wajib untuk instalasi pertama kali).
   - Pilih **Apply Update -> Apply from ADB**, lalu sideload ROM:
     ```bash
     adb sideload lineage-20.0-*-UNOFFICIAL-blossom.zip
     ```
3. **Reboot ke Recovery** lagi (**Advanced -> Reboot to recovery**), lalu pilih **Apply Update -> Apply from ADB** dan sideload GApps:
   ```bash
   adb sideload MindTheGapps-13.0.0-arm64-*.zip
   ```
4. Pilih **Reboot System Now**.

---

## 6. Checklist Optimasi Setelah Masuk Android

Agar sesuai dengan 3 skenario pemakaianmu (**sleepcall Discord**, **Maps + BT TWS + NewTube**, dan **baterai awet**):

1. **Discord (wajib untuk sleepcall berjam-jam):**
   - Buka **Settings -> Apps -> Discord -> App battery usage -> Unrestricted**.
2. **NewTube:**
   - Paksa format video ke **AVC (H.264)** dan batasi resolusi maksimal **480p** (atau putar mode background audio saat di jalan agar CPU Cortex-A53 tidak berat *software decode* VP9).
3. **Google Maps:**
   - Unduh **Offline Maps** area perjalananmu, dan matikan tampilan satelit / 3D buildings.
4. **Play Store & Google:**
   - Ubah Play Store **Auto-update apps -> Don't auto-update apps**, dan matikan fitur background yang tidak dipakai (*Usage & diagnostics*, *Google Backup*, *Location History*).

---

## 7. Troubleshooting Umum

| Masalah | Penyebab & Solusi |
|---|---|
| Build berhenti mendadak / `Killed` / `java.lang.OutOfMemoryError` | RAM + swap habis saat compile `soong` / `metalava` / `javac`. Tambah swap 32 GB dan jalankan ulang dengan `--skip-deps --skip-sync --jobs 4`. |
| `repo sync` error `429 Too Many Requests` / timeout | Terlalu banyak koneksi paralel ke GitHub. Jalankan ulang dengan `--sync-jobs 4`. |
| Error `Please tell me who you are` saat `repo init` | `git config --global user.name` dan `user.email` belum diset (script sudah otomatis isi default jika kosong). |
| `libncurses.so.5` missing di Ubuntu 24.04 | LineageOS 20 paling aman di-build di **Ubuntu 22.04 LTS**. |
