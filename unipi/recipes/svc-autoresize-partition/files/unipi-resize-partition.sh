#!/bin/bash

# fail whole script on any command
set -e


grow_last_partition()
{
  PART=$(sfdisk -l "$DEVICE" | tail -1 | cut -f 1 -d " ")
  pn=$(sed -n 's/^.*\([0-9]\)$/\1/p' <<< "$PART")    #'# bad syntax highlight

  # Logical MBR partitions (number > 4) cannot grow past their extended
  # container: grow the container (p4) to the end of the medium first,
  # then the logical fills to the container limit.
  if [ "$pn" -gt 4 ]; then
    sfdisk --no-reread --wipe never --no-tell-kernel -N 4 "$DEVICE" <<< "4:size=+"
  fi

  # expand last partition to max value (size=+)
  sfdisk --no-reread --wipe never --no-tell-kernel -N "$pn" "$DEVICE" <<< "$pn:size=+"
  # update the list of partitions in the kernel
  partx -u "$DEVICE"
  # resize the filesystem of the last partition to its maximum size
  # (online resize; no need to reboot). Strict on failure: a failed
  # resize leaves the unit enabled, so it retries on the next boot —
  # every step here is idempotent, so the retry is safe.
  fstype="$(lsblk -n -o FSTYPE "$PART")"
  case "$fstype" in
    ext4)
      resize2fs "$PART" || { echo "resize2fs failed on $PART; partition grown, fs unchanged — will retry next boot" >&2; exit 1; }
      ;;
    btrfs)
      btrfs filesystem resize max / || { echo "btrfs resize failed; partition grown, fs unchanged — will retry next boot" >&2; exit 1; }
      ;;
    "")
      # Legitimate on products with a bare last partition: growing the
      # partition table is the whole job there.
      echo "last partition has no filesystem; partition table grown only" >&2
      ;;
    *)
      echo "unsupported filesystem '$fstype' on $PART; partition grown, fs left as-is" >&2
      exit 1
      ;;
  esac
}

create_partition()
{
    pn="$1"
    size="$2"
    if sfdisk -l "$DEVICE" | grep -qv "^${DEVICE}p${pn}"; then
        size=${size:+size=$size}
        sfdisk --no-reread --no-tell-kernel -W always --append "$DEVICE" <<< "$pn:type=83,$size"
        partx -a "${DEVICE}p${pn}" "$DEVICE"
    fi
}

disable_service()
{
  # disable the systemd service
  if systemctl -q is-enabled unipi-resize-partition; then
    systemctl disable unipi-resize-partition
  fi
}


DEVICE=$(lsblk -pno pkname,MOUNTPOINT | awk '($2=="/") { print $1;}')  #'
if ! [ -b "$DEVICE" ]; then
    rootdev=$(awk '($2=="/") { print $1;}' /proc/mounts)   #'
    DEVICE=$(lsblk -no pkname -p "$rootdev")
fi
#echo $DEVICE
if ! [ -b "$DEVICE" ]; then
    echo "Cannot determine root block device." >&2
    exit 1
fi

case "$1" in
  create_partition)
      create_partition "$2" "$3"
      disable_service
      ;;
  grow_last_partition)
      grow_last_partition
      disable_service
      ;;
  *)
      echo
      echo "Usage:  $0 [grow_last_partition | create_partition]"
      echo
      echo "  to extend last partition to the end of storage"
      echo "  or to add new partition over the free space of storage"
      echo
      ;;
esac
