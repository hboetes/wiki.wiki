Adjusted after quite a bit of testing from https://kowalski7cc.xyz/blog/systemd-boot-fedora-32/
And I'm still working on some details, for example: fwupd might not work, I have no way to test it.
If you find improvements, please let me know. Pull requests are best.

## systemd-boot
For many years, GRUB has been the default manager of every Linux distribution. This was until systemd-boot was created, which makes the setup a lot easier and more secure. It's just not integrated into the installers.

This guide helps you set it up on the new Fedora 40

## **Disclaimer**
I am not responsible for bricked computers, system instabilities, dead cats, thermonuclear war, or if you get fired because you lost important work.

Please make a backup of your device and/or of the data, and make sure you have a rescue USB stick available. Do some research if you have any concerns about steps documented in this guide. Consider practicing this procedure on a virtual machine.

You have a working system right now, there is no need to modify it. I had to reinstall twice before I got all details working.

## Do some checks before you begin
Every BIOS is different, so make sure you can find the settings for:
- secure boot
- uefi

Check that you are running using EFI. To do that, you can use the following one-liner, if the output is "EFI", you're good to go with this guide.

```bash
root@localhost-live:~# test -d /sys/firmware/efi && echo EFI || echo Legacy
```


## Disable Secure Boot
With the command `sbctl status` you can test if "secure boot" is enabled. If it is enabled, reboot and go into the bios settings and disable secure boot.

Once you have systemd-boot working, you can set up secure boot with [`sbctl`](https://github.com/Foxboron/sbctl), but that's outside the scope of this article.

## Unmount `/boot`
The /boot partition is no longer needed.

You can use your favorite editor to edit `/etc/fstab`:

```bash
root@localhost-live:~# cp /etc/fstab /etc/fstab.bak
root@localhost-live:~# mg /etc/fstab
```

Edit these line:
```
UUID=xxxx-xxxx    /boot/efi    vfat    umask=0077,shortname=winnt 0 2
UUID=yyyy-yyyy    /boot        ext4    defaults                   1 2
```
to:
```
UUID=xxxx-xxxx    /boot/efi         vfat    umask=0077,shortname=winnt 0 2
# UUID=yyyy-yyyy    /boot      ext4    defaults                   1 2
```

If you edited correctly, you should be able to run the following commands:

```bash
root@localhost-live:~# umount /boot/efi
root@localhost-live:~# umount /boot
root@localhost-live:~# mkdir /boot/efi
root@localhost-live:~# mount /boot/efi
```

## Install `systemd-boot`

Now you have to create a folder in the ESP directory with the machine-id in the name

```bash
root@localhost-live:~# mkdir /boot/efi/$(cat /etc/machine-id)
```

### Remove GRUB related packages and config files.
You need to remove GRUB from DNF's protected packages before you can uninstall them.

```bash
root@localhost-live:~# rm /etc/dnf/protected.d/{grub,shim}*
root@localhost-live:~# dnf remove -y grubby grub2\* memtest86\*
root@localhost-live:~# rm -rf /boot/grub2
root@localhost-live:~# rm -rf /boot/loader
root@localhost-live:~# dnf install -y systemd-boot-unsigned sdubby
```

This file contains the options which will be passed to the kernel at boot time.
```bash
root@localhost-live:~# cat /proc/cmdline | cut -d ' ' -f 2- | tee /etc/kernel/cmdline
```

This file contains the settings for the kernel-installer.
```bash
root@localhost-live:~# echo -e 'BOOT_ROOT=/boot/efi\nlayout=bls' > /etc/kernel/install.conf
```

You can skip this if you really want a rescue image, I use a boot USB if I need to rescue things, it also saves a lot of space on the `/efi` partition.
```bash
root@localhost-live:~# echo dracut_rescue_image=no > /etc/dracut.conf.d/99-rescue.conf
```

Install the actual bootloader.
```bash
root@localhost-live:~# bootctl install
```

The kernel rpms install the kernel image in `/lib/modules/$(uname -r)`, and `kernel-install` puts them in the right place for the bootloader to find them, and sets up a bootloader file in `/boot/efi/loader/entries`.

```bash
root@localhost-live:~# kernel-install -v add $(uname -r) /lib/modules/$(uname -r)/vmlinuz
root@localhost-live:~# dnf reinstall kernel-core
```

## Change some useful settings:
This is not strictly necessary, but nice to have/know about. The file `/efi/loader/loader.conf` contains the settings for the bootloader. Especially, setting the timeout to something else than 0 is useful. check `man loader.conf` for details.
```bash
root@localhost-live:~# cat /boot/efi/loader/loader.conf
timeout 5
console-mode keep
```

And by editing `/etc/kernel/cmdline` you can affect the generated boot entries in `/boot/efi/loader/entries` in the `options` line. Be careful here. These entries will end up in `/proc/cmdline`.
```bash
root@localhost-live:~# cat /boot/efi/loader/entries/2afb3b8938a147c883226360efa9ca5e-6.8.7-300.fc40.x86_64.conf
# Boot Loader Specification type#1 entry
# File created by /usr/lib/kernel/install.d/90-loaderentry.install (systemd 255.4-1.fc40)
title      Fedora Linux 40 (Sway)
version    6.8.7-300.fc40.x86_64
machine-id 2afb3b8938a147c883226360efa9ca5e
sort-key   fedora
options    root=UUID=6dc41445-98b6-4e64-a50d-a54746d379b0 ro rootflags=subvol=root rhgb quiet systemd.machine_id=2afb3b8938a147c883226360efa9ca5e
linux      /2afb3b8938a147c883226360efa9ca5e/6.8.7-300.fc40.x86_64/linux
initrd     /2afb3b8938a147c883226360efa9ca5e/6.8.7-300.fc40.x86_64/initrd
```

For example, I always add `selinux=0 vconsole.font=ter-u24b` to `/etc/kernel/cmdline`. And since the entries are easy to edit files, you don't have to reinstall the kernel, you can add your favorite options to those files as well.

### Remove The old efi grub boot entries:
```bash
root@localhost-live:~# efibootmgr
BootCurrent: 0001
Timeout: 0 seconds
BootOrder: 0001,0003,0002,0000
Boot0000* UiApp	FvVol(7cb8bdc9-f8eb-4f34-aaea-3ee4af6516a1)/FvFile(462caa21-7614-4503-836e-8ab6f4662331)
Boot0001* Linux Boot Manager	HD(1,GPT,ca7c5d30-5ef2-4001-8ef1-dfdf57892f8a,0x800,0x12c000)/\EFI\systemd\systemd-bootx64.efi
Boot0002* UEFI Misc Device	PciRoot(0x0)/Pci(0x2,0x3)/Pci(0x0,0x0){auto_created_boot_option}
Boot0003* Fedora	HD(1,GPT,ca7c5d30-5ef2-4001-8ef1-dfdf57892f8a,0x800,0x12c000)/\EFI\fedora\shimx64.efi
```

The `systemd-boot` manager is `Linux Boot Manager` and grub is `Fedora`, which in this case is entry `0003`. The command to remove it is:

```bash
root@localhost-live:~# efibootmgr -b3 -B
BootCurrent: 0001
Timeout: 0 seconds
BootOrder: 0001,0002,0000
Boot0000* UiApp	FvVol(7cb8bdc9-f8eb-4f34-aaea-3ee4af6516a1)/FvFile(462caa21-7614-4503-836e-8ab6f4662331)
Boot0001* Linux Boot Manager	HD(1,GPT,ca7c5d30-5ef2-4001-8ef1-dfdf57892f8a,0x800,0x12c000)/\EFI\systemd\systemd-bootx64.efi
Boot0002* UEFI Misc Device	PciRoot(0x0)/Pci(0x2,0x3)/Pci(0x0,0x0){auto_created_boot_option}
```

**Don't be overzealous and leave the other entries in place. If you want to clean up, do it from the BIOS.**


## Overview

This is what your `/boot/efi` partition should look like, if it's not, you probably missed something.

```bash
root@it1notebook ~ #  find /boot/efi
/boot/efi
/boot/efi/BOOT/EFI
/boot/efi/BOOT/EFI/BOOT
/boot/efi/BOOT/EFI/BOOT/BOOTIA32.EFI
/boot/efi/BOOT/EFI/BOOT/BOOTX64.EFI
/boot/efi/BOOT/EFI/BOOT/fbia32.efi
/boot/efi/BOOT/EFI/BOOT/fbx64.efi
/boot/efi/BOOT/EFI/fedora
/boot/efi/BOOT/EFI/fedora/grub.cfg
/boot/efi/BOOT/EFI/fedora/BOOTIA32.CSV
/boot/efi/BOOT/EFI/fedora/BOOTX64.CSV
/boot/efi/BOOT/EFI/fedora/gcdia32.efi
/boot/efi/BOOT/EFI/fedora/gcdx64.efi
/boot/efi/BOOT/EFI/fedora/grubia32.efi
/boot/efi/BOOT/EFI/fedora/grubx64.efi
/boot/efi/BOOT/EFI/fedora/mmia32.efi
/boot/efi/BOOT/EFI/fedora/mmx64.efi
/boot/efi/BOOT/EFI/fedora/shim.efi
/boot/efi/BOOT/EFI/fedora/shimia32.efi
/boot/efi/BOOT/EFI/fedora/shimx64.efi
/boot/efi/BOOT/EFI/systemd
/boot/efi/BOOT/EFI/systemd/systemd-bootx64.efi
/boot/efi/BOOT/EFI/Linux
/boot/efi/System
/boot/efi/System/Library
/boot/efi/System/Library/CoreServices
/boot/efi/System/Library/CoreServices/SystemVersion.plist
/boot/efi/loader
/boot/efi/loader/entries
/boot/efi/loader/entries/3d79327f45274fd183a1048a539b36bd-6.8.7-300.fc40.x86_64.conf
/boot/efi/loader/entries/3d79327f45274fd183a1048a539b36bd-6.8.5-301.fc40.x86_64.conf
/boot/efi/loader/loader.conf
/boot/efi/loader/entries.srel
/boot/efi/loader/random-seed
/boot/efi/mach_kernel
/boot/efi/3d79327f45274fd183a1048a539b36bd
/boot/efi/3d79327f45274fd183a1048a539b36bd/6.8.7-300.fc40.x86_64
/boot/efi/3d79327f45274fd183a1048a539b36bd/6.8.7-300.fc40.x86_64/initrd
/boot/efi/3d79327f45274fd183a1048a539b36bd/6.8.7-300.fc40.x86_64/linux
/boot/efi/3d79327f45274fd183a1048a539b36bd/6.8.5-301.fc40.x86_64
/boot/efi/3d79327f45274fd183a1048a539b36bd/6.8.5-301.fc40.x86_64/initrd
/boot/efi/3d79327f45274fd183a1048a539b36bd/6.8.5-301.fc40.x86_64/linux
```


## Let's reboot
Now you should be able to reboot. Do double-check if you really didn't see the grub boot menu and really saw the systemd-boot manager, which looks a lot like this:

![image](https://github.com/hboetes/wiki/assets/2285225/f3771fc5-7194-4255-8746-79c55838c1af)

After which you can verify the output of `bootctl`:

```bash
root@localhost-live:~# bootctl
System:
      Firmware: UEFI 2.70 (EDK II 1.00)
 Firmware Arch: x64
   Secure Boot: disabled
  TPM2 Support: no
  Measured UKI: no
  Boot into FW: supported

Current Boot Loader:
      Product: systemd-boot 255.4-1.fc40
     Features: ✓ Boot counting
               ✓ Menu timeout control
               ✓ One-shot menu timeout control
               ✓ Default entry control
               ✓ One-shot entry control
               ✓ Support for XBOOTLDR partition
               ✓ Support for passing random seed to OS
               ✓ Load drop-in drivers
               ✓ Support Type #1 sort-key field
               ✓ Support @saved pseudo-entry
               ✓ Support Type #1 devicetree field
               ✓ Enroll SecureBoot keys
               ✓ Retain SHIM protocols
               ✓ Menu can be disabled
               ✓ Boot loader sets ESP information
          ESP: /dev/disk/by-partuuid/ca7c5d30-5ef2-4001-8ef1-dfdf57892f8a
         File: └─/EFI/systemd/systemd-bootx64.efi
```

## Some house cleaning

There are some leftovers produced by grub which can be removed

### Some leftover files.

```bash
root@localhost-live:~# updatedb; locate grub
/boot/efi/EFI/fedora/grub.cfg
/boot/efi/EFI/fedora/grubia32.efi
/boot/efi/EFI/fedora/grubx64.efi
/etc/grub.d
/etc/default/grub
/etc/grub.d/35_fwupd
/usr/lib/python3.12/site-packages/sos/report/plugins/grub.py
/usr/lib/python3.12/site-packages/sos/report/plugins/grub2.py
/usr/lib/python3.12/site-packages/sos/report/plugins/__pycache__/grub.cpython-312.opt-1.pyc
/usr/lib/python3.12/site-packages/sos/report/plugins/__pycache__/grub.cpython-312.pyc
/usr/lib/python3.12/site-packages/sos/report/plugins/__pycache__/grub2.cpython-312.opt-1.pyc
/usr/lib/python3.12/site-packages/sos/report/plugins/__pycache__/grub2.cpython-312.pyc
/usr/lib64/python3.12/site-packages/pyanaconda/modules/storage/bootloader/grub2.py
/usr/lib64/python3.12/site-packages/pyanaconda/modules/storage/bootloader/__pycache__/grub2.cpython-312.opt-1.pyc
/usr/lib64/python3.12/site-packages/pyanaconda/modules/storage/bootloader/__pycache__/grub2.cpython-312.pyc
/usr/sbin/grubby
/usr/share/augeas/lenses/dist/grub.aug
/usr/share/augeas/lenses/dist/grubenv.aug
```

You can test if the file belongs to a package:
```bash
root@localhost-live:~# rpm -qf /usr/sbin/grubby
sdubby-1.0-8.fc40.noarch
```
So that's not the real `grubby`, but the fake one which we installed before. We want to keep it.

```bash
root@localhost-live:~# rpm -qf /boot/efi/EFI/fedora/grubia32.efi
file /boot/efi/EFI/fedora/grubia32.efi is not owned by any package
```

That means it can safely be removed. And the same goes for all the other files matching grub in /boot/efi

```bash
root@localhost-live:~# find /boot/efi -name '*grub*'  -delete
```

The same goes for these:
```bash
root@localhost-live:~# rm -rf /etc/grub.d /etc/default/grub
```

## fwupd
`fwupd` is the magnificent tool that can upgrade your firmwares.
Check if `fwupd` can find the `/boot/efi` partition by running: `fwupdmgr refresh`.
If you get this `WARNING: UEFI ESP partition not detected or configured` follow this howto: https://github.com/fwupd/fwupd/wiki/PluginFlag:esp-not-found


## Use the old /boot partition to increase the size of /boot/efi
This might be a bit more tricky and it's really not necessary, so be careful or simply skip this part. All you get is a 1Gb extra to a partition that doesn't need it.

### Install fatresize
```bash
root@localhost-live:~#  dnf install fatresize
```

### Remove the  /boot partition
```
root@localhost-live:~#  fdisk /dev/sda

Welcome to fdisk (util-linux 2.40.2).
Changes will remain in memory only, until you decide to write them.
Be careful before using the write command.

This disk is currently in use - repartitioning is probably a bad idea.
It's recommended to umount all file systems, and swapoff all swap
partitions on this disk.


Command (m for help): p

Disk /dev/sda: 8 GiB, 8589934592 bytes, 16777216 sectors
Disk model: VBOX HARDDISK
Units: sectors of 1 * 512 = 512 bytes
Sector size (logical/physical): 512 bytes / 512 bytes
I/O size (minimum/optimal): 512 bytes / 512 bytes
Disklabel type: gpt
Disk identifier: 16C5BD30-388C-4A30-B512-E1DC2C638CA0

Device       Start      End  Sectors  Size Type
/dev/sda1     2048  1230847  1228800  600M EFI System
/dev/sda2  1230848  3327999  2097152    1G Linux extended boot
/dev/sda3  3328000 16775167 13447168  6.4G Linux filesystem

Command (m for help):

root@localhost-live:~#  umount /dev/sda1
root@localhost-live:~#  umount /dev/sda2
root@localhost-live:~#  fdisk /dev/sda

Welcome to fdisk (util-linux 2.40.2).
Changes will remain in memory only, until you decide to write them.
Be careful before using the write command.

This disk is currently in use - repartitioning is probably a bad idea.
It's recommended to umount all file systems, and swapoff all swap
partitions on this disk.


Command (m for help): p

Disk /dev/sda: 8 GiB, 8589934592 bytes, 16777216 sectors
Disk model: VBOX HARDDISK
Units: sectors of 1 * 512 = 512 bytes
Sector size (logical/physical): 512 bytes / 512 bytes
I/O size (minimum/optimal): 512 bytes / 512 bytes
Disklabel type: gpt
Disk identifier: 16C5BD30-388C-4A30-B512-E1DC2C638CA0

Device       Start      End  Sectors  Size Type
/dev/sda1     2048  1230847  1228800  600M EFI System
/dev/sda2  1230848  3327999  2097152    1G Linux extended boot
/dev/sda3  3328000 16775167 13447168  6.4G Linux filesystem

Command (m for help): d
Partition number (1-3, default 3): 2

Partition 2 has been deleted.

Command (m for help): d
Partition number (1,3, default 3): 1

Partition 1 has been deleted.

Command (m for help): n
Partition number (1,2,4-128, default 1): 1
First sector (34-16777182, default 2048):
Last sector, +/-sectors or +/-size{K,M,G,T,P} (2048-3327999, default 3327999):

Created a new partition 1 of type 'Linux filesystem' and of size 1.6 GiB.
Partition #1 contains a vfat signature.

Do you want to remove the signature? [Y]es/[N]o: n

Command (m for help): t
Partition number (1,3, default 3): 1
Partition type or alias (type L to list all): L
  1 EFI System                     C12A7328-F81F-11D2-BA4B-00A0C93EC93B
  [Snip: and a lot more output]
Partition type or alias (type L to list all): 1

Changed type of partition 'Linux filesystem' to 'EFI System'.

Command (m for help): p
Disk /dev/sda: 8 GiB, 8589934592 bytes, 16777216 sectors
Disk model: VBOX HARDDISK
Units: sectors of 1 * 512 = 512 bytes
Sector size (logical/physical): 512 bytes / 512 bytes
I/O size (minimum/optimal): 512 bytes / 512 bytes
Disklabel type: gpt
Disk identifier: 16C5BD30-388C-4A30-B512-E1DC2C638CA0

Device       Start      End  Sectors  Size Type
/dev/sda1     2048  3327999  3325952  1.6G EFI System
/dev/sda3  3328000 16775167 13447168  6.4G Linux filesystem

Command (m for help):

All unwritten changes will be lost, do you really want to quit? (y/n)n


Command (m for help): w

The partition table has been altered.
Syncing disks.

root@localhost-live:~# fdisk -s /dev/sda1
1662976
root@localhost-live:~# fatresize -s 1662976k /dev/sda1
fatresize 1.1.0 (20240717)
part(start=2048, end=3327999, length=3325952)
root@localhost-live:~# mount /dev/sda1
root@localhost-live:~# reboot
```

And there you have it, and hopefully you didn't brick your system.
