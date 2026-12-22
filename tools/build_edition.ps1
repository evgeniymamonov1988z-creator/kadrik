param([ValidateSet('demo','full')][string]$Edition)
$ErrorActionPreference = 'Stop'
$isDemo = $Edition -eq 'demo'

# Переключаем DEMO_EDITION в demo_mark.py ПЕРЕД компиляцией.
$modeFile = Join-Path $PWD 'demo_mark.py'
$source = [IO.File]::ReadAllText($modeFile)
$mode = if ($isDemo) { 'True' } else { 'False' }
$source = $source -replace 'DEMO_EDITION = (True|False)', ('DEMO_EDITION = ' + $mode)
[IO.File]::WriteAllText($modeFile, $source, (New-Object Text.UTF8Encoding $false))

$flags = @(
  '--standalone',
  '--assume-yes-for-downloads',
  '--windows-console-mode=disable',
  '--enable-plugin=tk-inter',
  '--windows-icon-from-ico=icon.ico',
  '--company-name=Evgeniy Mamonov',
  '--product-name=Kadrik',
  '--file-description=Kadrik by Evgeniy Mamonov',
  '--file-version=1.0.0.0',
  '--product-version=1.0.0.0',
  '--copyright=Copyright (c) Evgeniy Mamonov. All rights reserved.',
  '--trademarks=Kadrik (TM) Evgeniy Mamonov',
  '--include-data-files=updater.py=updater.py',
  '--include-data-files=license.py=license.py',
  '--include-data-files=tools_setup.py=tools_setup.py',
  '--include-data-files=kadrik.py=kadrik.py',
  '--include-data-files=requirements.txt=requirements.txt',
  '--include-data-files=icon.ico=icon.ico',
  '--include-module=demo_mark',
  '--output-filename=Kadrik.exe',
  '--output-dir=dist'
)
python -m nuitka @flags kadrik.py
if ($LASTEXITCODE -ne 0) { throw 'Nuitka compilation failed' }

$distDir = 'dist\kadrik.dist'
if (-not (Test-Path $distDir)) { throw ('Folder not found: ' + $distDir) }
if (Test-Path 'dist\Kadrik') { Remove-Item 'dist\Kadrik' -Recurse -Force }
Rename-Item -LiteralPath $distDir -NewName 'Kadrik' -Force
$newDir = 'dist\Kadrik'
$newDirAbs = Join-Path $PWD $newDir
$issIcon = Join-Path $newDirAbs 'icon.ico'
$issFiles = Join-Path $newDirAbs '*'
if ($isDemo) {
  $c = [char[]](0x041A,0x0430,0x0434,0x0440,0x0438,0x043A)
  $exeName = 'Demo ' + (-join $c) + '.exe'
  Rename-Item -LiteralPath (Join-Path $newDir 'Kadrik.exe') -NewName $exeName -Force
} else {
  $exeName = 'Kadrik.exe'
}
copy-item (Join-Path $PWD 'icon.ico') (Join-Path $newDir 'icon.ico') -Force

function Sign-File($file) {
  if ($env:SIGN_PFX_BASE64 -and $env:SIGN_PFX_PASSWORD) {
    $pfx = Join-Path $env:RUNNER_TEMP ('sign-' + $Edition + '.pfx')
    [IO.File]::WriteAllBytes($pfx, [Convert]::FromBase64String($env:SIGN_PFX_BASE64))
    $cert = New-Object Security.Cryptography.X509Certificates.X509Certificate2($pfx, $env:SIGN_PFX_PASSWORD, 'Exportable,PersistKeySet')
    $sig = Set-AuthenticodeSignature -FilePath $file -Certificate $cert -TimestampServer 'http://timestamp.digicert.com'
    if (-not $sig.SignerCertificate -or $sig.SignerCertificate.Thumbprint -ne $cert.Thumbprint) { throw 'Signing failed' }
    Write-Host ('Signature status: ' + $sig.Status)
    Remove-Item $pfx -Force
  }
}
Sign-File (Join-Path $newDir $exeName)

$out = Join-Path $PWD 'dist'
$appId = if ($isDemo) { 'KadrikDemo' } else { 'Kadrik' }
$appName = if ($isDemo) { 'Kadrik DEMO' } else { 'Kadrik' }
$ruName = if ($isDemo) { 'Кадрик ДЕМО' } else { 'Кадрик' }
$baseName = if ($isDemo) { 'Ustanovka Demo Kadrik' } else { 'Kadrik-Full-Setup' }
$defaultDir = if ($isDemo) { '{autopf}\KadrikDemo' } else { '{autopf}\Kadrik' }
$iss = @"
[Setup]
AppId=$appId
AppName=$appName
AppVersion=1.0.0
AppPublisher=Evgeniy Mamonov
DefaultDirName=$defaultDir
DefaultGroupName=$appName
DisableProgramGroupPage=yes
UninstallDisplayIcon={app}\$exeName
OutputDir=$out
OutputBaseFilename=$baseName
SetupIconFile=$issIcon
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
PrivilegesRequired=lowest
ShowLanguageDialog=no
CloseApplications=yes
[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "ru"; MessagesFile: "compiler:Languages\Russian.isl"
[CustomMessages]
en.AppShortcut=$appName
ru.AppShortcut=$ruName
[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"
[InstallDelete]
Type: files; Name: "{app}\demo.flag"
Type: files; Name: "{app}\full.flag"
Type: files; Name: "{app}\license_AF.dat"
Type: files; Name: "{userappdata}\MAMONOV\.demo_date_AF"
[Registry]
Root: HKCU; Subkey: "Software\MAMONOV"; ValueName: "first_AF"; Flags: deletevalue
[Files]
Source: "$issFiles"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
[Icons]
Name: "{group}\{cm:AppShortcut}"; Filename: "{app}\$exeName"
Name: "{autodesktop}\{cm:AppShortcut}"; Filename: "{app}\$exeName"; Tasks: desktopicon
[Run]
Filename: "{app}\$exeName"; Description: "{cm:LaunchProgram,$appName}"; Flags: nowait postinstall skipifsilent
"@
$issPath = Join-Path $env:RUNNER_TEMP ($Edition + '.iss')
[IO.File]::WriteAllText($issPath, $iss, (New-Object Text.UTF8Encoding $true))
$iscc = @('C:\Program Files (x86)\Inno Setup 6\ISCC.exe', 'C:\Program Files\Inno Setup 6\ISCC.exe') | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $iscc) { choco install innosetup -y --no-progress; if ($LASTEXITCODE -ne 0) { throw 'Inno Setup installation failed' }; $iscc = 'C:\Program Files (x86)\Inno Setup 6\ISCC.exe' }
& $iscc $issPath
if ($LASTEXITCODE -ne 0) { throw 'Installer compilation failed' }
$installer = "$out\$baseName.exe"
if (-not (Test-Path $installer)) { throw ('Installer missing: ' + $installer) }
Sign-File $installer

$check = Join-Path $env:RUNNER_TEMP ('installed-' + $Edition)
if (Test-Path $check) { Remove-Item $check -Recurse -Force }
New-Item -ItemType Directory $check -Force | Out-Null
foreach ($name in @('demo.flag','full.flag','license_AF.dat')) { Set-Content "$check\$name" 'obsolete-test-state' }
$p = Start-Process $installer -ArgumentList @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART','/SP-',"/DIR=`"$check`"") -Wait -PassThru
if ($p.ExitCode -ne 0) { throw 'Installer test failed' }
foreach ($name in @('demo.flag','full.flag','license_AF.dat')) { if (Test-Path "$check\$name") { throw ('Obsolete marker retained: ' + $name) } }
if ((Get-FileHash "$check\$exeName").Hash -ne (Get-FileHash "$newDir\$exeName").Hash) { throw 'Installed binary hash differs' }

Write-Host "Verified $Edition installer: no trial markers; DEMO_EDITION = $mode."
