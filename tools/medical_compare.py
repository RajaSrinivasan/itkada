#!/usr/bin/env python3
"""Golden checks for NIfTI, MetaImage, NRRD, and a synthetic DICOM series.

SimpleITK writes the fixtures. adaimg reads them. Nothing here is patient data.
"""

from __future__ import annotations

import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
import SimpleITK as sitk


def volume(pixel) -> sitk.Image:
    image = sitk.Image([4, 5, 3], pixel)
    image.SetSpacing((0.5, 0.8, 1.5))
    image.SetOrigin((10.0, -2.0, 4.0))
    image.SetDirection((1, 0, 0, 0, 1, 0, 0, 0, 1))
    for z in range(3):
        for y in range(5):
            for x in range(4):
                image[x, y, z] = x + 10 * y + 100 * z
    return image


def run(adaimg: Path, args: list[str]) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [str(adaimg), *args], check=False, capture_output=True, text=True
    )


def require(completed: subprocess.CompletedProcess[str], label: str) -> str:
    if completed.returncode != 0:
        raise SystemExit(f"{label} failed: {completed.stderr.strip()}")
    return completed.stdout.strip()


def geometry(image: sitk.Image, text: str, label: str) -> None:
    size = "x".join(str(v) for v in image.GetSize())
    if size not in text:
        raise SystemExit(f"{label}: size {size} missing from {text!r}")
    for value in image.GetSpacing():
        if f"{value:.6f}" not in text:
            raise SystemExit(f"{label}: spacing {value} missing from {text!r}")


def pixels(image: sitk.Image) -> np.ndarray:
    return sitk.GetArrayFromImage(image)


def compare(name: str, left: sitk.Image, right: sitk.Image) -> None:
    a = pixels(left)
    b = pixels(right)
    if a.shape != b.shape:
        raise SystemExit(f"{name}: shape {a.shape} != {b.shape}")
    if not np.array_equal(a, b):
        raise SystemExit(f"{name}: pixel mismatch")
    if not np.allclose(left.GetSpacing(), right.GetSpacing(), rtol=0, atol=1e-5):
        raise SystemExit(f"{name}: spacing {left.GetSpacing()} != {right.GetSpacing()}")
    if not np.allclose(left.GetOrigin(), right.GetOrigin(), rtol=0, atol=1e-5):
        raise SystemExit(f"{name}: origin {left.GetOrigin()} != {right.GetOrigin()}")
    print(f"ok {name}")


def write_dicom(image: sitk.Image, folder: Path) -> None:
    folder.mkdir()
    writer = sitk.ImageFileWriter()
    writer.KeepOriginalImageUIDOn()
    for index in range(image.GetSize()[2]):
        slice_image = image[:, :, index]
        slice_image.SetMetaData("0008|0016", "1.2.840.10008.5.1.4.1.1.2")
        slice_image.SetMetaData("0008|0018", f"1.2.826.0.1.3680043.10.543.1.{index}")
        slice_image.SetMetaData("0020|000d", "1.2.826.0.1.3680043.10.543.2")
        slice_image.SetMetaData("0020|000e", "1.2.826.0.1.3680043.10.543.3")
        slice_image.SetMetaData("0020|0011", "1")
        slice_image.SetMetaData("0020|0013", str(index + 1))
        slice_image.SetMetaData("0020|0032", "\\".join(
            str(v) for v in (
                image.GetOrigin()[0],
                image.GetOrigin()[1],
                image.GetOrigin()[2] + index * image.GetSpacing()[2],
            )
        ))
        slice_image.SetMetaData("0020|0037", "1\\0\\0\\0\\1\\0")
        slice_image.SetMetaData("0018|0050", str(image.GetSpacing()[2]))
        slice_image.SetMetaData("0018|0088", str(image.GetSpacing()[2]))
        path = folder / f"slice{index}.dcm"
        writer.SetFileName(str(path))
        writer.Execute(slice_image)


def main() -> None:
    if len(sys.argv) != 2:
        raise SystemExit("usage: medical_compare.py adaimg")
    adaimg = Path(sys.argv[1]).resolve()
    source = volume(sitk.sitkUInt16)
    signed = volume(sitk.sitkInt16)
    with tempfile.TemporaryDirectory(prefix="itklib-medical-") as folder:
        root = Path(folder)
        paths = {
            "NIfTI": root / "vol.nii.gz",
            "NRRD": root / "vol.nrrd",
            "MetaImage": root / "vol.mha",
        }
        for name, path in paths.items():
            sitk.WriteImage(source, str(path))
            text = require(run(adaimg, ["identify", str(path)]), name)
            if name not in text or "UInt16" not in text or "3D" not in text:
                raise SystemExit(f"identify {name}: {text!r}")
            geometry(source, text, name)
            print(f"ok identify {name}")

        converted = root / "from-nifti.nrrd"
        require(run(adaimg, [str(paths["NIfTI"]), str(converted)]), "nii to nrrd")
        compare("nii-to-nrrd", sitk.ReadImage(str(converted)), source)

        meta = root / "from-nrrd.mha"
        require(run(adaimg, [str(paths["NRRD"]), str(meta)]), "nrrd to mha")
        compare("nrrd-to-mha", sitk.ReadImage(str(meta)), source)

        slice_path = root / "slice.png"
        require(run(adaimg, [str(paths["NIfTI"]), "-slice", "1", str(slice_path)]), "slice")
        got = sitk.ReadImage(str(slice_path), sitk.sitkUInt16)
        expect = source[:, :, 1]
        if not np.array_equal(pixels(got), pixels(expect)):
            raise SystemExit("slice pixels differ")
        print("ok slice")

        dicom = root / "dicom"
        write_dicom(signed, dicom)
        text = require(run(adaimg, ["identify", str(dicom)]), "dicom")
        if "DICOM" not in text or "Int16" not in text or "3D" not in text:
            raise SystemExit(f"identify DICOM: {text!r}")
        print("ok identify DICOM")
        nifti = root / "from-dicom.nii.gz"
        require(run(adaimg, [str(dicom), str(nifti)]), "dicom to nii")
        back = sitk.ReadImage(str(nifti))
        if back.GetSize() != signed.GetSize():
            raise SystemExit(f"dicom size {back.GetSize()} != {signed.GetSize()}")
        if not np.array_equal(pixels(back), pixels(signed)):
            raise SystemExit("dicom pixels differ")
        print("ok dicom-to-nii")
        slice_dcm = root / "dicom-slice.png"
        require(run(adaimg, [str(dicom), "-slice", "0", str(slice_dcm)]), "dicom slice")
        got = sitk.ReadImage(str(slice_dcm), sitk.sitkUInt16)
        if not np.array_equal(pixels(got), pixels(signed[:, :, 0]).astype(np.uint16)):
            raise SystemExit("dicom slice pixels differ")
        print("ok dicom slice")
    print("medical comparisons passed")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(exc, file=sys.stderr)
        sys.exit(1)
