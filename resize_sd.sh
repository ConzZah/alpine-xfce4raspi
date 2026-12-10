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

## set default $disk and $part vars
disk="${disk:-/dev/mmcblk0}"
part1="p1"
part2="p2"

## check from where the system was started, 
## and change $disk and $part vars
bootpart="$(mount| grep '/boot'| cut -d ' ' -f 1)"


## check if alpine booted from sd
## (in this case, don't do anything since that's the default)
printf '%s\n' "$bootpart"| grep -q 'mmcblk0' && :


## check if alpine booted from nvme
printf '%s\n' "$bootpart"| grep -q 'nvme0' && {
disk="$(printf '%s\n' "$bootpart"| sed 's#p1$##')"

## check if on x86, because in this case $part2 needs to actually be 'p3' since partition 2 is swap
[ "$(uname -m)" = "x86_64" ] && part2="p3"
}


## check if alpine booted from sda1
## (this would be a usb stick on raspi, and the norm for x86 on non-nvme drives)
printf '%s\n' "$bootpart"| grep -q 'sda1' && {
disk="$(printf '%s\n' "$bootpart"| sed 's#1$##')"
part1="1"
part2="2"

## check if on x86, because in this case $part2 needs to actually be '3' since partition 2 is swap
[ "$(uname -m)" = "x86_64" ] && part2="3"
}


### get the first sector of the 2nd partiton so we don't hardcode any values
p2_start="$(fdisk -l| grep "${disk}${part2}" | tr -s ' '| cut -d ' ' -f 2)"

### repartition/expand sdcard with fdisk
(
echo d # delete partition 
echo 2 # partition number 
echo n # create partition 
echo p # Primary partition   
echo 2 # Partition number (2nd)
echo "$p2_start" # First sector of 2nd partition ( everything below this is the first partition, which we don't want to overwrite. )
echo "" # Last sector of 2nd (on no input, fdisk defaults to whatever the last sector is automagically)
echo w # Write changes to disk
) | fdisk "$disk"

## run partprobe to tell the kernel that the tables have turned
partprobe

## run resize2fs
resize2fs -f "${disk}${part2}"

## remove the firstboot flag, but not this script, 
## so the user can upgrade to a larger sdcard / usb drive by setting the flag again
rm -f '/etc/.firstboot/firstboot'
reboot
