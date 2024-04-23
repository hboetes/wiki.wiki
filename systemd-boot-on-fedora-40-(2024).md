
Adjusted after quite a bit of testing from https://kowalski7cc.xyz/blog/systemd-boot-fedora-32/

## systemd-boot

Since many years, GRUB has been the default manager of every Linux distribution. This until systemd-boot has born, allowing easier configuration and promising enhanced security for our devices.

Let's see how to install it on the new Fedora 40

## Disclaimer

I am not responsible for bricked computers, system instabilities, dead cats, thermonuclear war, or you getting fired because you lost important work.

Consider practicing this procedure on a virtual machine.

Please make a backup of your device and/or of the data, and make sure you have a rescue USB stick available. Do some research if you have any concerns about steps documented in this guide.

You have a working system right now, there is no need to modify it. YOU are choosing to make these modifications, and if you point the finger at me for messing up your device, I will laugh at you.

## Do some checks before you begin

Before doing anything, you should check that you are running using EFI.

To do that, you can use the following one-liner:

```
test -d /sys/firmware/efi && echo EFI || echo Legacy
```

If the output is "EFI", you're good to go with this guide.

## Disable secure boot
With the command `mokutil --sb-state` you can test if "secure boot" is enabled, install it with `sudo dnf install mokutil` if you don't have it. If it is enabled, reboot and go into the bios settings and disable secure boot.

Once you have systemd-boot working you can set up secure boot with [sbctl](https://github.com/Foxboron/sbctl), but that's outside of the scope of this article.


## Move ESP mount to `/efi`
First of all, we need to move the ESP partition from `/boot/efi` to `/efi`

Let's start by creating the folder for EFI mount point

```
sudo mkdir /efi
```

You can use your favorite editor to edit the `fstab` file using these commands:

```
sudo cp /etc/fstab /etc/fstab.bak
sudo mg /etc/fstab
```

Edit this line:
```
UUID=xxxx-xxxx    /boot/efi    vfat    umask=0077,shortname=winnt 0 2
```
to:
```
UUID=xxxx-xxxx    /efi    vfat    umask=0077,shortname=winnt 0 2
```


If you edited correctly, you should be able to run the following commands:

```
sudo umount /boot/efi
sudo mount /efi
```

## Install systemd-boot

The first step is to create a folder in the ESP directory with the machine-id in the name

```
sudo mkdir /efi/$(cat /etc/machine-id)
```

You need to remove GRUB from DNF's protected packages

```
sudo rm /etc/dnf/protected.d/{grub,shim}*
```

Remove GRUB related packages and then install systemd-boot.

```
sudo dnf remove -y grubby grub2\* memtest86\* && sudo rm -rf /boot/grub2 && sudo rm -rf /boot/loader
sudo dnf install -y systemd-boot-unsigned sdubby
```

The kernel rpms install the kernel image in `/lib/modules/$(uname -r)`, and `kernel-install` puts them in the right place for the bootloader to find them.

```
cat /proc/cmdline | cut -d ' ' -f 2- | sudo tee /etc/kernel/cmdline
sudo bootctl install
sudo kernel-install -v add $(uname -r) /lib/modules/$(uname -r)/vmlinuz
sudo dnf reinstall kernel-core
```

## Change some useful settings:
This is not strictly necessary, but nice to have:

```
cat /efi/loader/loader.conf
timeout 3
console-mode keep
```
And by editing `/etc/kernel/cmdline` you can affect the generated boot entries in `/efi/loader/entries`. Be careful there.

```
root@localhost-live:~# cat /efi/loader/entries/2afb3b8938a147c883226360efa9ca5e-6.8.7-300.fc40.x86_64.conf 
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

For example, I always add `selinux=0 vconsole.font=ter-u24b` to `/etc/kernel/cmdline`. And since the entries are easy to edit files you don't have to reinstall the kernel, you can add your favorite options to those files as well.


## Let's reboot
If everything worked correctly, you can reboot. Do double-check if you really didn't see the grub boot menu and really saw the systemd-boot manager, which looks a lot like it:

![image](https://github.com/hboetes/wiki/assets/2285225/f3771fc5-7194-4255-8746-79c55838c1af)

After which you can verify `bootctl` with:

```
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
     Features: \u2713 Boot counting
               \u2713 Menu timeout control
               \u2713 One-shot menu timeout control
               \u2713 Default entry control
               \u2713 One-shot entry control
               \u2713 Support for XBOOTLDR partition
               \u2713 Support for passing random seed to OS
               \u2713 Load drop-in drivers
               \u2713 Support Type #1 sort-key field
               \u2713 Support @saved pseudo-entry
               \u2713 Support Type #1 devicetree field
               \u2713 Enroll SecureBoot keys
               \u2713 Retain SHIM protocols
               \u2713 Menu can be disabled
               \u2713 Boot loader sets ESP information
          ESP: /dev/disk/by-partuuid/ca7c5d30-5ef2-4001-8ef1-dfdf57892f8a
         File: \u2514\u2500/EFI/systemd/systemd-bootx64.efi

Random Seed:
 System Token: set
       Exists: yes

Available Boot Loaders on ESP:
          ESP: /efi (/dev/disk/by-partuuid/ca7c5d30-5ef2-4001-8ef1-dfdf57892f8a)
         File: \u251c\u2500/EFI/systemd/systemd-bootx64.efi (systemd-boot 255.4-1.fc40)
               \u251c\u2500/EFI/BOOT/BOOTIA32.EFI
               \u2514\u2500/EFI/BOOT/BOOTX64.EFI (systemd-boot 255.4-1.fc40)

Boot Loaders Listed in EFI Variables:
        Title: Linux Boot Manager
           ID: 0x0001
       Status: active, boot-order
    Partition: /dev/disk/by-partuuid/ca7c5d30-5ef2-4001-8ef1-dfdf57892f8a
         File: \u2514\u2500/EFI/systemd/systemd-bootx64.efi
```

And we can remove the old grub boot entries:
```
root@localhost-live:~# efibootmgr 
BootCurrent: 0001
Timeout: 0 seconds
BootOrder: 0001,0003,0002,0000
Boot0000* UiApp	FvVol(7cb8bdc9-f8eb-4f34-aaea-3ee4af6516a1)/FvFile(462caa21-7614-4503-836e-8ab6f4662331)
Boot0001* Linux Boot Manager	HD(1,GPT,ca7c5d30-5ef2-4001-8ef1-dfdf57892f8a,0x800,0x12c000)/\EFI\systemd\systemd-bootx64.efi
Boot0002* UEFI Misc Device	PciRoot(0x0)/Pci(0x2,0x3)/Pci(0x0,0x0){auto_created_boot_option}
Boot0003* Fedora	HD(1,GPT,ca7c5d30-5ef2-4001-8ef1-dfdf57892f8a,0x800,0x12c000)/\EFI\fedora\shimx64.efi
```

The `systemd-boot` manager is `Linux Boot Manager` and grub is `Fedora`, which is entry `0003`. The command to remove it is:

```
root@localhost-live:~# efibootmgr -b3 -B
BootCurrent: 0001
Timeout: 0 seconds
BootOrder: 0001,0002,0000
Boot0000* UiApp	FvVol(7cb8bdc9-f8eb-4f34-aaea-3ee4af6516a1)/FvFile(462caa21-7614-4503-836e-8ab6f4662331)
Boot0001* Linux Boot Manager	HD(1,GPT,ca7c5d30-5ef2-4001-8ef1-dfdf57892f8a,0x800,0x12c000)/\EFI\systemd\systemd-bootx64.efi
Boot0002* UEFI Misc Device	PciRoot(0x0)/Pci(0x2,0x3)/Pci(0x0,0x0){auto_created_boot_option}
```

## Some house cleaning

There are some leftover files produced for grub which can be removed
```
root@localhost-live:~# locate grub
/efi/EFI/fedora/grub.cfg
/efi/EFI/fedora/grubia32.efi
/efi/EFI/fedora/grubx64.efi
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
```
root@localhost-live:~# rpm -qf /usr/sbin/grubby
sdubby-1.0-8.fc40.noarch
```
So that's not the real grubby, but the fake one which we installed before.

```
root@localhost-live:~# rpm -qf /efi/EFI/fedora/grubia32.efi
file /efi/EFI/fedora/grubia32.efi is not owned by any package
```

That means it can safely be removed. And the same goes for all the other files matching grub in /efi

```
root@localhost-live:~# find /efi -name '*grub*'  -delete
```

Same goes for these:
```
root@localhost-live:~# rm -rf /etc/grub.d /etc/default/grub
```

## TODO
And now I have to do some homework, because fwupd needs to be able to add boot entries indeed.
```
root@localhost-live:~# rpm -qf /etc/grub.d/35_fwupd
fwupd-1.9.16-1.fc40.x86_64
```