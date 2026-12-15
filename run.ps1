<#
.SYNOPSIS
  Brightforth launcher for Windows. Works in Windows PowerShell 5.1 and PowerShell 7.

.EXAMPLE
  .\run.bat                                 double click or type it, pick from menus
  .\run.ps1 -Platform chrome
  .\run.ps1 -Platform android -Mode release
  .\run.ps1 -Platform android -ApiHost 192.168.1.20
  .\run.ps1 -Devices
#>
param(
  [string]$Platform = '',
  [string]$Device = '',
  [string]$Mode = '',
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
$backend = if ($ApiHost) { $ApiHost } else { 'localhost' }
Info "Backend on $backend"
$port0 = 9101
$down = $false
foreach ($s in 'auth', 'social', 'messenger', 'funding', 'wallet', 'ai') {
  $up = $false
  $c = New-Object System.Net.Sockets.TcpClient
  try { $up = $c.ConnectAsync($backend, $port0).Wait(700) -and $c.Connected } catch { } finally { $c.Close() }
  if ($up) { Write-Host ("      UP    {0,-10} {1}" -f $s, $port0) -ForegroundColor Green }
  else { Write-Host ("      DOWN  {0,-10} {1}" -f $s, $port0) -ForegroundColor Red; $down = $true }
  $port0++
}
if ($down) { Write-Host '    Some services are not running. Start the backend first.' -ForegroundColor DarkGray }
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

if ($ApiHost) { $cmd += "--dart-define=HOST=$ApiHost" }
if ($Mode -ne 'debug') { $cmd += "--$Mode" }
if ($Extra.Count -gt 0) { $cmd += $Extra }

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
