# Viettel vGP-42X6V1 OpenWrt (Working GPON O5 + Wi-Fi 6 + Hardware PPE Offload)

Firmware OpenWrt (Linux `6.18.64`) hoàn chỉnh cho router quang **Viettel vGP-42X6V1** (SoC **Airoha EN7523 / EN7529CT**, **Micron 256 MiB SPI-NAND**, quang **EN7571**, Wi-Fi 6 **MediaTek MT7916AN**).

> **Verified on real Viettel FTTH hardware (Huawei `HWTC` OLT)**: GPON **O5 (`2488/1244 Mbps`)**, OMCI operational, PPPoE VLAN 35 với **Airoha Hardware PPE Offload** (`~254 Mbps` single-stream HTTPS, ping `~26 ms`), Wi-Fi 6 2.4 GHz + 5 GHz (tự trích xuất và nạp năng EEPROM RF gốc từ NAND ngay lần boot đầu tiên), và lưu cấu hình vĩnh viễn trên `/overlay` JFFS2.

---

## Điểm mới ở `v1.1.1` / What's New in `v1.1.1`

- **Không còn MAC cá nhân nhúng trong ảnh**: đã xoá 3 thuộc tính `mac-address` khỏi board DTS (wifi, ethernet-port@0, gdm1) và build lại DTB + FIT. Ảnh phát hành giờ dùng chung cho mọi máy, không chứa MAC/SN của bất kỳ unit nào.
- **Tự khôi phục MAC từ U-Boot env khi boot**: script `files/99-mac-from-uboot` (uci-defaults) cài `/usr/sbin/mac-from-uboot` + `/etc/init.d/mac-from-uboot` (START=11, chạy trước `S20network`), đọc `ethaddr` trong phân vùng `bootloader` (offset `0x7c000`):
  - `eth0`, `lan1..lan4`, bridge `br-lan` = `ethaddr`
  - `pon0` = `ethaddr + 1`
  - Wi-Fi 2.4G = MAC trong factory EEPROM; BSSID 5 GHz vẫn sinh từ `eth0` trong `rc.local` (như v1.1.0)
- **Yêu cầu**: U-Boot phải có `ethaddr` hợp lệ (`setenv ethaddr ...; saveenv`). Nếu thiếu, script thoát im lặng và `eth0` sẽ nhận MAC random mỗi lần boot (hành vi mặc định của driver Airoha).
- Kernel, initramfs cpio, squashfs options và các thành phần v1.1.0 giữ nguyên; chỉ thêm script MAC và rebuild DTB/rootfs/FIT.

## Điểm mới ở `v1.1.0` / What's New in `v1.1.0`

- **Sáng Wi-Fi 6 khoẻ ngay từ lần boot đầu tiên**: tự trích xuất 4096-byte Factory RF EEPROM từ `reservearea` (`0x4c000`) và nạp lại `mt7915e.ko` ngay trong lần khởi động đầu (+18~21 dB so với EEPROM mặc định, không cần reboot lần 2), tắt `eBF` tránh lỗi trượt Block-Ack trên iPhone và tự sinh BSSID riêng cho 5 GHz từ MAC máy.
- **Bật sẵn Airoha Hardware PPE Flow Offloading (`flow_offloading_hw=1`)**: đẩy luồng NAT + PPPoE VLAN 35 xuống bằng phần cứng FoE (`16.896 entries`) của chip EN7523, giảm tải CPU gần như về `0%`.
- **Tối ưu nhân RPS/RFS + IRQ Affinity (chỉ Ethernet) + TCP PPPoE MTU Probing**: tích hợp sẵn `/usr/sbin/tune-net-irq.sh` và `/etc/sysctl.d/99-network-opt.conf` chia đều tải mạng/Wi-Fi lên 2 nhân ARM.
- **Tự động bật `wan.auto='1'` ("Bring up on boot")**: người dùng vào LuCI chỉ cần điền tài khoản/mật khẩu PPPoE và bấm **Save & Apply** là router tự quay số ngay và tự kết nối lại sau mỗi lần mất điện.

---

## Tính năng hoạt động / Verified Working Features

- **GPON / xPON (EN7571 BOSA @ I2C `0x70`)**:
  - Bật sẵn `i2c-mt7621` (`1fbf8000.i2c0`), `en7571` BOB (`0x07050701`), `TxSD` & `TGEN` calibration, `xpon0`, và `xpon-diag` (`Sirherobrine23/airoha_kernel`).
  - Tự động đọc **GPON Serial Number** & **Vendor ID** của từng máy từ phân vùng `reservearea` (`/dev/mtd9` offset `0x1402bc`), giữ nguyên `EquipmentId=vGP-42X6V1`, `HWVer=VGP42X6M001`, `SWVer=1.3.02.250508`, `OMCC=0xa0`.
  - Hỗ trợ đầy đủ `xponctl` và giao diện web **LuCI → Status → xPON**.
- **Wi-Fi 6 Dual-Band (`mt7915e` for MT7916AN)**:
  - Tự động trích xuất **4096-byte Factory RF EEPROM** từ `reservearea` (`/dev/mtd9` offset `0x4c000`, magic `0x7916`) và nạp ngay ở lần khởi động đầu.
  - `cfg80211.ko` biên dịch với `CONFIG_CFG80211_CERTIFICATION_ONUS=y` mở khoá sẵn băng tần **5 GHz** (`HE80`, kênh `149`, `24 dBm`).
  - Wi-Fi mặc định: `OpenWrt-42X6-2G` / `OpenWrt-42X6-5G` (mật khẩu tạm `12345678`, mặc định **tắt** khi build từ `files/`; đổi mật khẩu rồi mới bật).
- **Persistent Flash (`tclinux_slave` `/dev/mtd3`)**:
  - Phân vùng dành cho **Micron 256 MiB SPI-NAND** (`block 128 KiB`, `page 2048`, `OOB 128`) với `mtdsplit_fit` → `kernel` + `rootfs` (SquashFS) + `rootfs_data` (`/overlay` JFFS2 ~21.5 MiB).
- **Hardware PPE Offload, Firewall & Switching**:
  - `mt7530-mmio` DSA 4 cổng LAN Gigabit (`lan1`–`lan4`), `fw4` (`nftables` + Hardware PPE `flags offload` + NAT masquerade + `mtu_fix`).

---

## MAC address / Per-unit identifiers

| Interface | MAC source |
|---|---|
| `eth0`, `lan1..lan4`, `br-lan` | U-Boot env `ethaddr` (phân vùng `bootloader`, offset `0x7c000`) |
| `pon0` | `ethaddr + 1` |
| Wi-Fi 2.4 GHz (`phy0`) | Factory RF EEPROM (`reservearea` `0x4c000`) |
| Wi-Fi 5 GHz (`phy1`) BSSID | Local-administered, suy ra từ `eth0` trong `rc.local` |

Kiểm tra sau khi boot:
```sh
/usr/sbin/mac-from-uboot print
ip -br link show
```

---

## Tải về / Downloads

Tải các file `.bin` tại mục **[Releases](../../releases/latest)**:
- `openwrt-airoha-en7523-econet_vgp-42x6v1-initramfs-kernel.bin` — Bản chạy tạm trên RAM (dùng để boot qua U-Boot TFTP lần đầu hoặc cứu hộ).
- `openwrt-airoha-en7523-econet_vgp-42x6v1-squashfs-sysupgrade.bin` — Bản **cài đặt vĩnh viễn** vào flash (`/dev/mtd3`).

Kiểm tra SHA-256 theo file `SHA256SUMS` trong release.

---

## Hướng dẫn cài đặt / Installation Guide

### Bước 1: Chuẩn bị U-Boot
1. Kết nối UART (`115200 8N1`) và đặt IP tĩnh cho máy tính: `192.168.1.2` / `255.255.255.0`.
2. Đảm bảo đã cài U-Boot 2026.01 (hỗ trợ Micron 256 MiB SPI-NAND) và set MAC gốc (in dưới đáy router — bắt buộc từ v1.1.1):
   ```text
   setenv ethaddr XX:XX:XX:XX:XX:XX
   setenv ipaddr 192.168.1.1
   setenv serverip 192.168.1.2
   setenv bootcmd 'mtd read spi-nand0 0x88000000 0x28C0000 0x2800000; bootm 0x88000000'
   saveenv
   ```

### Bước 2: Boot bản `initramfs` qua TFTP
Chạy TFTP server trên `192.168.1.2` chứa file `initramfs-kernel.bin` (đổi tên thành `initramfs.bin`):
```text
tftpboot 0x88000000 initramfs.bin
bootm 0x88000000
```

### Bước 3: Nạp bản `squashfs-sysupgrade.bin` vĩnh viễn vào `/dev/mtd3`
Sau khi router vào OpenWrt (`192.168.1.1`), copy file `openwrt-airoha-en7523-econet_vgp-42x6v1-squashfs-sysupgrade.bin` vào `/tmp/fw.bin` (bằng `scp -O` hoặc WinSCP) rồi chạy:
```sh
mtd erase /dev/mtd3
mtd write /tmp/fw.bin /dev/mtd3
mtd verify /tmp/fw.bin /dev/mtd3
reboot
```
*(Đợi ~45–60 giây, router sẽ tự khởi động từ flash với phân vùng `/overlay` lưu vĩnh viễn ; Wi-Fi mặc định tắt khi build từ `files/` (bản release cũ vẫn bật)).*

### Bước 4: Cấu hình PPPoE (Viettel / VNPT / FPT)
1. Truy cập **`http://192.168.1.1`** (user `root`, chưa có mật khẩu — nên đặt mật khẩu ngay).
2. Vào **Network → Interfaces → `wan` → Edit**:
   - Giao diện đã gắn sẵn **`pon0.35`** (VLAN 35 cho Viettel; đổi `35` thành VLAN của nhà mạng nếu dùng mạng khác) và bật sẵn **Bring up on boot**.
   - Nhập **PAP/CHAP username** & **password** của đường truyền nhà mạng, bấm **Save** → **Save & Apply**.
3. Kiểm tra **Status → xPON** thấy `O5 (operational)` và `wan` nhận IP công cộng là xong.

---

## Sao lưu và khôi phục / Backup & Recovery

> Wi-Fi mặc định **đang tắt** khi build từ `files/` hiện tại: hãy đặt mật khẩu root và mật khẩu Wi-Fi trong LuCI rồi mới bật. (Bản release cũ vẫn bật Wi-Fi với mật khẩu mặc định.)

**Trước khi flash** (chạy trong bản initramfs): lưu `printenv` của U-Boot và dump các phân vùng ra máy tính.

```
for i in 0 1 2 3 8 9; do ssh root@192.168.1.1 "cat /dev/mtd${i}ro 2>/dev/null || cat /dev/mtd$i" > mtd$i.bin; done
sha256sum mtd*.bin
```

`reservearea` (mtd9) chứa dữ liệu riêng của từng máy (EEPROM Wi-Fi, GPON SN). Không chia sẻ và không ghi dump của máy khác vào.

**Khôi phục** (quy trình chưa được kiểm thử): boot initramfs qua TFTP, ghi lại `mtd3` bằng dump của chính máy đó (`mtd write mtd3.bin /dev/mtd3`), rồi đặt lại `bootcmd` theo `printenv` đã lưu.

---

## Cấu trúc thư mục / Repository Layout
- [`source/`](source/): Board DTS (`en7523-econet_vgp-42x6v1.dts` — không chứa MAC), cấu hình kernel (`kernel-6.18.64.config`), và bản vá `mt7915` WED (`mt7915-wed-ppe-check.patch`).
- [`files/`](files/): Các script khởi tạo:
  - `98-vgp42x6-factory-eeprom` — trích xuất RF EEPROM 4 KiB từ `reservearea` và đánh dấu nạp lại `mt7915e`.
  - `99-mac-from-uboot` — cài `mac-from-uboot` + init script lấy MAC từ U-Boot env.
  - `99-viettel-42x6-gpon` — cấu hình mạng/PPPoE mặc định và `/etc/config/xpon` (SN/VID đọc từ `reservearea`).
  - `99-network-opt.conf`, `tune-net-irq.sh` — tối ưu sysctl/RPS/IRQ.
  - `rc.local` — nạp xPON, reload mt7915e sau khi có EEPROM, Wi-Fi mặc định và BSSID 5 GHz.

### Ghi chú build v1.1.1
- FIT kernel/initrd giữ nguyên byte từ v1.1.0; DTB được decompile (`dtc`), xoá 3 `mac-address`, compile lại; FIT đóng gói lại bằng `mkimage` (cùng load/entry/hash/config).
- Rootfs SquashFS thêm `etc/uci-defaults/99-mac-from-uboot` rồi tạo lại bằng `mksquashfs4` cùng tuỳ chọn gốc (`xz`, block 256 KiB, exportable, xattrs, 64 fragments).
- Bản sysupgrade = FIT mới + zero pad tới bội 128 KiB (squashfs offset `0x5e0000`) + SquashFS mới; initramfs = FIT mới (kernel + initrd-xz + DTB).

## Credits & Upstream Sources
- Kernel & xPON/EN7571/OMCI stack: [`Sirherobrine23/airoha_kernel`](https://github.com/Sirherobrine23/airoha_kernel) & [`Sirherobrine23/airoha_builds`](https://github.com/Sirherobrine23/airoha_builds)
