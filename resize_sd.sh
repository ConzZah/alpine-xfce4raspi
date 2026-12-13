#!/bin/sh

# Author: ConzZah
# Project: alpine-xfce4raspi
# File: resize_sd.sh
# /// this firstboot script is responsible for expanding your drive to its original capacity ///

## currently supported:
## sd cards
## usb drives
## nvme drives

# NOTE: THIS SCRIPT IS ONLY INVOKED WHEN FIRSTBOOT IS ACTIVE!
# it needs to be placed in /etc/.firstboot
# and /etc/.firstboot/firstboot has to exist.

## sleep some
sleep 5

## init vars
device=""; bootpart=""

## check from where the system was started,
## and change $device and $part vars
bootpart="$(mount| grep '/boot'| cut -d ' ' -f 1)"

## check if alpine booted from sd or nvme
printf '%s\n' "$bootpart"| grep -qE 'mmcblk0|nvme0' && {
device="$(printf '%s\n' "$bootpart"| sed 's#p1$##')"
part2="p2"
}

## check if alpine booted from sda1
## (this would be a usb stick on raspi, and the norm for x86 on non-nvme drives)
[ -z "$device" ] && printf '%s\n' "$bootpart"| grep -q 'sda1' && {
device="$(printf '%s\n' "$bootpart"| sed 's#1$##')"
part2="2"
}

## if $device is still empty, we fucked up.
[ -z "$device" ] && exit 1

## strip '/dev/' from $device
device_name="$(printf '%s\n' "$device"| sed 's#/dev/##g')"

## get the total $device_size in bytes
device_size="$(lsblk -b| grep -m1 "$device_name"| tr -s ' '| cut -d ' ' -f 4)"

## check if $device_size is the same as in '/etc/.firstboot/last_device_size'.
## if it is, there is nothing more to be done here.
[ -f "/etc/.firstboot/last_device_size" ] && \
[ "$(cat "/etc/.firstboot/last_device_size")" = "$device_size" ] && exit 0

## if '/etc/.firstboot/last_device_size' doesn't exist,
## write $device size to it and continue
[ ! -f "/etc/.firstboot/last_device_size" ] && \
printf '%s\n' "$device_size" > "/etc/.firstboot/last_device_size"

### get the first sector of the 2nd partiton (sectors are apparently always 512 bytes in linux)
p2_start="$(fdisk -l -o Device,Start "${device}"| grep "${device}${part2}" | tr -s ' '| cut -d ' ' -f 2)"

### repartition/expand sdcard with fdisk
(
echo d # delete partition
echo 2 # partition number
echo n # create partition
echo p # Primary partition
echo 2 # Partition number (2nd)
echo "$p2_start" # First sector of 2nd partition ( everything below this is the first partition, which we don't want to overwrite. )
echo "" # Last sector of 2nd (on no input, fdisk defaults to whatever the last sector is automagically)
echo w # Write changes to device
) | fdisk "$device"

## run partprobe to tell the kernel that the tables have turned
partprobe

## run resize2fs
resize2fs -f "${device}${part2}"

## remove the firstboot flag, but not this script,
## so the user can upgrade to a larger sdcard / usb drive by setting the flag again
rm -f '/etc/.firstboot/firstboot'

reboot
