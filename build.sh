#!/usr/bin/env bash
set -e

sudo rm -rf /usr/share/dotnet /opt/ghc /usr/local/share/boost /usr/local/lib/android /usr/share/swift
sudo apt-get update
sudo apt-get install -y aria2 unzip zip p7zip-full e2fsprogs python3 openssl openjdk-11-jre-headless wget curl jq
mkdir -p ~/work/tools ~/work/src ~/work/extracted ~/work/out
cd ~/work/tools

PD_URL=$(curl -s https://github.com | jq -r '.assets[] | select(.name | test("linux_amd64.tar.gz")) | .browser_download_url')
wget -q "$PD_URL" -O pd.tar.gz && tar -xzf pd.tar.gz

MAGISK_URL=$(curl -s https://github.com | jq -r '.assets[] | select(.name | test("Magisk-v.*\\.apk$")) | .browser_download_url')
wget -q "$MAGISK_URL" -O magisk.apk
unzip -p magisk.apk lib/x86_64/libmagiskboot.so > magiskboot

git clone --depth=1 https://github.com -b lineage-18.1 otatools_bin
git clone --depth=1 https://github.com -b lineage-18.1 otatools_key
cp otatools_bin/linux-x86/bin/delta_generator .
cp -r otatools_bin/linux-x86/lib64 .
cp otatools_bin/common/framework/signapk.jar .
cp otatools_key/target/product/security/testkey.x509.pem otatools_key/target/product/security/testkey.pk8 .
chmod +x delta_generator magiskboot payload-dumper-go

cd ~/work/src
aria2c -x 16 -s 16 -k 1M -o rom.zip "https://sourceforge.net"
unzip -q rom.zip -d ~/work/orig_zip
~/work/tools/payload-dumper-go -o ~/work/extracted ~/work/orig_zip/payload.bin
gh release download Vanguard-X-Gaming -R "3starbuster/android_rosemary_meowX" -p "Image.gz-dtb" -O ~/work/src/Image.gz-dtb

cd ~/work/extracted
~/work/tools/magiskboot unpack boot.img
cp ~/work/src/Image.gz-dtb kernel
~/work/tools/magiskboot repack boot.img boot_new.img
mv boot_new.img boot.img
rm -f kernel ramdisk.cpio dtb extra

mkdir -p ~/work/mnt_sys ~/work/mnt_ven
e2fsck -fy ~/work/extracted/system.img || true
resize2fs ~/work/extracted/system.img 3200M
sudo mount -o loop,rw ~/work/extracted/system.img ~/work/mnt_sys

mkdir -p ~/work/fw && cd ~/work/fw
sudo cp ~/work/mnt_sys/system/framework/framework.jar .
unzip -q framework.jar "classes*.dex"
python3 - << 'EOF'
import glob, hashlib, zlib
for dex_path in glob.glob("classes*.dex"):
    data = bytearray(open(dex_path, "rb").read())
    if b"com.tencent.ig" in data:
        data = data.replace(b"com.tencent.ig", b"com.tencent.xx")
        data[12:32] = hashlib.sha1(data[32:]).digest()
        data[8:12] = (zlib.adler32(data[12:]) & 0xffffffff).to_bytes(4, "little")
        open(dex_path, "wb").write(data)
EOF
zip -0 -u framework.jar classes*.dex
sudo cp framework.jar ~/work/mnt_sys/system/framework/framework.jar
sudo chmod 0644 ~/work/mnt_sys/system/framework/framework.jar
sudo chown root:root ~/work/mnt_sys/system/framework/framework.jar

SYS_PROP=$(sudo find ~/work/mnt_sys -maxdepth 3 -name "build.prop" | head -n 1)
sudo sed -i 's/^ro.crdroid.version=.*/ro.crdroid.version=7.40/g' "$SYS_PROP"
sudo sed -i 's/^ro.crdroid.display.version=.*/ro.crdroid.display.version=7.40-Vanguard-X/g' "$SYS_PROP"
sudo sed -i 's/^ro.crdroid.maintainer=.*/ro.crdroid.maintainer=BuSter/g' "$SYS_PROP"
sudo sed -i 's/^ro.build.user=.*/ro.build.user=BuSter/g' "$SYS_PROP"
sudo sed -i 's/^ro.build.host=.*/ro.build.host=Vanguard-X/g' "$SYS_PROP"
sudo sed -i 's/^ro.build.tags=.*/ro.build.tags=release-keys/g' "$SYS_PROP"
sudo sed -i 's/^ro.build.type=.*/ro.build.type=user/g' "$SYS_PROP"
sudo sed -i 's/^ro.build.version.security_patch=.*/ro.build.version.security_patch=2026-12-05/g' "$SYS_PROP"
sudo tee -a "$SYS_PROP" > /dev/null << 'EOF'

ro.product.model=M2101K7BI
ro.product.system.model=M2101K7BI
media.stagefright.enable-record=true
debug.stagefright.ccodec=1
ro.vendor.audio.recording.hd=false
persist.dbg.ims_volte_enable=1
persist.dbg.volte_avail_ovr=1
persist.dbg.vt_avail_ovr=1
persist.dbg.wfc_avail_ovr=1
debug.sf.latch_unsignaled=1
debug.sf.disable_backpressure=1
debug.sf.enable_gl_backpressure=0
renderthread.skia.reduceopstasksplitting=true
dalvik.vm.heapmaxfree=16m
ro.lmk.kill_heaviest_task=false
EOF

CHANGELOG_FILE=$(sudo find ~/work/mnt_sys -name "Changelog.txt" | head -n 1)
if [ -n "$CHANGELOG_FILE" ]; then
  cat << 'EOF' > /tmp/new_changelog.txt
====================================
     crDroid v7.40 - Vanguard X
     Maintainer: BuSter
====================================

[ Kernel: Vanguard X Gaming (4.14.186+) ]
* Compiled with AOSP Clang 12.0.5 (-O3, ARMv8.2-A+crypto+dotprod, Cortex-A76 tuned)
* Link-Time Dead Code & Data Elimination + Jump Label Static Branching
* 1000Hz Kernel Timer (HZ=1000) & Full Preemptible Kernel (PREEMPT)
* CPU Spectre/Meltdown Mitigations Disabled (mitigations=off) for Maximum Throughput
* MediaTek EAS + FPSGO v3 + Touch Boost (MTK_PERFMGR_TOUCH_BOOST) + I/O Boost
* Scheduler Autogroup Enabled & Power-Efficient Workqueues Disabled
* Deadline Default I/O Scheduler & Stripped Kernel Debug/Audit/Log Overhead
* Native ZRAM zstd Compression + F2FS zstd Compression + ARM64 CE Crypto
* TCP BBR Congestion Control + Fair Queue (FQ) Packet Scheduler + TTL/HL Target
* Integrated Latest KernelSU-Next (Legacy) & WireGuard 4.14 Backport

[ ROM & Device Fixes ]
* Removed OnePlus 8 Pro Spoof (Native Xiaomi Redmi Note 10S / 60 FPS Extreme)
* Unlocked Full 33W Fast Charging (LN8000 Charge Pump Thermal Lock)
* Enabled Native ViLTE / IMS Carrier Video Calling
* iPhone-Style Screen Recording (44.1kHz Clean Internal Audio, Hardware AVC)
* Pre-Tuned 1GB zstd ZRAM, BBR + FQ + ECN + TFO Networking & LMK Protection

EOF
  sudo cat "$CHANGELOG_FILE" >> /tmp/new_changelog.txt
  sudo cp /tmp/new_changelog.txt "$CHANGELOG_FILE"
  sudo chmod 0644 "$CHANGELOG_FILE"
fi

sudo umount ~/work/mnt_sys
e2fsck -fy ~/work/extracted/system.img || true
resize2fs -M ~/work/extracted/system.img

e2fsck -fy ~/work/extracted/vendor.img || true
resize2fs ~/work/extracted/vendor.img 1200M
sudo mount -o loop,rw ~/work/extracted/vendor.img ~/work/mnt_ven

VEN_PROP=$(sudo find ~/work/mnt_ven -maxdepth 2 -name "build.prop" | head -n 1)
sudo tee -a "$VEN_PROP" > /dev/null << 'EOF'
ro.product.vendor.model=M2101K7BI
ro.vendor.audio.recording.hd=false
persist.dbg.ims_volte_enable=1
persist.dbg.volte_avail_ovr=1
persist.dbg.vt_avail_ovr=1
persist.dbg.wfc_avail_ovr=1
EOF

sudo find ~/work/mnt_ven -name "*audio_policy*.xml" -exec sed -i 's/samplingRates="48000"/samplingRates="44100,48000"/g' {} + || true

VEN_RC=$(sudo find ~/work/mnt_ven/etc/init -name "init*.rc" | head -n 1)
sudo tee -a "$VEN_RC" > /dev/null << 'EOF'

on property:sys.boot_completed=1
    chmod 0644 /sys/class/power_supply/battery/charge_control_limit
    write /sys/class/power_supply/battery/charge_control_limit 0
    chmod 0444 /sys/class/power_supply/battery/charge_control_limit
    write /sys/class/power_supply/battery/fast_charge_current 6000000
    write /sys/class/power_supply/battery/thermal_input_current 3000000
    write /sys/class/power_supply/ln8000/hv_charge_enable 1
    write /proc/sys/vm/swappiness 40
    write /proc/sys/net/core/default_qdisc fq
    write /proc/sys/net/ipv4/tcp_congestion_control bbr
    write /proc/sys/net/ipv4/tcp_fastopen 3
EOF

sudo umount ~/work/mnt_ven
e2fsck -fy ~/work/extracted/vendor.img || true
resize2fs -M ~/work/extracted/vendor.img

cd ~/work/extracted
PARTS=$(ls *.img | sed 's/.img$//' | paste -sd ":" -)
IMAGES=$(ls *.img | paste -sd ":" -)

LD_LIBRARY_PATH=~/work/tools/lib64 ~/work/tools/delta_generator \
  --out_file=~/work/orig_zip/payload.bin \
  --partition_names="$PARTS" \
  --new_partitions="$IMAGES"

python3 - << 'EOF'
import hashlib, base64, os
payload_path = os.path.expanduser("~/work/orig_zip/payload.bin")
payload = open(payload_path, "rb").read()
file_hash = base64.b64encode(hashlib.sha256(payload).digest()).decode()
file_size = len(payload)
meta_size = int.from_bytes(payload[12:20], "big") + 24
meta_hash = base64.b64encode(hashlib.sha256(payload[:meta_size]).digest()).decode()
props = f"FILE_HASH={file_hash}\nFILE_SIZE={file_size}\nMETADATA_HASH={meta_hash}\nMETADATA_SIZE={meta_size}\n"
open(os.path.expanduser("~/work/orig_zip/payload_properties.txt"), "w").write(props)
print(props)
EOF

cd ~/work/orig_zip
zip -0 -r ~/work/unsigned.zip .
OUT_ZIP=~/work/out/crDroidAndroid-11.0-Vanguard-X-rosemary-v7.40-BuSter.zip
java -Xmx4096m -jar ~/work/tools/signapk.jar -w ~/work/tools/testkey.x509.pem ~/work/tools/testkey.pk8 ~/work/unsigned.zip "$OUT_ZIP"

gh release delete Vanguard-X-crDroid-7.40 -y || true
gh release create Vanguard-X-crDroid-7.40 "$OUT_ZIP" \
  --title "crDroid v7.40 - Vanguard X (Built by BuSter)" \
  --notes "crDroid 7.40 Vanilla R-Vendor (MIUI 12.5.16.0) | Pre-baked 4.14.186-Vanguard-X-Gaming (-O3 Cortex-A76, KernelSU-Next, WireGuard) | Native Xiaomi Redmi Note 10S PUBG Identity (No 90 FPS Spoof) | Full 33W Fast Charge | ViLTE | Clean 44.1kHz Screen Recording"
