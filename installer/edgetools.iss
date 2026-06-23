#define MyAppName "EdgeTools"
#define MyAppVersion "5.0.0"
#define MyAppPublisher "КВПТК, группа 9-3-ПОИС-22"
#define MyAppExe "main.py"
#define Python311Url "https://www.python.org/ftp/python/3.11.3/python-3.11.3-amd64.exe"
#define NpackdPythonUrl "https://www.npackd.org/p/org.python.Python64/3.11.3"
#define MinFreeBytes 5368709120

[Setup]
AppId={{2D0F3B90-A7F3-466E-B97D-4C3C31FA2AE8}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={autopf}\EdgeTools
DefaultGroupName={#MyAppName}
LicenseFile=LICENSE.txt
OutputDir=Output
OutputBaseFilename=EdgeTools_Setup_v5.0.0
Compression=lzma2/max
SolidCompression=yes
PrivilegesRequired=admin
ArchitecturesInstallIn64BitMode=x64compatible
DisableProgramGroupPage=no
WizardStyle=modern

[Languages]
Name: "russian"; MessagesFile: "compiler:Languages\Russian.isl"

[Tasks]
Name: "desktopicon"; Description: "Создать ярлык на рабочем столе"; GroupDescription: "Дополнительные задачи:"; Flags: unchecked
Name: "torchgpu"; Description: "NVIDIA GPU + CUDA 12.1 (быстрее Image Enhancer, нужна видеокарта NVIDIA)"; GroupDescription: "PyTorch для улучшения фото:"; Flags: exclusive
Name: "torchcpu"; Description: "Только CPU (медленнее, но без NVIDIA — подойдёт любой ПК)"; GroupDescription: "PyTorch для улучшения фото:"; Flags: exclusive

[Files]
Source: "..\main.py"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\requirements.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\requirements-ml.txt"; DestDir: "{app}"; Flags: ignoreversion skipifsourcedoesntexist
Source: "post_install.py"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\app\*"; DestDir: "{app}\app"; Flags: ignoreversion recursesubdirs createallsubdirs; Excludes: "__pycache__\*,*\__pycache__\*,*.pyc,data\*,*\data\*"
Source: "..\assets\*"; DestDir: "{app}\assets"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "..\assets\Иконка 1.ico"; DestDir: "{app}\assets"; Flags: ignoreversion skipifsourcedoesntexist
Source: "..\colorizers\*"; DestDir: "{app}\colorizers"; Flags: ignoreversion recursesubdirs createallsubdirs; Excludes: "__pycache__\*,*\__pycache__\*,*.pyc"
Source: "..\bin\*"; DestDir: "{app}\bin"; Flags: ignoreversion recursesubdirs createallsubdirs skipifsourcedoesntexist
Source: "..\vendor\basicsr_archs\*"; DestDir: "{app}\vendor\basicsr_archs"; Flags: ignoreversion skipifsourcedoesntexist

[Dirs]
Name: "{app}\bin"

[Icons]
Name: "{group}\EdgeTools"; Filename: "{code:GetPythonWExe}"; Parameters: """{app}\main.py"""; WorkingDir: "{app}"; IconFilename: "{code:GetShortcutIcon}"
Name: "{group}\Удалить EdgeTools"; Filename: "{uninstallexe}"
Name: "{autodesktop}\EdgeTools"; Filename: "{code:GetPythonWExe}"; Parameters: """{app}\main.py"""; WorkingDir: "{app}"; IconFilename: "{code:GetShortcutIcon}"; Tasks: desktopicon

[Code]
var
  Python311Path: string;
  DepsInstallOk: Boolean;
  ModelsPartialOk: Boolean;
  TesseractInstallOk: Boolean;
  TorchModeLabel: string;
  TorchFellBackToCpu: Boolean;
  TorchGpuNotVisible: Boolean;

function GetTorchInstallArgs: string;
begin
  if WizardIsTaskSelected('torchcpu') then
  begin
    TorchModeLabel := 'CPU';
    Result := '--torch cpu';
  end
  else
  begin
    TorchModeLabel := 'NVIDIA CUDA 12.1';
    Result := '--torch cuda';
  end;
end;

function NormalizePath(const Value: string): string;
begin
  Result := RemoveBackslashUnlessRoot(Value);
end;

function GetPythonExePath(const BasePath: string): string;
begin
  Result := AddBackslash(BasePath) + 'python.exe';
end;

function GetPythonWExePath(const BasePath: string): string;
begin
  Result := AddBackslash(BasePath) + 'pythonw.exe';
end;

function FormatBytes(const Bytes: Cardinal): string;
var
  Gb: Double;
begin
  Gb := Bytes / 1073741824.0;
  Result := Format('%.1f ГБ', [Gb]);
end;

function CheckSystemRequirements: Boolean;
var
  FreeBytes: Cardinal;
  TotalBytes: Cardinal;
  Response: Integer;
begin
  Result := False;

  if not IsWin64 then
  begin
    MsgBox(
      'EdgeTools требует 64-битную Windows.' + #13#10 +
      'На 32-битной системе установка невозможна.',
      mbError,
      MB_OK
    );
    Exit;
  end;

  if not GetSpaceOnDisk(ExpandConstant('{autopf}'), False, FreeBytes, TotalBytes) then
  begin
    Log('Не удалось определить свободное место на диске Program Files');
    FreeBytes := {#MinFreeBytes};
  end;

  if FreeBytes < {#MinFreeBytes} then
  begin
    Response := MsgBox(
      'Мало свободного места на диске с Program Files.' + #13#10 +
      'Свободно: ' + FormatBytes(FreeBytes) + ', нужно минимум ' + FormatBytes({#MinFreeBytes}) + '.' + #13#10#13#10 +
      'EdgeTools занимает ~2 ГБ (приложение + PyTorch + модели).' + #13#10 +
      'Продолжить установку всё равно?',
      mbConfirmation,
      MB_YESNO
    );
    if Response = IDNO then
      Exit;
  end;

  Result := True;
end;

function TryReadPython311InstallPath(const RootKey: Integer; const SubKey: string; var Path: string): Boolean;
begin
  Result := RegQueryStringValue(RootKey, SubKey, '', Path);
  if Result then
  begin
    Path := Trim(Path);
    if (Path = '') or (not FileExists(GetPythonExePath(Path))) then
      Result := False
    else
      Path := NormalizePath(Path);
  end;
end;

function TryFindPython311(var Path: string): Boolean;
begin
  Result :=
    TryReadPython311InstallPath(HKLM64, 'SOFTWARE\Python\PythonCore\3.11\InstallPath', Path) or
    TryReadPython311InstallPath(HKLM, 'SOFTWARE\Python\PythonCore\3.11\InstallPath', Path) or
    TryReadPython311InstallPath(HKCU64, 'SOFTWARE\Python\PythonCore\3.11\InstallPath', Path) or
    TryReadPython311InstallPath(HKCU, 'SOFTWARE\Python\PythonCore\3.11\InstallPath', Path) or
    TryReadPython311InstallPath(HKLM, 'SOFTWARE\WOW6432Node\Python\PythonCore\3.11\InstallPath', Path) or
    TryReadPython311InstallPath(HKCU, 'SOFTWARE\WOW6432Node\Python\PythonCore\3.11\InstallPath', Path);
end;

function FindPython311ViaPyLauncher(var Path: string): Boolean;
var
  ExitCode: Integer;
  TmpFile: string;
  Lines: TArrayOfString;
  Candidate: string;
begin
  Result := False;
  TmpFile := ExpandConstant('{tmp}\python311_path.txt');
  if Exec(
    ExpandConstant('{cmd}'),
    '/C py -3.11 -c "import sys; print(sys.executable)" > "' + TmpFile + '" 2>nul',
    '',
    SW_HIDE,
    ewWaitUntilTerminated,
    ExitCode
  ) and FileExists(TmpFile) then
  begin
    if LoadStringsFromFile(TmpFile, Lines) and (GetArrayLength(Lines) > 0) then
    begin
      Candidate := Trim(Lines[0]);
      if FileExists(Candidate) then
      begin
        Path := NormalizePath(ExtractFilePath(Candidate));
        Result := True;
      end;
    end;
  end;
end;

function FindPython311ViaCommonPaths(var Path: string): Boolean;
var
  Candidates: TArrayOfString;
  I: Integer;
  BasePath: string;
begin
  Result := False;
  SetArrayLength(Candidates, 4);
  Candidates[0] := ExpandConstant('{pf}\Python311');
  Candidates[1] := ExpandConstant('{pf32}\Python311');
  Candidates[2] := ExpandConstant('{localappdata}\Programs\Python\Python311');
  Candidates[3] := 'C:\Python311';

  for I := 0 to GetArrayLength(Candidates) - 1 do
  begin
    BasePath := Candidates[I];
    if FileExists(GetPythonExePath(BasePath)) then
    begin
      Path := NormalizePath(BasePath);
      Result := True;
      Exit;
    end;
  end;
end;

function FindPython311ViaWhere(var Path: string): Boolean;
var
  ExitCode: Integer;
  TmpFile: string;
  Lines: TArrayOfString;
  I: Integer;
  Candidate: string;
  BasePath: string;
begin
  Result := False;
  TmpFile := ExpandConstant('{tmp}\python_where.txt');
  if not Exec(
    ExpandConstant('{cmd}'),
    '/C where python > "' + TmpFile + '" 2>nul',
    '',
    SW_HIDE,
    ewWaitUntilTerminated,
    ExitCode
  ) or not FileExists(TmpFile) then
    Exit;

  if not LoadStringsFromFile(TmpFile, Lines) then
    Exit;

  for I := 0 to GetArrayLength(Lines) - 1 do
  begin
    Candidate := Trim(Lines[I]);
    if FileExists(Candidate) then
    begin
      BasePath := NormalizePath(ExtractFilePath(Candidate));
      if Exec(
        Candidate,
        '-c "import sys; sys.exit(0 if sys.version_info[:2]==(3,11) else 1)"',
        '',
        SW_HIDE,
        ewWaitUntilTerminated,
        ExitCode
      ) and (ExitCode = 0) then
      begin
        Path := BasePath;
        Result := True;
        Exit;
      end;
    end;
  end;
end;

function ResolvePython311(var Path: string): Boolean;
begin
  Result := TryFindPython311(Path);
  if Result then
    Exit;

  Result := FindPython311ViaPyLauncher(Path);
  if Result then
    Exit;

  Result := FindPython311ViaCommonPaths(Path);
  if Result then
    Exit;

  Result := FindPython311ViaWhere(Path);
end;

function HasPythonNewerThan311: Boolean;
var
  Path: string;
begin
  Result :=
    TryReadPython311InstallPath(HKLM64, 'SOFTWARE\Python\PythonCore\3.12\InstallPath', Path) or
    TryReadPython311InstallPath(HKLM64, 'SOFTWARE\Python\PythonCore\3.13\InstallPath', Path) or
    TryReadPython311InstallPath(HKLM64, 'SOFTWARE\Python\PythonCore\3.14\InstallPath', Path) or
    TryReadPython311InstallPath(HKLM, 'SOFTWARE\Python\PythonCore\3.12\InstallPath', Path) or
    TryReadPython311InstallPath(HKLM, 'SOFTWARE\Python\PythonCore\3.13\InstallPath', Path) or
    TryReadPython311InstallPath(HKLM, 'SOFTWARE\Python\PythonCore\3.14\InstallPath', Path) or
    TryReadPython311InstallPath(HKCU64, 'SOFTWARE\Python\PythonCore\3.12\InstallPath', Path) or
    TryReadPython311InstallPath(HKCU64, 'SOFTWARE\Python\PythonCore\3.13\InstallPath', Path) or
    TryReadPython311InstallPath(HKCU64, 'SOFTWARE\Python\PythonCore\3.14\InstallPath', Path) or
    TryReadPython311InstallPath(HKCU, 'SOFTWARE\Python\PythonCore\3.12\InstallPath', Path) or
    TryReadPython311InstallPath(HKCU, 'SOFTWARE\Python\PythonCore\3.13\InstallPath', Path) or
    TryReadPython311InstallPath(HKCU, 'SOFTWARE\Python\PythonCore\3.14\InstallPath', Path) or
    TryReadPython311InstallPath(HKLM, 'SOFTWARE\WOW6432Node\Python\PythonCore\3.12\InstallPath', Path) or
    TryReadPython311InstallPath(HKLM, 'SOFTWARE\WOW6432Node\Python\PythonCore\3.13\InstallPath', Path) or
    TryReadPython311InstallPath(HKLM, 'SOFTWARE\WOW6432Node\Python\PythonCore\3.14\InstallPath', Path) or
    TryReadPython311InstallPath(HKCU, 'SOFTWARE\WOW6432Node\Python\PythonCore\3.12\InstallPath', Path) or
    TryReadPython311InstallPath(HKCU, 'SOFTWARE\WOW6432Node\Python\PythonCore\3.13\InstallPath', Path) or
    TryReadPython311InstallPath(HKCU, 'SOFTWARE\WOW6432Node\Python\PythonCore\3.14\InstallPath', Path);
end;

function IsPython311RuntimeValid: Boolean;
var
  ExitCode: Integer;
begin
  Result := Exec(
    GetPythonExePath(Python311Path),
    '-c "import sys; sys.exit(0 if sys.version_info[:2]==(3,11) else 1)"',
    '',
    SW_HIDE,
    ewWaitUntilTerminated,
    ExitCode
  ) and (ExitCode = 0);
end;

function HasPipAvailable: Boolean;
var
  ExitCode: Integer;
begin
  Result := Exec(
    GetPythonExePath(Python311Path),
    '-m pip --version',
    '',
    SW_HIDE,
    ewWaitUntilTerminated,
    ExitCode
  ) and (ExitCode = 0);
end;

function InstallPython311Automatically: Boolean;
var
  Response: Integer;
  InstallerPath: string;
  ExitCode: Integer;
  I: Integer;
begin
  Result := False;

  Response := MsgBox(
    'Python 3.11 не найден на этом компьютере.' + #13#10#13#10 +
    'EdgeTools требует Python 3.11.x (рекомендуем 3.11.3).' + #13#10#13#10 +
    'Да — скачать и установить Python 3.11.3 автоматически (~25 МБ).' + #13#10 +
    'Нет — открыть страницу Npackd для ручной установки.' + #13#10 +
    'Отмена — прервать установку EdgeTools.',
    mbConfirmation,
    MB_YESNOCANCEL
  );

  if Response = IDCANCEL then
    Exit;

  if Response = IDNO then
  begin
    ShellExec('open', '{#NpackdPythonUrl}', '', '', SW_SHOW, ewNoWait, ExitCode);
    MsgBox(
      'Установите Python 3.11.3 с Npackd, затем перезапустите установщик EdgeTools.' + #13#10#13#10 +
      '{#NpackdPythonUrl}',
      mbInformation,
      MB_OK
    );
    Exit;
  end;

  WizardForm.StatusLabel.Caption := 'Скачивание Python 3.11.3...';
  WizardForm.ProgressGauge.Style := npbstMarquee;

  InstallerPath := ExpandConstant('{tmp}\python-3.11.3-amd64.exe');
  try
    DownloadTemporaryFile('{#Python311Url}', 'python-3.11.3-amd64.exe', '', nil);
  except
    MsgBox(
      'Не удалось скачать Python 3.11.3. Проверьте интернет.' + #13#10#13#10 +
      'Скачайте вручную:' + #13#10 +
      '{#NpackdPythonUrl}' + #13#10 +
      'или python.org/downloads/release/python-3113/',
      mbError,
      MB_OK
    );
    Exit;
  end;

  if not FileExists(InstallerPath) then
  begin
    MsgBox('Файл установщика Python не найден после загрузки.', mbError, MB_OK);
    Exit;
  end;

  WizardForm.StatusLabel.Caption := 'Установка Python 3.11.3...';

  if not Exec(
    InstallerPath,
    '/quiet InstallAllUsers=1 PrependPath=1 Include_test=0 SimpleInstall=1',
    '',
    SW_HIDE,
    ewWaitUntilTerminated,
    ExitCode
  ) or (ExitCode <> 0) then
  begin
    MsgBox(
      'Установщик Python завершился с ошибкой (код ' + IntToStr(ExitCode) + ').' + #13#10#13#10 +
      'Попробуйте установить вручную:' + #13#10 +
      '{#NpackdPythonUrl}',
      mbError,
      MB_OK
    );
    Exit;
  end;

  Sleep(3000);

  for I := 1 to 5 do
  begin
    if ResolvePython311(Python311Path) and IsPython311RuntimeValid then
    begin
      Result := True;
      Exit;
    end;
    Sleep(2000);
  end;

  MsgBox(
    'Python 3.11 установлен, но установщик не смог его обнаружить.' + #13#10 +
    'Перезагрузите компьютер или перезапустите установщик EdgeTools.',
    mbInformation,
    MB_OK
  );
end;

function EnsurePython311: Boolean;
begin
  Result := ResolvePython311(Python311Path);
  if Result then
    Exit;

  if HasPythonNewerThan311 then
  begin
    MsgBox(
      'Python 3.11 не найден, но обнаружен Python 3.12 или новее.' + #13#10#13#10 +
      'EdgeTools работает только на Python 3.11.x.' + #13#10 +
      'Python 3.12/3.13 не подойдёт — нужна отдельная установка 3.11.',
      mbInformation,
      MB_OK
    );
  end;

  Result := InstallPython311Automatically;
end;

function CheckBundledTesseract: Boolean;
begin
  Result :=
    FileExists(ExpandConstant('{app}\bin\tesseract\tesseract.exe')) and
    FileExists(ExpandConstant('{app}\bin\tesseract\tessdata\eng.traineddata')) and
    FileExists(ExpandConstant('{app}\bin\tesseract\tessdata\rus.traineddata'));
end;

function CheckBundledVendorPatch: Boolean;
begin
  Result := FileExists(ExpandConstant('{app}\vendor\basicsr_archs\codeformer_arch.py'));
end;

function CheckBundledModels: Boolean;
begin
  Result :=
    FileExists(ExpandConstant('{app}\bin\codeformer.pth')) and
    FileExists(ExpandConstant('{app}\bin\detection_Resnet50_Final.pth')) and
    FileExists(ExpandConstant('{app}\bin\003_realSR_BSRGAN_DFOWMFC_s64w8_SwinIR-L_x4_GAN.pth'));
end;

function GetPostInstallArgs: string;
begin
  Result := '--app-dir "' + ExpandConstant('{app}') + '" ' + GetTorchInstallArgs;
  if CheckBundledModels then
    Result := Result + ' --bundled-models';
end;

procedure CheckTorchNoticesAfterInstall;
begin
  TorchFellBackToCpu := FileExists(ExpandConstant('{app}\torch_cuda_fallback.txt'));
  TorchGpuNotVisible := FileExists(ExpandConstant('{app}\torch_cuda_gpu_warning.txt'));
end;

procedure ShowTorchCudaNotices;
begin
  if TorchFellBackToCpu then
  begin
    MsgBox(
      'Не удалось установить PyTorch с CUDA 12.1.' + #13#10 +
      'Автоматически поставлена CPU-сборка — Image Enhancer будет работать медленнее.' + #13#10#13#10 +
      'Полная инструкция сохранена в файле:' + #13#10 +
      ExpandConstant('{app}\torch_cuda_fallback.txt') + #13#10#13#10 +
      'Кратко — cmd от имени администратора:' + #13#10 +
      '"' + GetPythonExePath(Python311Path) + '" -m pip install torch==2.5.1 torchvision==0.20.1 --index-url https://download.pytorch.org/whl/cu121 --force-reinstall' + #13#10#13#10 +
      'Проверка: "' + GetPythonExePath(Python311Path) + '" -c "import torch; print(torch.cuda.is_available())"' + #13#10 +
      '(должно быть True)' + #13#10#13#10 +
      'Также нужен актуальный драйвер NVIDIA:' + #13#10 +
      'https://www.nvidia.com/Download/index.aspx',
      mbInformation,
      MB_OK
    );
  end
  else if TorchGpuNotVisible then
  begin
    MsgBox(
      'PyTorch с CUDA 12.1 установлен, но видеокарта NVIDIA не обнаружена.' + #13#10 +
      'Ускорение GPU пока недоступно — обычно помогает обновление драйвера.' + #13#10#13#10 +
      'Инструкция:' + #13#10 +
      ExpandConstant('{app}\torch_cuda_gpu_warning.txt') + #13#10#13#10 +
      'Драйверы NVIDIA: https://www.nvidia.com/Download/index.aspx',
      mbInformation,
      MB_OK
    );
  end;
end;

function InstallDependencies: Boolean;
var
  ExitCode: Integer;
  PostInstallArgs: string;
  Response: Integer;
begin
  Result := False;
  DepsInstallOk := False;
  ModelsPartialOk := False;
  TorchFellBackToCpu := False;
  TorchGpuNotVisible := False;

  if not FileExists(ExpandConstant('{app}\post_install.py')) then
  begin
    MsgBox(
      'Файл post_install.py не найден. Установка зависимостей пропущена.',
      mbError,
      MB_OK
    );
    Exit;
  end;

  if not FileExists(ExpandConstant('{app}\requirements.txt')) then
  begin
    MsgBox('Файл requirements.txt не найден в папке установки.', mbError, MB_OK);
    Exit;
  end;

  if not CheckBundledVendorPatch then
    Log('WARN: vendor/basicsr_archs/codeformer_arch.py отсутствует');

  if not CheckBundledModels then
    Log('WARN: не все модели в bin\ — post_install попытается докачать');

  WizardForm.StatusLabel.Caption := 'Установка Python-зависимостей и проверка моделей...';
  WizardForm.ProgressGauge.Style := npbstMarquee;

  PostInstallArgs := GetPostInstallArgs;

  if Exec(
    GetPythonExePath(Python311Path),
    '"' + ExpandConstant('{app}\post_install.py') + '" ' + PostInstallArgs,
    ExpandConstant('{app}'),
    SW_SHOW,
    ewWaitUntilTerminated,
    ExitCode
  ) then
  begin
    if ExitCode = 0 then
    begin
      DepsInstallOk := True;
      ModelsPartialOk := False;
      CheckTorchNoticesAfterInstall;
      ShowTorchCudaNotices;
      Result := True;
      Exit;
    end;

    if ExitCode = 2 then
    begin
      DepsInstallOk := True;
      ModelsPartialOk := True;
      CheckTorchNoticesAfterInstall;
      ShowTorchCudaNotices;
      Result := True;
      Exit;
    end;
  end;

  Response := MsgBox(
    'Не удалось установить Python-зависимости.' + #13#10 +
    'Проверьте лог: ' + ExpandConstant('{app}\install_deps.log') + #13#10#13#10 +
    'Повторить установку зависимостей сейчас?',
    mbConfirmation,
    MB_YESNO
  );

  if Response = IDYES then
  begin
    if Exec(
      GetPythonExePath(Python311Path),
      '"' + ExpandConstant('{app}\post_install.py') + '" ' + PostInstallArgs,
      ExpandConstant('{app}'),
      SW_SHOW,
      ewWaitUntilTerminated,
      ExitCode
    ) and ((ExitCode = 0) or (ExitCode = 2)) then
    begin
      DepsInstallOk := True;
      ModelsPartialOk := (ExitCode = 2);
      CheckTorchNoticesAfterInstall;
      ShowTorchCudaNotices;
      Result := True;
      Exit;
    end;
  end;

  MsgBox(
    'Зависимости Python не установлены.' + #13#10 +
    'Лог: ' + ExpandConstant('{app}\install_deps.log') + #13#10#13#10 +
    'EdgeTools установлен, но запуск может не работать до исправления pip/интернета.',
    mbError,
    MB_OK
  );
end;

function GetPythonWExe(Value: string): string;
begin
  Result := GetPythonWExePath(Python311Path);
end;

function GetShortcutIcon(Value: string): string;
var
  IcoPath: string;
  PngPath: string;
begin
  IcoPath := ExpandConstant('{app}\assets\Иконка 1.ico');
  PngPath := ExpandConstant('{app}\assets\Иконка 1.png');

  if FileExists(IcoPath) then
    Result := IcoPath
  else if FileExists(PngPath) then
    Result := PngPath
  else
    Result := GetPythonWExePath(Python311Path);
end;

function InitializeSetup: Boolean;
begin
  Result := False;

  if not CheckSystemRequirements then
    Exit;

  if not EnsurePython311 then
    Exit;

  if not IsPython311RuntimeValid then
  begin
    MsgBox(
      'Найден Python 3.11, но он не запускается корректно.' + #13#10 +
      'Путь: ' + GetPythonExePath(Python311Path) + #13#10#13#10 +
      'Переустановите Python 3.11.3 и запустите установщик снова.' + #13#10 +
      '{#NpackdPythonUrl}',
      mbError,
      MB_OK
    );
    Exit;
  end;

  if not HasPipAvailable then
  begin
    MsgBox(
      'У Python 3.11 не найден pip.' + #13#10 +
      'Переустановите Python 3.11.3 с галочкой pip или через Npackd:' + #13#10 +
      '{#NpackdPythonUrl}',
      mbError,
      MB_OK
    );
    Exit;
  end;

  if HasPythonNewerThan311 then
    Log('Обнаружены несколько версий Python. EdgeTools будет использовать Python 3.11: ' + Python311Path);

  Log('Python 3.11: ' + Python311Path);
  Result := True;
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  FinalMsg: string;
begin
  if CurStep = ssPostInstall then
  begin
    DepsInstallOk := False;
    ModelsPartialOk := False;
    TesseractInstallOk := False;

    if not FileExists(ExpandConstant('{app}\main.py')) then
    begin
      MsgBox(
        'В папке установки отсутствует main.py. Проверьте целостность пакета и переустановите EdgeTools.',
        mbError,
        MB_OK
      );
      Exit;
    end;

    TesseractInstallOk := CheckBundledTesseract;
    if not TesseractInstallOk then
      Log('Bundled Tesseract не найден или неполный: bin\tesseract\');

    InstallDependencies;

    WizardForm.ProgressGauge.Style := npbstNormal;
    WizardForm.StatusLabel.Caption := '';

    FinalMsg := 'EdgeTools {#MyAppVersion} установлен.' + #13#10#13#10;

    if DepsInstallOk then
    begin
      if TorchFellBackToCpu then
        FinalMsg := FinalMsg + '⚠ PyTorch: CPU (CUDA 12.1 не установился — см. torch_cuda_fallback.txt)' + #13#10
      else if TorchGpuNotVisible then
        FinalMsg := FinalMsg + '⚠ PyTorch: CUDA установлен, но GPU не виден — см. torch_cuda_gpu_warning.txt' + #13#10
      else
        FinalMsg := FinalMsg + '✓ Python-зависимости установлены (PyTorch: ' + TorchModeLabel + ')' + #13#10;

      if ModelsPartialOk then
        FinalMsg := FinalMsg + '⚠ Не все модели найдены — см. install_deps.log' + #13#10
      else if (not TorchFellBackToCpu) and (not TorchGpuNotVisible) then
        FinalMsg := FinalMsg + '✓ Модели Image Enhancer готовы' + #13#10;
    end
    else
      FinalMsg := FinalMsg + '✗ Python-зависимости НЕ установлены — см. install_deps.log' + #13#10;

    if TesseractInstallOk then
      FinalMsg := FinalMsg + '✓ Tesseract OCR (bin\tesseract)' + #13#10
    else
      FinalMsg := FinalMsg + '✗ Tesseract OCR неполный (OCR может не работать)' + #13#10;

    if CheckBundledVendorPatch then
      FinalMsg := FinalMsg + '✓ Патч CodeFormer (basicsr)' + #13#10
    else
      FinalMsg := FinalMsg + '✗ Патч CodeFormer отсутствует' + #13#10;

    FinalMsg := FinalMsg + #13#10 +
      'Папка: ' + ExpandConstant('{app}') + #13#10 +
      'Python: ' + GetPythonExePath(Python311Path) + #13#10#13#10 +
      'Запустите EdgeTools с рабочего стола.' + #13#10 +
      'Не обновляйте Python до 3.12+ для этого проекта.';

    MsgBox(FinalMsg, mbInformation, MB_OK);
  end;
end;
