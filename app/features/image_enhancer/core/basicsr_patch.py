"""Патчи basicsr/torchvision и недостающий codeformer_arch для pip-билда."""

from __future__ import annotations

import shutil
import sys
import types
from pathlib import Path


def patch_torchvision_functional_tensor() -> None:
    """torchvision 0.20+ убрал functional_tensor — нужен для basicsr."""
    if "torchvision.transforms.functional_tensor" in sys.modules:
        return
    import torchvision.transforms.functional as _F

    _mod = types.ModuleType("torchvision.transforms.functional_tensor")
    _mod.rgb_to_grayscale = _F.rgb_to_grayscale
    sys.modules["torchvision.transforms.functional_tensor"] = _mod


def ensure_codeformer_arch(app_root: str | Path) -> None:
    """Скопировать codeformer_arch.py в basicsr, если pip-пакет его не содержит."""
    patch_torchvision_functional_tensor()
    import basicsr

    dst = Path(basicsr.__file__).resolve().parent / "archs" / "codeformer_arch.py"
    if dst.is_file():
        return

    src = Path(app_root).resolve() / "vendor" / "basicsr_archs" / "codeformer_arch.py"
    if not src.is_file():
        raise ModuleNotFoundError(
            "basicsr.archs.codeformer_arch не найден и нет vendor/basicsr_archs/codeformer_arch.py"
        )

    shutil.copy2(src, dst)
    print(f"[basicsr_patch] Installed codeformer_arch -> {dst}")


def apply_basicsr_patches(app_root: str | Path) -> None:
    """Все патчи basicsr перед загрузкой SwinIR/CodeFormer."""
    patch_torchvision_functional_tensor()
    ensure_codeformer_arch(app_root)
