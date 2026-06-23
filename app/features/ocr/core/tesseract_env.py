"""Путь к Tesseract, tessdata EdgeTools и список языков."""

from __future__ import annotations

import os
import platform
import shutil
import subprocess

from app.core.paths import app_data_dir, project_root

_SYSTEM_TESSERACT_CMD = (
    r"C:\Program Files\Tesseract-OCR\tesseract.exe"
    if platform.system() == "Windows"
    else "tesseract"
)

_LANG_LABELS = {
    "rus": "Русский",
    "eng": "English",
    "kaz": "Қазақша",
    "ukr": "Українська",
    "bel": "Беларуская",
    "deu": "Deutsch",
    "fra": "Français",
    "spa": "Español",
    "ita": "Italiano",
    "por": "Português",
    "pol": "Polski",
    "tur": "Türkçe",
    "ara": "العربية",
    "hin": "हिन्दी",
    "jpn": "日本語",
    "kor": "한국어",
    "chi_sim": "中文 (简体)",
    "chi_tra": "中文 (繁體)",
    "osd": "OSD",
}

_BOOTSTRAP_LANGS = ("rus", "eng")


def bundled_tesseract_dir() -> str:
    """Папка portable Tesseract внутри проекта (bin/tesseract)."""
    return os.path.join(project_root(), "bin", "tesseract")


def bundled_tesseract_cmd() -> str | None:
    """Путь к bundled tesseract.exe или None, если пакет не положен в bin/tesseract."""
    path = os.path.join(bundled_tesseract_dir(), "tesseract.exe")
    return path if os.path.isfile(path) else None


def bundled_tessdata_dir() -> str | None:
    """Папка tessdata внутри bundled Tesseract."""
    path = os.path.join(bundled_tesseract_dir(), "tessdata")
    return path if os.path.isdir(path) else None


def is_bundled_tesseract() -> bool:
    """Используется ли Tesseract из bin/tesseract проекта."""
    return bundled_tesseract_cmd() is not None


def _tesseract_config_file() -> str:
    return os.path.join(app_data_dir(), "tesseract_path.txt")


def get_tesseract_cmd() -> str:
    """Путь к tesseract.exe: bundled → системный → сохранённый в AppData."""
    bundled = bundled_tesseract_cmd()
    if bundled:
        return bundled

    if os.path.isfile(_SYSTEM_TESSERACT_CMD):
        return _SYSTEM_TESSERACT_CMD

    config_file = _tesseract_config_file()
    if os.path.isfile(config_file):
        try:
            with open(config_file, encoding="utf-8") as fh:
                saved = fh.read().strip()
            if saved and os.path.isfile(saved):
                return os.path.normpath(saved)
        except OSError:
            pass

    return _SYSTEM_TESSERACT_CMD


def save_tesseract_path(path: str) -> None:
    """Сохранить путь к tesseract.exe (для установщика / ручной настройки)."""
    path = os.path.normpath(path.strip())
    if not os.path.isfile(path):
        return
    try:
        with open(_tesseract_config_file(), "w", encoding="utf-8") as fh:
            fh.write(path)
    except OSError as e:
        print(f"[ocr] save tesseract path: {e}")


def configure_pytesseract() -> None:
    """Настроить pytesseract: путь к tesseract.exe и TESSDATA_PREFIX."""
    import pytesseract

    _apply_tessdata_prefix()
    cmd = get_tesseract_cmd()
    pytesseract.pytesseract.tesseract_cmd = cmd
    if is_bundled_tesseract():
        os.environ["PATH"] = bundled_tesseract_dir() + os.pathsep + os.environ.get("PATH", "")


def lang_display(code: str) -> str:
    """Человекочитаемое название языка по коду Tesseract."""
    return _LANG_LABELS.get(code, code)


_LANG_TAGS = {
    "rus": "ru",
    "eng": "en",
    "kaz": "kaz",
    "ukr": "uk",
    "bel": "be",
    "deu": "de",
    "fra": "fr",
    "spa": "es",
    "ita": "it",
    "por": "pt",
    "pol": "pl",
    "tur": "tr",
    "ara": "ar",
    "hin": "hi",
    "jpn": "ja",
    "kor": "ko",
    "chi_sim": "zh",
    "chi_tra": "zht",
}


def lang_tag(code: str) -> str:
    """Короткий тег для UI (ru, en, kaz…)."""
    return _LANG_TAGS.get(code, code.replace("_", ""))


def system_tessdata_dir() -> str:
    """Папка tessdata рядом с выбранным tesseract.exe."""
    return os.path.join(os.path.dirname(get_tesseract_cmd()), "tessdata")


def user_tessdata_dir() -> str:
    """Пользовательская папка tessdata в app_data (доп. языки без прав администратора)."""
    path = os.path.join(app_data_dir(), "tessdata")
    os.makedirs(path, exist_ok=True)
    return path


def tessdata_dir() -> str:
    """Папка tessdata для UI и загрузки дополнительных языков (всегда AppData)."""
    return user_tessdata_dir()


def traineddata_path(code: str) -> str:
    """Полный путь к .traineddata для скачивания/проверки в AppData."""
    return os.path.join(user_tessdata_dir(), f"{code}.traineddata")


def _has_lang_in_dir(tessdata: str, code: str) -> bool:
    path = os.path.join(tessdata, f"{code}.traineddata")
    return os.path.isfile(path) and os.path.getsize(path) > 1024


def _tessdata_prefix_dir() -> str:
    """Папка с .traineddata для TESSDATA_PREFIX (Tesseract 5.x на Windows)."""
    bootstrap_user_tessdata()
    user_td = user_tessdata_dir()
    if any(_has_lang_in_dir(user_td, code) for code in _BOOTSTRAP_LANGS):
        return user_td

    bundled_td = bundled_tessdata_dir()
    if bundled_td and any(_has_lang_in_dir(bundled_td, code) for code in _BOOTSTRAP_LANGS):
        return bundled_td

    sys_td = system_tessdata_dir()
    if os.path.isdir(sys_td):
        return sys_td

    return user_td


def _apply_tessdata_prefix() -> None:
    os.makedirs(app_data_dir(), exist_ok=True)
    tessdata = _tessdata_prefix_dir()
    sep = os.sep if tessdata.endswith(("\\", "/")) else ""
    os.environ["TESSDATA_PREFIX"] = tessdata + sep


def bootstrap_user_tessdata() -> None:
    """Копирует rus/eng в AppData из bundled или системной установки."""
    sources: list[str] = []
    bundled_td = bundled_tessdata_dir()
    if bundled_td:
        sources.append(bundled_td)
    sys_td = os.path.join(
        os.path.dirname(_SYSTEM_TESSERACT_CMD) if os.path.isfile(_SYSTEM_TESSERACT_CMD) else "",
        "tessdata",
    )
    if os.path.isdir(sys_td) and sys_td not in sources:
        sources.append(sys_td)

    for code in _BOOTSTRAP_LANGS:
        dst = os.path.join(user_tessdata_dir(), f"{code}.traineddata")
        if os.path.isfile(dst) and os.path.getsize(dst) > 1024:
            continue
        for src_dir in sources:
            src = os.path.join(src_dir, f"{code}.traineddata")
            if os.path.isfile(src):
                try:
                    shutil.copy2(src, dst)
                    break
                except OSError as e:
                    print(f"[ocr] copy {code}: {e}")


def list_catalog_langs() -> list[str]:
    """Все языки из каталога EdgeTools (кроме osd)."""
    return sorted(c for c in _LANG_LABELS if c != "osd")


def has_traineddata_file(code: str) -> bool:
    """Проверить наличие .traineddata в bundled, AppData или системной tessdata."""
    bundled_td = bundled_tessdata_dir()
    if bundled_td and _has_lang_in_dir(bundled_td, code):
        return True

    user_path = os.path.join(user_tessdata_dir(), f"{code}.traineddata")
    if os.path.isfile(user_path) and os.path.getsize(user_path) > 1024:
        return True

    sys_path = os.path.join(system_tessdata_dir(), f"{code}.traineddata")
    return os.path.isfile(sys_path) and os.path.getsize(sys_path) > 1024


def _normalize_lang_code(raw: str) -> str:
    code = raw.strip().replace("\\", "/")
    if "/" in code:
        code = code.rsplit("/", 1)[-1]
    return code


def list_installed_langs() -> list[str]:
    """Языки с установленным пакетом (файлы + pytesseract + --list-langs)."""
    found: set[str] = set()

    for code in list_catalog_langs():
        if has_traineddata_file(code):
            found.add(code)

    try:
        configure_pytesseract()
        import pytesseract

        for code in pytesseract.get_languages(config=""):
            code = _normalize_lang_code(code or "")
            if code and code != "osd":
                found.add(code)
    except Exception as e:
        print(f"[ocr] pytesseract langs: {e}")

    try:
        out = subprocess.run(
            [get_tesseract_cmd(), "--list-langs"],
            capture_output=True,
            text=True,
            timeout=10,
            check=False,
            env=os.environ.copy(),
            cwd=os.path.dirname(get_tesseract_cmd()) or None,
        )
        for line in (out.stdout or "").strip().splitlines()[1:]:
            code = _normalize_lang_code(line)
            if code and code != "osd":
                found.add(code)
    except Exception as e:
        print(f"[ocr] --list-langs: {e}")

    if found:
        return sorted(found)
    return ["eng", "rus"]


def missing_lang_packs(codes: list[str]) -> list[str]:
    """Языки из списка, для которых нет .traineddata (нужно скачать)."""
    missing = []
    for code in codes:
        c = str(code).strip()
        if not c or c == "osd":
            continue
        if not has_traineddata_file(c):
            missing.append(c)
    return missing
