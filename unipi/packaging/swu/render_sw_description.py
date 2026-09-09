#!/usr/bin/env python3
"""Render SWUpdate sw-description, clearfs.sh, and uboot sw-description.

Reads rugix-bsp.toml (including its [packaging.swu] table) + sfdisk partition
dump and produces the files that make-swu.sh assembles into .swu containers.
"""

from __future__ import annotations

import argparse
import json
import tomllib
from dataclasses import dataclass
from pathlib import Path
from typing import Any

from jinja2 import Environment, FileSystemLoader


@dataclass
class SwuPartition:
    number: int
    name: str
    fs_type: str
    device: str
    filename: str
    image: str


@dataclass
class SwuUbootImage:
    filename: str
    source_path: str
    device: str
    offset: str


@dataclass
class SfdiskPartition:
    start: int
    size: int | None
    ptype: str
    bootable: bool


@dataclass
class SfdiskTable:
    label: str
    device: str
    partitions: list[SfdiskPartition]


@dataclass
class SwuManifest:
    partitions: list[SwuPartition]
    uboot_images: list[SwuUbootImage]
    rootfs_partition: int | None
    has_uboot: bool


def load_toml(path: Path) -> dict[str, Any]:
    with open(path, "rb") as f:
        return tomllib.load(f)


def load_json(path: Path) -> dict[str, Any]:
    with open(path) as f:
        return json.load(f)


def parse_sfdisk(sfdisk_data: dict[str, Any]) -> SfdiskTable:
    pt = sfdisk_data["partitiontable"]
    partitions = [
        SfdiskPartition(
            start=p["start"],
            size=p.get("size"),
            ptype=p.get("type", ""),
            bootable=p.get("bootable", False),
        )
        for p in pt["partitions"]
    ]
    return SfdiskTable(
        label=pt["label"],
        device=pt.get("device", ""),
        partitions=partitions,
    )


def generate_sfdisk_table(sfdisk: SfdiskTable, mmcdev: str) -> str:
    """Generate an sfdisk-format partition table for clearfs.sh.

    The last partition's size is replaced with $((FULL_SIZE-start)) so it
    fills the target device regardless of eMMC capacity.
    """
    lines = [f"label: {sfdisk.label}", f"device: {mmcdev}", "unit: sectors", ""]

    for i, part in enumerate(sfdisk.partitions):
        node = f"{mmcdev}p{i + 1}"

        if i == len(sfdisk.partitions) - 1:
            size_str = f"$((FULL_SIZE-{part.start}))"
        else:
            size_str = str(part.size or 0)

        entry = f"{node} : start= {part.start}, size= {size_str}, type={part.ptype}"
        if part.bootable:
            if sfdisk.label == "gpt":
                entry += ', attrs="LegacyBIOSBootable"'
            else:
                entry += ", bootable"
        lines.append(entry)

    return "\n".join(lines) + "\n"


def map_partitions(
    bsp_partitions: list[dict[str, Any]], mmcdev: str
) -> tuple[list[SwuPartition], int | None]:
    """Map BSP partitions to SWU partition entries.

    Returns the list and the 1-based number of the rootfs partition (ext4
    with root='system'), or None if not found.
    """
    partitions: list[SwuPartition] = []
    rootfs_partition: int | None = None

    for i, part in enumerate(bsp_partitions):
        number = i + 1
        fs_type = part.get("filesystem", {}).get("type", "ext4")
        swu_fs = "vfat" if fs_type == "fat32" else fs_type
        root = part.get("root", "")

        partitions.append(
            SwuPartition(
                number=number,
                name=part.get("name", f"partition-{number}"),
                fs_type=swu_fs,
                device=f"{mmcdev}p{number}",
                filename=f"partition-{number}.{swu_fs}.gz",
                image=f"partition-{number}.img",
            )
        )

        if root == "system" and fs_type == "ext4":
            rootfs_partition = number

    return partitions, rootfs_partition


def map_uboot_images(
    raw_blobs: list[dict[str, Any]], mmcdev: str
) -> list[SwuUbootImage]:
    """Map BSP raw_blobs to SWU uboot image entries."""
    images: list[SwuUbootImage] = []
    for blob in raw_blobs:
        file_path = blob["file"]
        # Strip "roots/system/" prefix → rootfs tar path
        if file_path.startswith("roots/system/"):
            source_path = file_path[len("roots/system/") :]
        else:
            source_path = file_path
        images.append(
            SwuUbootImage(
                filename=Path(file_path).name,
                source_path=source_path,
                device=mmcdev,
                offset=blob["offset"],
            )
        )
    return images


def render_templates(
    *,
    env: Environment,
    version: str,
    platform_name: str,
    hardware_compatibility: list[str],
    partitions: list[SwuPartition],
    uboot_images: list[SwuUbootImage],
    mmcdev: str,
    sfdisk_table_str: str,
) -> tuple[str, str, str | None]:
    """Render sw-description, clearfs.sh, and optionally sw-uboot-description."""
    sw_desc = env.get_template("sw-description.j2").render(
        version=version,
        platform_name=platform_name,
        hardware_compatibility=hardware_compatibility,
        partitions=partitions,
    )

    clearfs = env.get_template("clearfs.sh.j2").render(
        mmcdev=mmcdev,
        platform_name=platform_name,
        sfdisk_table=sfdisk_table_str,
    )

    sw_uboot: str | None = None
    if uboot_images:
        sw_uboot = env.get_template("sw-uboot.j2").render(
            version=version,
            platform_name=platform_name,
            hardware_compatibility=hardware_compatibility,
            uboot_images=uboot_images,
        )

    return sw_desc, clearfs, sw_uboot


def manifest_to_dict(m: SwuManifest) -> dict[str, Any]:
    return {
        "partitions": [p.__dict__ for p in m.partitions],
        "uboot_images": [u.__dict__ for u in m.uboot_images],
        "rootfs_partition": m.rootfs_partition,
        "has_uboot": m.has_uboot,
    }


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Render SWUpdate description files from rugix build output."
    )
    parser.add_argument("--bsp", required=True, help="Path to bsp/rugix-bsp.toml")
    parser.add_argument("--platform-name", required=True, help="SWU platform node name (e.g. edge)")
    parser.add_argument("--sfdisk", required=True, help="Path to sfdisk -d --json output")
    parser.add_argument("--build-info", required=True, help="Path to system-build-info.json")
    parser.add_argument("--outdir", required=True, help="Output directory")
    args = parser.parse_args()

    bsp = load_toml(Path(args.bsp))
    sfdisk_data = load_json(Path(args.sfdisk))
    build_info = load_json(Path(args.build_info))

    layout = bsp["image"]["layout"]
    bsp_partitions = layout.get("partitions", [])
    raw_blobs = layout.get("raw_blobs", [])

    swu_meta = bsp.get("packaging", {}).get("swu", {})
    mmcdev = swu_meta.get("mmcdev", "")
    platform_name = args.platform_name
    hw_compat = swu_meta.get("hardware_compatibility", ["1.0"])

    if not mmcdev:
        raise SystemExit("error: [packaging.swu].mmcdev not set in rugix-bsp.toml")
    version = build_info.get("release", {}).get("version", "undefined")

    partitions, rootfs_partition = map_partitions(bsp_partitions, mmcdev)
    uboot_images = map_uboot_images(raw_blobs, mmcdev)
    sfdisk = parse_sfdisk(sfdisk_data)
    sfdisk_table_str = generate_sfdisk_table(sfdisk, mmcdev)

    tpl_dir = Path(__file__).parent / "templates"
    env = Environment(
        loader=FileSystemLoader(str(tpl_dir)),
        trim_blocks=True,
        lstrip_blocks=True,
    )

    sw_desc, clearfs, sw_uboot = render_templates(
        env=env,
        version=version,
        platform_name=platform_name,
        hardware_compatibility=hw_compat,
        partitions=partitions,
        uboot_images=uboot_images,
        mmcdev=mmcdev,
        sfdisk_table_str=sfdisk_table_str,
    )

    outdir = Path(args.outdir)
    outdir.mkdir(parents=True, exist_ok=True)

    (outdir / "sw-description").write_text(sw_desc)
    (outdir / "clearfs.sh").write_text(clearfs)
    if sw_uboot:
        (outdir / "sw-uboot-description").write_text(sw_uboot)

    manifest = SwuManifest(
        partitions=partitions,
        uboot_images=uboot_images,
        rootfs_partition=rootfs_partition,
        has_uboot=bool(uboot_images),
    )
    (outdir / "manifest.json").write_text(
        json.dumps(manifest_to_dict(manifest), indent=2)
    )

    print(f"rendered: sw-description, clearfs.sh{', sw-uboot-description' if sw_uboot else ''}")


if __name__ == "__main__":
    main()
