"""Post-install: pip-зависимости, torch, патчи basicsr, проверка моделей."""

from __future__ import annotations

import argparse
import subprocess
import sys
import time
import urllib.request
from pathlib import Path

MODEL_URLS = {
    "detection_Resnet50_Final.pth": "https://github.com/xinntao/facexlib/releases/download/v0.1.0/detection_Resnet50_Final.pth",
    "codeformer.pth": "https://github.com/sczhou/CodeFormer/releases/download/v0.1.0/codeformer.pth",
    "parsing_parsenet.pth": "https://github.com/sczhou/CodeFormer/releases/download/v0.1.0/parsing_parsenet.pth",
    "003_realSR_BSRGAN_DFOWMFC_s64w8_SwinIR-L_x4_GAN.pth": "https://github.com/JingyunLiang/SwinIR/releases/download/v0.0/003_realSR_BSRGAN_DFOWMFC_s64w8_SwinIR-L_x4_GAN.pth",
    "001_classicalSR_DF2K_s64w8_SwinIR-M_x2.pth": "https://github.com/JingyunLiang/SwinIR/releases/download/v0.0/001_classicalSR_DF2K_s64w8_SwinIR-M_x2.pth",
    "w600k_r50.onnx": "https://github.com/deepinsight/insightface/releases/download/v0.7/w600k_r50.onnx",
    "siggraph17-df00044c.pth": "https://colorizers.s3.us-east-2.amazonaws.com/siggraph17-df00044c.pth",
}

CRITICAL_MODELS = (
    "codeformer.pth",
    "detection_Resnet50_Final.pth",
    "parsing_parsenet.pth",
    "003_realSR_BSRGAN_DFOWMFC_s64w8_SwinIR-L_x4_GAN.pth",
    "001_classicalSR_DF2K_s64w8_SwinIR-M_x2.pth",
)

TORCH_VERSION = "2.5.1"
TORCHVISION_VERSION = "0.20.1"
TORCH_INDEX = {
    "cpu": "https://download.pytorch.org/whl/cpu",
    "cuda": "https://download.pytorch.org/whl/cu121",
}

PIP_RETRIES = 3
DOWNLOAD_RETRIES = 3
DOWNLOAD_TIMEOUT = 600

TORCH_FALLBACK_NOTICE = "torch_cuda_fallback.txt"
TORCH_GPU_WARNING = "torch_cuda_gpu_warning.txt"


def build_cuda_install_instructions(python_exe: str) -> str:
    py = python_exe
    return f"""Как установить PyTorch с CUDA 12.1 вручную
========================================

1. Видеокарта NVIDIA и актуальный драйвер (CUDA 12.x):
   https://www.nvidia.com/Download/index.aspx

2. Командная строка (cmd) от имени администратора:

   "{py}" -m pip install torch=={TORCH_VERSION} torchvision=={TORCHVISION_VERSION} --index-url {TORCH_INDEX['cuda']} --force-reinstall --no-warn-script-location

3. Проверка (должно вывести True):

   "{py}" -c "import torch; print('cuda_available=', torch.cuda.is_available()); print(torch.cuda.get_device_name(0) if torch.cuda.is_available() else 'no gpu')"

4. Перезапустите EdgeTools.

Альтернатива: переустановите EdgeTools и снова выберите «NVIDIA GPU + CUDA 12.1»
при стабильном интернете (скачивание ~2.5 ГБ).

Подробный лог установки: install_deps.log
"""


def write_torch_fallback_notice(
    app_dir: Path,
    log_file,
    python_exe: str,
    *,
    pip_failed: bool,
) -> None:
    if pip_failed:
        header = (
            "ВНИМАНИЕ: установлен PyTorch CPU вместо CUDA 12.1\n"
            "================================================\n\n"
            "Вы выбрали ускорение на NVIDIA GPU, но pip не смог поставить torch/torchvision "
            "с индекса cu121 (интернет, прокси, антивирус, нехватка места на диске).\n"
            "Установщик автоматически поставил CPU-сборку — Image Enhancer будет работать "
            "значительно медленнее, но приложение запустится.\n\n"
        )
    else:
        header = (
            "ВНИМАНИЕ: PyTorch CUDA установлен, но GPU не обнаружен\n"
            "=====================================================\n\n"
            "Сборка с CUDA 12.1 установлена, но torch.cuda.is_available() = False.\n"
            "Обычно это устаревший/отсутствующий драйвер NVIDIA или встроенная графика без дискретной карты.\n"
            "Пока GPU не виден системе, ускорение работать не будет.\n\n"
        )

    body = build_cuda_install_instructions(python_exe)
    text = header + body

    notice_name = TORCH_FALLBACK_NOTICE if pip_failed else TORCH_GPU_WARNING
    notice_path = app_dir / notice_name
    try:
        notice_path.write_text(text, encoding="utf-8")
        log_line(log_file, f"[OK] wrote {notice_name}")
    except OSError as exc:
        log_line(log_file, f"[WARN] could not write {notice_name}: {exc}")

    log_line(log_file, "")
    log_line(log_file, "=" * 60)
    if pip_failed:
        log_line(log_file, "ВНИМАНИЕ: PyTorch CUDA не установлен — используется CPU")
        log_line(log_file, "Image Enhancer будет медленнее. Инструкция по CUDA:")
    else:
        log_line(log_file, "ВНИМАНИЕ: PyTorch CUDA установлен, но GPU не виден драйверу")
        log_line(log_file, "Обновите драйвер NVIDIA. Инструкция:")
    for line in body.splitlines():
        log_line(log_file, line)
    log_line(log_file, "=" * 60)
    log_line(log_file, "")


def log_line(log_file, message: str) -> None:
    print(message, flush=True)
    log_file.write(message + "\n")
    log_file.flush()


def run_pip(log_file, args: list[str], cwd: Path) -> int:
    cmd = [sys.executable, "-m", "pip", *args]
    log_line(log_file, "$ " + " ".join(cmd))
    result = subprocess.run(
        cmd,
        cwd=str(cwd),
        capture_output=True,
        text=True,
        check=False,
    )
    if result.stdout:
        log_file.write(result.stdout)
        if not result.stdout.endswith("\n"):
            log_file.write("\n")
    if result.stderr:
        log_file.write(result.stderr)
        if not result.stderr.endswith("\n"):
            log_file.write("\n")
    log_file.flush()
    return result.returncode


def run_pip_retry(log_file, args: list[str], cwd: Path) -> bool:
    extra = ["--default-timeout", "180", "--retries", "5"]
    full_args = args[:]
    if full_args and full_args[0] == "install":
        full_args = ["install", *extra, *full_args[1:]]
    for attempt in range(1, PIP_RETRIES + 1):
        code = run_pip(log_file, full_args, cwd)
        if code == 0:
            return True
        log_line(log_file, f"[WARN] pip attempt {attempt}/{PIP_RETRIES} failed (code {code})")
        time.sleep(2)
    return False


def _torch_pip_args(torch_mode: str) -> list[str]:
    mode = torch_mode.lower().strip()
    if mode not in TORCH_INDEX:
        raise ValueError(f"unknown torch mode: {torch_mode}")
    return [
        "install",
        f"torch=={TORCH_VERSION}",
        f"torchvision=={TORCHVISION_VERSION}",
        "--index-url",
        TORCH_INDEX[mode],
        "--no-warn-script-location",
        "--force-reinstall",
    ]


def _run_python_check(log_file, script: str, label: str) -> bool:
    result = subprocess.run(
        [sys.executable, "-c", script],
        capture_output=True,
        text=True,
        check=False,
    )
    log_file.write(result.stdout or "")
    log_file.write(result.stderr or "")
    log_file.flush()
    if result.returncode != 0:
        log_line(log_file, f"[ERROR] check failed: {label}")
        return False
    log_line(log_file, f"[OK] check passed: {label}")
    return True


def install_dependencies(app_dir: Path, log_file, torch_mode: str) -> tuple[bool, str, bool]:
    req = app_dir / "requirements.txt"
    requested_mode = torch_mode.lower().strip()
    fell_back_to_cpu = False

    if not req.is_file():
        log_line(log_file, "[ERROR] requirements.txt not found")
        return False, torch_mode, False

    log_line(log_file, f"[python] {sys.executable}")
    log_line(log_file, f"[python] version {sys.version.split()[0]}")

    if sys.version_info[:2] != (3, 11):
        log_line(log_file, f"[ERROR] need Python 3.11.x, got {sys.version}")
        return False, torch_mode, False

    if not run_pip_retry(log_file, ["install", "--upgrade", "pip", "setuptools", "wheel"], app_dir):
        return False, torch_mode, False

    if not run_pip_retry(log_file, ["install", "-r", str(req), "--no-warn-script-location"], app_dir):
        return False, torch_mode, False

    mode = requested_mode
    log_line(log_file, f"[torch] requested mode={requested_mode}")
    log_line(log_file, f"[torch] installing mode={mode}")
    if not run_pip_retry(log_file, _torch_pip_args(mode), app_dir):
        if mode == "cuda":
            log_line(log_file, "[ERROR] pip: не удалось установить torch/torchvision с CUDA 12.1 (cu121)")
            log_line(log_file, "[WARN] автоматический переход на PyTorch CPU — ускорение GPU недоступно")
            if not run_pip_retry(log_file, _torch_pip_args("cpu"), app_dir):
                return False, mode, False
            mode = "cpu"
            fell_back_to_cpu = True
            write_torch_fallback_notice(app_dir, log_file, sys.executable, pip_failed=True)
        else:
            return False, mode, False

    if not _run_python_check(
        log_file,
        "import PySide6, psutil, pytesseract, cv2, numpy, facexlib, basicsr; print('imports_ok')",
        "core imports",
    ):
        return False, mode, fell_back_to_cpu

    if not _run_python_check(
        log_file,
        (
            "import torch; "
            "print('torch=' + torch.__version__); "
            "print('cuda_available=' + str(torch.cuda.is_available())); "
            "print('cuda_device=' + (torch.cuda.get_device_name(0) if torch.cuda.is_available() else 'none'))"
        ),
        "torch",
    ):
        return False, mode, fell_back_to_cpu

    if requested_mode == "cuda" and mode == "cuda":
        result = subprocess.run(
            [sys.executable, "-c", "import torch; raise SystemExit(0 if torch.cuda.is_available() else 2)"],
            capture_output=True,
            text=True,
            check=False,
        )
        if result.returncode != 0:
            log_line(log_file, "[WARN] PyTorch CUDA установлен, но GPU не виден (драйвер NVIDIA?)")
            write_torch_fallback_notice(app_dir, log_file, sys.executable, pip_failed=False)

    sys.path.insert(0, str(app_dir))
    try:
        from app.features.image_enhancer.core.basicsr_patch import apply_basicsr_patches

        apply_basicsr_patches(app_dir)
        log_line(log_file, "[OK] basicsr patches applied")
    except Exception as exc:
        log_line(log_file, f"[ERROR] basicsr patch failed: {exc}")
        return False, mode, fell_back_to_cpu

    enhancer_check = (
        "import sys; "
        f"sys.path.insert(0, r'{app_dir}'); "
        "from app.features.image_enhancer.core.basicsr_patch import apply_basicsr_patches; "
        f"apply_basicsr_patches(r'{app_dir}'); "
        "from basicsr.archs.codeformer_arch import CodeFormer; "
        "from basicsr.archs.swinir_arch import SwinIR; "
        "print('enhancer_stack_ok')"
    )
    if not _run_python_check(log_file, enhancer_check, "enhancer stack (CodeFormer+SwinIR)"):
        return False, mode, fell_back_to_cpu

    try:
        meta = f"mode={mode}\nrequested={requested_mode}\nfell_back_to_cpu={fell_back_to_cpu}\n"
        (app_dir / "torch_mode.txt").write_text(meta, encoding="utf-8")
    except OSError as exc:
        log_line(log_file, f"[WARN] torch_mode.txt: {exc}")

    if fell_back_to_cpu:
        log_line(log_file, "[RESULT] deps_ok_torch_cpu_fallback")
    else:
        log_line(log_file, f"[OK] Python dependencies installed (torch={mode})")
    return True, mode, fell_back_to_cpu


def _model_ok(path: Path, min_size: int) -> bool:
    return path.is_file() and path.stat().st_size >= min_size


def download_file(url: str, dest: Path, log_file) -> bool:
    min_size = 1024 if dest.suffix == ".onnx" else 100_000
    for attempt in range(1, DOWNLOAD_RETRIES + 1):
        try:
            log_line(log_file, f"[download] {dest.name} (attempt {attempt})")
            req = urllib.request.Request(url, headers={"User-Agent": "EdgeTools-Installer/1.0"})
            with urllib.request.urlopen(req, timeout=DOWNLOAD_TIMEOUT) as response:
                dest.write_bytes(response.read())
            if _model_ok(dest, min_size):
                return True
            log_line(log_file, f"[WARN] {dest.name} too small after download")
        except Exception as exc:
            log_line(log_file, f"[ERROR] download {dest.name}: {exc}")
        time.sleep(2)
    return False


def ensure_models(bin_dir: Path, log_file, bundled_only: bool) -> tuple[int, int, list[str]]:
    bin_dir.mkdir(parents=True, exist_ok=True)
    ok = 0
    still_missing: list[str] = []

    for name, url in MODEL_URLS.items():
        dest = bin_dir / name
        min_size = 1024 if name.endswith(".onnx") else 100_000
        if _model_ok(dest, min_size):
            log_line(log_file, f"[OK] model exists: {name} ({dest.stat().st_size} bytes)")
            ok += 1
            continue

        if bundled_only:
            log_line(log_file, f"[WARN] bundled model missing: {name}")
            still_missing.append(name)
            continue

        if download_file(url, dest, log_file) and _model_ok(dest, min_size):
            ok += 1
        else:
            log_line(log_file, f"[WARN] model missing: {name}")
            still_missing.append(name)

    return ok, len(still_missing), still_missing


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--app-dir", required=True)
    parser.add_argument("--skip-models", action="store_true")
    parser.add_argument("--bundled-models", action="store_true", help="Do not download; only verify bin/")
    parser.add_argument(
        "--torch",
        choices=("cpu", "cuda"),
        default="cuda",
        help="PyTorch build: cpu or cuda (cu121)",
    )
    args = parser.parse_args()

    app_dir = Path(args.app_dir).resolve()
    log_path = app_dir / "install_deps.log"
    bin_dir = app_dir / "bin"

    with log_path.open("w", encoding="utf-8") as log_file:
        log_line(log_file, f"EdgeTools post-install for {app_dir}")
        deps_ok, final_torch, fell_back = install_dependencies(app_dir, log_file, args.torch)
        if fell_back:
            log_line(log_file, "[INFO] см. инструкцию по установке CUDA: torch_cuda_fallback.txt")

        if not deps_ok:
            log_line(log_file, "[RESULT] deps_failed")
            return 1

        models_ok = True
        critical_missing: list[str] = []
        if not args.skip_models:
            _, _, missing = ensure_models(bin_dir, log_file, args.bundled_models)
            critical_missing = [m for m in missing if m in CRITICAL_MODELS]
            models_ok = len(critical_missing) == 0
            log_line(log_file, f"[models] critical_missing={critical_missing}")
        else:
            log_line(log_file, "[models] skipped by flag")

        if models_ok:
            log_line(log_file, "[RESULT] success")
            return 0

        log_line(log_file, "[RESULT] deps_ok_models_partial")
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
