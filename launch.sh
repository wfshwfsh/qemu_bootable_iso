#!/bin/bash

qemu-system-aarch64 \
  -M virt \
  -cpu cortex-a57 \
  -m 2048 \
  -smp 2 \
  -drive file=./flash0.img,format=raw,if=pflash,readonly=on \
  -drive file=./flash1.img,format=raw,if=pflash \
  -drive file=debian-custom-arm64.iso,id=cdrom,if=none,media=cdrom \
  -device virtio-scsi-pci,id=scsi0 \
  -device scsi-cd,drive=cdrom,bootindex=1 \
  -netdev user,id=net0 \
  -device virtio-net-pci,netdev=net0 \
  -nographic

