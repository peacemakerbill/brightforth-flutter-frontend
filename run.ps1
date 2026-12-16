<#
.SYNOPSIS
  Brightforth launcher for Windows. Works in Windows PowerShell 5.1 and PowerShell 7.

.EXAMPLE
  .\run.bat                                 double click or type it, pick from menus
  .\run.ps1 -Platform chrome
  .\run.ps1 -Platform android -EnvName staging -Mode release
  .\run.ps1 -Platform android -ApiHost 192.168.1.20
  .\run.ps1 -Devices
#>
param(
  [string]$Platform = '',
  [string]$Device = '',
  [string]$Mode = '',
  [string]$EnvName = $env:APP_ENV,
  [int]$Port = 2000,
  [string]$ApiHost = $env:BRIGHTFORTH_HOST,
  [switch]$Yes,
  [switch]$Quick,
  [switch]$Devices,
  [switch]$Doctor,
  [Parameter(ValueFromRemainingArguments = $true)]
  [string[]]$Extra = @()
)

$ErrorActionPreference = 'Continue'
Set-Location -LiteralPath $PSScriptRoot
if ($Extra.Count -gt 0 -and $Extra[0] -eq '--') { $Extra = @($Extra | Select-Object -Skip 1) }

function Info([string]$s) { Write-Host "  * $s" -ForegroundColor DarkCyan }
function Fail([string]$s) { Write-Host "  x $s" -ForegroundColor Red }
function Rule { Write-Host ('  ' + ('-' * 60)) -ForegroundColor DarkGray }

function Banner {
  $art = @(
    '              \    |    /',
    '          `.   \   |   /   .''',
    '        ---    .-------.    ---',
    '              /         \',
    '  ___________/___________\___________'
  )
  Write-Host ''
  foreach ($line in $art) {
    Write-Host "  $line" -ForegroundColor Yellow
    if (-not $Quick -and -not $Yes) { Start-Sleep -Milliseconds 90 }
  }
  Write-Host '               B R I G H T F O R T H' -ForegroundColor Green
  Write-Host "  Your future doesn't have to look like your past." -ForegroundColor DarkGray
  Write-Host ''
}

function Menu([string]$Title, [string[]]$Items) {
  if ($Yes -or [Console]::IsInputRedirected) { return 0 }
  Write-Host "  $Title"
  for ($i = 0; $i -lt $Items.Count; $i++) { Write-Host ("     {0}  {1}" -f ($i + 1), $Items[$i]) }
  while ($true) {
    $a = Read-Host "  Choose 1 to $($Items.Count) (Enter for 1)"
    if ($a -eq '') { return 0 }
    $n = 0
    if ([int]::TryParse($a, [ref]$n) -and $n -ge 1 -and $n -le $Items.Count) { return ($n - 1) }
  }
}

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  Fail 'Flutter is not on your PATH. Install it from https://docs.flutter.dev/install and try again.'
  exit 1
}
if ($Devices) { & flutter devices; exit $LASTEXITCODE }
if ($Doctor) { & flutter doctor -v; exit $LASTEXITCODE }

Banner
$interactive = -not $Platform -and -not $Device
$envDir = 'config/env'
$known = 'development.local', 'development', 'staging', 'production'
$found = @(Get-ChildItem -Path $envDir -Filter *.json -ErrorAction SilentlyContinue | ForEach-Object { $_.BaseName })
$envs = @($known | Where-Object { $found -contains $_ }) + @($found | Where-Object { $known -notcontains $_ })
if ($envs.Count -eq 0) { Fail "No environment files found in $envDir"; exit 1 }
if (-not $EnvName) {
  if ($interactive) { $EnvName = $envs[(Menu 'Which environment?' $envs)] } else { $EnvName = $envs[0] }
}
$EnvName = $EnvName -replace '\.json$', ''
$envFile = "$envDir/$EnvName.json"
if (-not (Test-Path $envFile)) { Fail "There is no $envFile. Available: $($envs -join ', ')"; exit 1 }
if ($ApiHost) {
  New-Item -ItemType Directory -Force '.dart_tool' | Out-Null
  $text = (Get-Content $envFile -Raw) -replace '://(localhost|127\.0\.0\.1)', ('://' + $ApiHost)
  $envFile = '.dart_tool/brightforth-env.json'
  [System.IO.File]::WriteAllText((Join-Path $PSScriptRoot $envFile), $text)
}
try { $cfg = Get-Content $envFile -Raw | ConvertFrom-Json } catch { Fail "$envFile is not valid JSON"; exit 1 }

Info "Environment: $EnvName"
$port0 = 9101
foreach ($s in 'auth', 'social', 'messenger', 'funding', 'wallet', 'ai') {
  $url = $cfg.($s.ToUpper() + '_URL')
  if (-not $url) { $url = "http://localhost:$port0" }
  if ($url -match 'example\.com') { Write-Host ("      --    {0,-10} placeholder, edit {1}.json" -f $s, $EnvName) -ForegroundColor DarkGray }
  else {
    $up = $false
    $c = New-Object System.Net.Sockets.TcpClient
    try { $u = [Uri]$url; $up = $c.ConnectAsync($u.Host, $u.Port).Wait(700) -and $c.Connected } catch { } finally { $c.Close() }
    if ($up) { Write-Host ("      UP    {0,-10} {1}" -f $s, $url) -ForegroundColor Green }
    else { Write-Host ("      DOWN  {0,-10} {1}" -f $s, $url) -ForegroundColor Red }
  }
  $port0++
}
Write-Host ''

if (-not $Platform -and -not $Device) {
  $ids = @('chrome', 'web-server', 'windows', 'android')
  $labels = @('Web, in Chrome', 'Web, open in any browser', 'Windows desktop app', 'Android phone or emulator')
  $Platform = $ids[(Menu 'Where do you want to run Brightforth?' $labels)]
  if (-not $Mode) {
    $Mode = @('debug', 'profile', 'release')[(Menu 'Which mode?' @('Debug, with hot reload', 'Profile, for measuring performance', 'Release, as users get it'))]
  }
}
if (-not $Mode) { $Mode = 'debug' }
if ('debug', 'profile', 'release' -notcontains $Mode) { Fail 'Mode must be debug, profile or release'; exit 2 }

$cmd = @('run')
$folder = ''
if ($Device) { $cmd += @('-d', $Device) }
else {
  switch ($Platform) {
    { $_ -in 'chrome', 'web' } { $folder = 'web'; $cmd += @('-d', 'chrome', '--web-port', "$Port") }
    'web-server'               { $folder = 'web'; $cmd += @('-d', 'web-server', '--web-port', "$Port") }
    'windows'                  { $folder = 'windows'; $cmd += @('-d', 'windows') }
    'android' {
      $folder = 'android'
      $all = @((& flutter devices --machine | Out-String | ConvertFrom-Json) | ForEach-Object { $_ })
      $dev = $all | Where-Object { $_.targetPlatform -like 'android*' } | Select-Object -First 1
      if (-not $dev) { Fail 'No Android device found. Connect a phone or start an emulator, then check: .\run.ps1 -Devices'; exit 1 }
      $Device = $dev.id
      $cmd += @('-d', $Device)
    }
    default { Fail "Unknown platform: $Platform (use chrome, web-server, windows or android)"; exit 2 }
  }
}

if ($folder -and -not (Test-Path $folder)) {
  Info "Adding the $folder platform folder (first time only)"
  $hadTest = Test-Path 'test/widget_test.dart'
  & flutter create . "--platforms=$folder" --project-name brightforth_frontend --org com.brightforth
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
  if (-not $hadTest) { Remove-Item 'test/widget_test.dart' -ErrorAction SilentlyContinue }
}

if ($Platform -eq 'android' -and -not $ApiHost) {
  if (Get-Command adb -ErrorAction SilentlyContinue) {
    foreach ($p in 9101..9108) { & adb -s $Device reverse "tcp:$p" "tcp:$p" | Out-Null }
    Info "Forwarded the backend ports to $Device with adb reverse"
  } else {
    Info 'adb was not found. If the app cannot reach the backend, run: .\run.ps1 -Platform android -ApiHost YOUR_LAN_IP'
  }
}

$cmd += "--dart-define-from-file=$envFile"
if ($ApiHost) { $cmd += "--dart-define=HOST=$ApiHost" }
if ($Mode -ne 'debug') { $cmd += "--$Mode" }
if ($Extra.Count -gt 0) { $cmd += $Extra }

foreach ($p in 'android', 'web', 'windows') {
  $from = Join-Path $PSScriptRoot "tool/icons/$p"
  if ((Test-Path $p) -and (Test-Path $from)) {
    Get-ChildItem $from -Recurse -File | ForEach-Object {
      $dest = Join-Path $PSScriptRoot ("$p" + $_.FullName.Substring($from.Length))
      if (Test-Path (Split-Path $dest)) { Copy-Item $_.FullName $dest -Force }
    }
  }
}
Info 'Getting packages'
& flutter pub get | Out-Null
if ($LASTEXITCODE -ne 0) { Fail 'flutter pub get failed. Run it yourself to see why.'; exit 1 }
Rule
if ($Platform -in 'chrome', 'web', 'web-server') { Write-Host "  Opens at  http://localhost:$Port" -ForegroundColor Yellow }
Write-Host "  Command   flutter $($cmd -join ' ')" -ForegroundColor DarkGray
Write-Host '  Keys      r hot reload, R hot restart, q quit'
Rule
& flutter @cmd
exit $LASTEXITCODE
