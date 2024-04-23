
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


## Move ESP mount to /efi
First of all, we need to move the ESP partition from `/boot/efi` to `/efi`

Let's start by creating the folder for EFI mount point

sudo mkdir /efi

You can use your favorite editor to edit the fstab file using this command:

sudo cp /etc/fstab /etc/fstab.bak # (Make a backup first if you are unsure)
sudo mg /etc/fstab

Edit this line:
```
UUID=xxxx-xxxx    /boot/efi    vfat    umask=0077,shortname=winnt 0 2
```
to:
```
UUID=xxxx-xxxx    /efi    vfat    umask=0077,shortname=winnt 0 2
```


If you edited correctly you should be able to run successfully the following commands:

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

The kernel rpms install the kernel image in `/lib/modules/$(uname -r)`, and `kernel-install` puts them in the right place.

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
And by editing `/etc/kernel/cmdline` you can affect the generated boot entries in `/efi/loader/entries`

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

For example, I always add `selinux=0 vconsole.font=ter-u24b` to /etc/kernel/cmdline. And since the entries are easy to edit files you don't have to reinstall the kernel, you can add your favorite options to those files as well.


# Let's reboot
If everything worked correctly, you can reboot with systemd-boot

After which you can verify bootctl with:

sudo bootctl