@echo off

setlocal EnableExtensions



cd /d "%~dp0"

set "ROOT_DIR=.."

set "ISS_FILE=edgetools.iss"

set "ISCC_PATH="



if exist "C:\Program Files (x86)\Inno Setup 7\ISCC.exe" (

    set "ISCC_PATH=C:\Program Files (x86)\Inno Setup 7\ISCC.exe"

)

if exist "C:\Program Files\Inno Setup 7\ISCC.exe" (

    set "ISCC_PATH=C:\Program Files\Inno Setup 7\ISCC.exe"

)



if "%ISCC_PATH%"=="" (

    echo [ERROR] Inno Setup compiler не найден:

    echo         C:\Program Files ^(x86^)\Inno Setup 7\ISCC.exe

    echo         C:\Program Files\Inno Setup 7\ISCC.exe

    echo Установите Inno Setup 7 или поправьте ISCC_PATH в build_installer.bat

    goto :fail

)



if not exist "%ISS_FILE%" (

    echo [ERROR] Не найден файл скрипта: %ISS_FILE%

    goto :fail

)



if not exist "%ROOT_DIR%\main.py" (

    echo [ERROR] Не найден обязательный файл: %ROOT_DIR%\main.py

    goto :fail

)



if not exist "%ROOT_DIR%\requirements.txt" (

    echo [ERROR] Не найден обязательный файл: %ROOT_DIR%\requirements.txt

    goto :fail

)



if not exist "%ROOT_DIR%\app" (

    echo [ERROR] Не найдена обязательная папка: %ROOT_DIR%\app

    goto :fail

)



if not exist "%ROOT_DIR%\assets" (

    echo [ERROR] Не найдена обязательная папка: %ROOT_DIR%\assets

    goto :fail

)



if not exist "%ROOT_DIR%\colorizers" (

    echo [ERROR] Не найдена обязательная папка: %ROOT_DIR%\colorizers

    goto :fail

)



if not exist "%ROOT_DIR%\vendor\basicsr_archs\codeformer_arch.py" (

    echo [ERROR] Не найден vendor/basicsr_archs/codeformer_arch.py

    goto :fail

)



if not exist "post_install.py" (

    echo [ERROR] Не найден скрипт post-install: post_install.py

    goto :fail

)



if not exist "%ROOT_DIR%\bin" (

    echo [WARN] Папка bin пуста или отсутствует. Модели не попадут в установщик.

) else (

    if not exist "%ROOT_DIR%\bin\codeformer.pth" (

        echo [WARN] В bin нет codeformer.pth - Image Enhancer может не работать.

    )

    if not exist "%ROOT_DIR%\bin\libmpv-2.dll" (

        echo [WARN] В bin нет libmpv-2.dll - плеер может не работать.

    )

    if not exist "%ROOT_DIR%\bin\tesseract\tesseract.exe" (

        echo [ERROR] Не найден bundled Tesseract:

        echo         %ROOT_DIR%\bin\tesseract\tesseract.exe

        echo Скопируйте папку Tesseract-OCR в bin\tesseract\

        goto :fail

    )

    if not exist "%ROOT_DIR%\bin\tesseract\tessdata\eng.traineddata" (

        echo [ERROR] Нет eng.traineddata в bin\tesseract\tessdata\

        goto :fail

    )

    if not exist "%ROOT_DIR%\bin\tesseract\tessdata\rus.traineddata" (

        echo [ERROR] Нет rus.traineddata в bin\tesseract\tessdata\

        goto :fail

    )

)



if not exist "LICENSE.txt" (

    echo [ERROR] Не найден файл лицензии: LICENSE.txt

    goto :fail

)



if not exist "Output" mkdir "Output"



echo Проверки пройдены, запускаю сборку...

"%ISCC_PATH%" "%ISS_FILE%"

if errorlevel 1 (

    echo [ERROR] Ошибка при создании установщика

    goto :fail

)



echo [OK] Установщик создан успешно: Output\EdgeTools_Setup_v5.0.0.exe

goto :done



:fail

echo.

echo Сборка завершена с ошибкой.

pause

exit /b 1



:done

echo.

echo Сборка завершена успешно.

pause

exit /b 0

