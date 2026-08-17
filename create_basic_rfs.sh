#!/bin/bash

export WORK_DIR=$HOME/git/qemu_arm64

### 1. Create rootfs ###
mkdir -p $WORK_DIR/rootfs $WORK_DIR/iso_root
cd $WORK_DIR

# 建置 arm64 的 Debian Bookworm 基礎系統
sudo qemu-debootstrap --arch=arm64 bookworm $WORK_DIR/rootfs http://deb.debian.org/debian/

# 掛載系統目錄
sudo mount --bind /dev $WORK_DIR/rootfs/dev
sudo mount --bind /proc $WORK_DIR/rootfs/proc
sudo mount --bind /sys $WORK_DIR/rootfs/sys

# 進入 chroot
sudo chroot $WORK_DIR/rootfs /bin/bash << 'EOF'
# 設定主機名稱與套件來源
echo "custom-arm64" > /etc/hostname
apt update

# 安裝 live-boot、Linux Kernel 與 systemd
apt install -y --no-install-recommends \
    linux-image-arm64 \
    live-boot \
    systemd-sysv \
    udev \
    iproute2 \
    net-tools \
    sudo 

## Download and generate boot efi file
apt install -y grub-efi-arm64-bin grub-efi-arm64

grub-mkimage -O arm64-efi -o /BOOTAA64.EFI \
    -p "/boot/grub" \
    iso9660 fat part_gpt part_msdos normal boot linux search search_fs_file configfile test echo
##

# 設定 root 密碼為 root
echo "root:root" | chpasswd

# 清理暫存檔
apt clean
exit
EOF

# 卸載目錄
sudo umount $WORK_DIR/rootfs/sys
sudo umount $WORK_DIR/rootfs/proc
sudo umount $WORK_DIR/rootfs/dev

### 2. Generate Rootfs squashfs ###
mkdir -p $WORK_DIR/iso_root/live

sudo cp $(ls -t $WORK_DIR/rootfs/boot/vmlinuz-* | head -1) $WORK_DIR/iso_root/live/vmlinuz
sudo cp $(ls -t $WORK_DIR/rootfs/boot/initrd.img-* | head -1) $WORK_DIR/iso_root/live/initrd.img

sudo mksquashfs $WORK_DIR/rootfs $WORK_DIR/iso_root/live/filesystem.squashfs -comp xz -e boot


### 3. Create grub relate files

mkdir -p $WORK_DIR/iso_root/boot/grub
mkdir -p $WORK_DIR/iso_root/EFI/BOOT

# 建立 grub.cfg 設定檔
cat << 'EOF' > $WORK_DIR/iso_root/boot/grub/grub.cfg
set default=0
set timeout=5

menuentry "Debian Live ARM64 (Custom RootFS)" {
    linux /live/vmlinuz boot=live console=ttyAMA0,115200 console=tty0 quiet
    initrd /live/initrd.img
}
EOF

# 生成 ARM64 的 GRUB EFI 執行檔 => from rootfs install arm64 boot efi
sudo cp rootfs/BOOTAA64.EFI $WORK_DIR/iso_root/EFI/BOOT/BOOTAA64.EFI

# 建立 EFI 開機磁區 FAT 映像
dd if=/dev/zero of=$WORK_DIR/iso_root/boot/grub/efi.img bs=1M count=10
mkfs.vfat $WORK_DIR/iso_root/boot/grub/efi.img
mmd -i $WORK_DIR/iso_root/boot/grub/efi.img ::/EFI
mmd -i $WORK_DIR/iso_root/boot/grub/efi.img ::/EFI/BOOT
mcopy -i $WORK_DIR/iso_root/boot/grub/efi.img $WORK_DIR/iso_root/EFI/BOOT/BOOTAA64.EFI ::/EFI/BOOT/BOOTAA64.EFI
mv efi.img iso_root/boot/grub/efi.img

# Create flash files
cp /usr/share/qemu-efi-aarch64/QEMU_EFI.fd ./flash0.img
truncate -s 64M flash0.img
qemu-img create -f raw flash1.img 64M

### 4. Pack iso files ###

cd $WORK_DIR
xorriso -as mkisofs \
  -r -V "DEBIAN_LIVE" \
  -o debian-custom-arm64.iso \
  -e boot/grub/efi.img \
  -no-emul-boot \
  -isohybrid-gpt-basdat \
  iso_root/



