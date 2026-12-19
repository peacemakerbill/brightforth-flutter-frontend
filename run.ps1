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

# ---------------------------------------------------------------- terminal
$esc = [string][char]27
$script:Vt = $false
$script:Fancy = $false
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
if (-not [Console]::IsOutputRedirected -and -not $env:NO_COLOR) {
  if ($PSVersionTable.PSVersion.Major -ge 7) { $script:Vt = $true }
  else {
    # Windows PowerShell 5.1 has to ask the console to understand colour codes.
    try {
      Add-Type -Namespace Brightforth -Name Native -MemberDefinition @'
[DllImport("kernel32.dll")] public static extern IntPtr GetStdHandle(int handle);
[DllImport("kernel32.dll")] public static extern bool GetConsoleMode(IntPtr handle, out int mode);
[DllImport("kernel32.dll")] public static extern bool SetConsoleMode(IntPtr handle, int mode);
'@
      $h = [Brightforth.Native]::GetStdHandle(-11)
      $m = 0
      if ([Brightforth.Native]::GetConsoleMode($h, [ref]$m)) { $script:Vt = [Brightforth.Native]::SetConsoleMode($h, ($m -bor 4)) }
    } catch { $script:Vt = $false }
  }
}
# The logo uses quarter blocks, which Windows Terminal and most modern terminals draw. The old console font may not.
if ($script:Vt -and ($env:WT_SESSION -or $env:TERM_PROGRAM -or $env:ConEmuANSI -or $PSVersionTable.PSVersion.Major -ge 7)) { $script:Fancy = $true }
$animate = $script:Fancy -and -not $Quick -and -not $Yes -and -not [Console]::IsInputRedirected

if ($script:Vt) {
  $CO = "${esc}[38;2;255;90;54m"; $WH = "${esc}[38;2;247;247;248m"; $MU = "${esc}[38;2;154;154;166m"
  $OKC = "${esc}[38;2;74;222;128m"; $ERC = "${esc}[38;2;255;107;107m"; $INKBG = "${esc}[48;2;16;16;20m"
  $B = "${esc}[1m"; $R = "${esc}[0m"
} else { $CO = ''; $WH = ''; $MU = ''; $OKC = ''; $ERC = ''; $INKBG = ''; $B = ''; $R = '' }
if ($script:Fancy) { $DOT = [string][char]0x25CF; $PTR = [string][char]0x203A; $V = [string][char]0x2502; $H = [string][char]0x2500
  $TL = [string][char]0x256D; $TR = [string][char]0x256E; $BL = [string][char]0x2570; $BR = [string][char]0x256F }
else { $DOT = 'o'; $PTR = '>'; $V = '|'; $H = '-'; $TL = '+'; $TR = '+'; $BL = '+'; $BR = '+' }
$Tagline = "Your future doesn't have to look like your past."
$script:BW = 76
$cols = 80
try { $cols = [Console]::WindowWidth } catch { }
if ($cols -lt 80) { $script:BW = 52 }

function Out([string]$s) { [Console]::Out.Write($s) }
function Say([string]$s) { [Console]::Out.Write($s + "`n") }
function Info([string]$s) { Say "  ${CO}${DOT}${R} $s" }
function Fail([string]$s) { Say "  ${ERC}${DOT}${R} $s" }

# One row of the dark panel the logo sits on.
function Panel-Text([string]$text, [int]$width) {
  $left = [int][math]::Floor(($script:BW - $width) / 2)
  $right = $script:BW - $width - $left
  Say ("  ${INKBG}" + (' ' * $left) + $text + "${INKBG}" + (' ' * $right) + $R)
}
function Panel-Rule {
  $sb = New-Object System.Text.StringBuilder
  $half = [int][math]::Floor($script:BW / 2)
  for ($i = 0; $i -lt $script:BW; $i++) {
    $d = if ($i -lt $half) { $i } else { $script:BW - 1 - $i }
    $t = [int][math]::Floor($d * 100 / $half)
    $r = 16 + [int][math]::Floor(239 * $t / 100); $g = 16 + [int][math]::Floor(74 * $t / 100); $b = 20 + [int][math]::Floor(34 * $t / 100)
    [void]$sb.Append("${esc}[38;2;${r};${g};${b}m" + [string][char]0x2501)
  }
  Say ("  ${INKBG}" + $sb.ToString() + $R)
}

function Draw-Logo([string]$size) {
  $meta = $script:Logo[$size]
  $rows = $meta.Rows; $width = $meta.Cols; $per = $meta.Per; $segs = $meta.Segs
  $script:BW = $width
  if ($animate) {
    # Lay down the empty panel, then wipe the logo in from the left: the chevrons first, then the name.
    for ($r = 0; $r -lt $rows; $r++) { Say ("  ${INKBG}" + (' ' * $width) + $R) }
    Out "${esc}[${rows}A"
    for ($k = 0; $k -lt $segs; $k++) {
      for ($r = 0; $r -lt $rows; $r++) {
        $seg = ($script:Logo["${size}T${r}"][$k]).Replace('<E>', $esc)
        $col = $k * $per + 3
        Out "${esc}[${col}G${seg}${esc}[1B"
      }
      Out "${esc}[${rows}A"
      Start-Sleep -Milliseconds 35
    }
    Out "`r${esc}[${rows}B"
  } else {
    for ($r = 0; $r -lt $rows; $r++) {
      $line = ($script:Logo["${size}T${r}"] -join '').Replace('<E>', $esc)
      Say "  $line"
    }
  }
}

function Banner {
  $ver = ''
  $m = Select-String -Path 'pubspec.yaml' -Pattern '^version:\s*([^+\s]+)' -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($m) { $ver = $m.Matches[0].Groups[1].Value }
  Say ''
  $art = Join-Path $PSScriptRoot 'tool/logo-art.ps1'
  if ($script:Fancy -and (Test-Path $art)) {
    . $art
    $size = if ($cols -ge 118) { 'L' } elseif ($cols -ge 100) { 'M' } elseif ($cols -lt 80) { 'C' } else { 'W' }
    Draw-Logo $size
    $sub = 'Flutter app'; if ($ver) { $sub = "Flutter app  $ver" }
    Panel-Text "${MU}${Tagline}" $Tagline.Length
    Panel-Text "${CO}${sub}" $sub.Length
    Panel-Rule
    Panel-Text '' 0
  } else {
    Say "  ${CO}${B}>>${R} ${B}${WH}bright${CO}forth${R}"
    Say "  ${MU}${Tagline}${R}"
  }
  Say ''
}

function Box-Top([string]$title) {
  Say ("  ${MU}${TL}${H} ${R}${B}${title}${R}${MU} " + ($H * ($script:BW - 5 - $title.Length)) + "${TR}${R}")
}
function Box-Row([string]$text) {
  if ($script:Fancy) { Say ("  ${MU}${V}${R} ${text}${esc}[" + ($script:BW + 2) + "G${MU}${V}${R}") }
  else { Say "  $V $text" }
}
function Box-Bottom { Say ("  ${MU}${BL}" + ($H * ($script:BW - 2)) + "${BR}${R}") }

# Arrow keys or a number. A finished menu folds into one line.
function Menu([string]$Title, [string[]]$Items) {
  if ($Yes -or [Console]::IsInputRedirected -or [Console]::IsOutputRedirected) { return 0 }
  if (-not $script:Fancy) {
    Say "  $Title"
    for ($i = 0; $i -lt $Items.Count; $i++) { Say ("     {0}  {1}" -f ($i + 1), $Items[$i]) }
    while ($true) {
      $a = Read-Host "  Choose 1 to $($Items.Count) (Enter for 1)"
      if ($a -eq '') { return 0 }
      $n = 0
      if ([int]::TryParse($a, [ref]$n) -and $n -ge 1 -and $n -le $Items.Count) { return ($n - 1) }
    }
  }
  $n = $Items.Count
  $cur = 0
  $done = $false
  Say "  ${B}${Title}${R}  ${MU}up and down, then Enter. A number works too.${R}"
  [Console]::CursorVisible = $false
  while (-not $done) {
    for ($i = 0; $i -lt $n; $i++) {
      if ($i -eq $cur) { Say ("${esc}[2K   ${CO}${PTR}${R} ${CO}" + ($i + 1) + "${R}  ${B}" + $Items[$i] + $R) }
      else { Say ("${esc}[2K     ${MU}" + ($i + 1) + "${R}  " + $Items[$i]) }
    }
    $key = [Console]::ReadKey($true)
    if ($key.Key -eq 'UpArrow') { $cur = ($cur + $n - 1) % $n }
    elseif ($key.Key -eq 'DownArrow') { $cur = ($cur + 1) % $n }
    elseif ($key.Key -eq 'Enter') { $done = $true }
    elseif ($key.KeyChar -ge '1' -and $key.KeyChar -le '9' -and ([int][string]$key.KeyChar) -le $n) { $cur = [int][string]$key.KeyChar - 1; $done = $true }
    if (-not $done) { Out "${esc}[${n}A" }
  }
  $up = $n + 1
  Out "${esc}[${up}A${esc}[J"
  [Console]::CursorVisible = $true
  Say "  ${CO}${DOT}${R} ${Title}  ${B}$($Items[$cur])${R}"
  return $cur
}

# Runs a command behind a small spinner of the two chevrons. Returns the exit code.
function Spin([string]$Message, [string]$Command, [string[]]$Arguments) {
  $exe = (Get-Command $Command -ErrorAction SilentlyContinue | Select-Object -First 1).Source
  if ($script:Fancy -and $exe) {
    try {
      $log = [System.IO.Path]::GetTempFileName(); $err = [System.IO.Path]::GetTempFileName()
      $p = Start-Process -FilePath $exe -ArgumentList $Arguments -NoNewWindow -PassThru -RedirectStandardOutput $log -RedirectStandardError $err
      $null = $p.Handle
      $f = 0
      [Console]::CursorVisible = $false
      while (-not $p.HasExited) {
        switch ($f % 4) { 0 { $a = $MU; $b = $MU } 1 { $a = $WH; $b = $MU } 2 { $a = $WH; $b = $CO } default { $a = $MU; $b = $CO } }
        Out "`r  ${a}${PTR}${b}${PTR}${R}  ${Message}"
        $f++
        Start-Sleep -Milliseconds 110
      }
      $p.WaitForExit()
      Out "`r${esc}[2K"
      [Console]::CursorVisible = $true
      $code = $p.ExitCode
      if ($code -ne 0) { Get-Content $log, $err -Tail 12 | ForEach-Object { Say "      $_" } }
      Remove-Item $log, $err -ErrorAction SilentlyContinue
      return $code
    } catch { [Console]::CursorVisible = $true }
  }
  & $Command @Arguments | Out-Null
  return $LASTEXITCODE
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

Box-Top "Backend  $EnvName"
$port0 = 9101
$down = $false
foreach ($s in 'auth', 'social', 'messenger', 'funding', 'wallet', 'ai') {
  $url = $cfg.($s.ToUpper() + '_URL')
  if (-not $url) { $url = "http://localhost:$port0" }
  if ($url -match 'example\.com') { $state = 'edit'; $colour = $MU }
  else {
    $up = $false
    $c = New-Object System.Net.Sockets.TcpClient
    try { $u = [Uri]$url; $up = $c.ConnectAsync($u.Host, $u.Port).Wait(700) -and $c.Connected } catch { } finally { $c.Close() }
    if ($up) { $state = 'up'; $colour = $OKC } else { $state = 'down'; $colour = $ERC; $down = $true }
  }
  if ($script:Fancy) { Box-Row ("${colour}${DOT}${R}  " + $s.PadRight(10) + "${MU}${url}${R}${esc}[" + ($script:BW - 6) + "G${colour}${state}${R}") }
  else { Say ('    {0,-5} {1,-10} {2}' -f $state, $s, $url) }
  $port0++
}
Box-Bottom
if ($down) { Say "  ${MU}Some services are not answering. To start the local backend: cd ..\brightforth; bash dev.sh start${R}" }
Say ''

$platformLabel = ''
if (-not $Platform -and -not $Device) {
  $ids = @('chrome', 'web-server', 'windows', 'android')
  $labels = @('Web, in Chrome', 'Web, open in any browser', 'Windows desktop app', 'Android phone or emulator')
  $pick = Menu 'Where do you want to run Brightforth?' $labels
  $Platform = $ids[$pick]; $platformLabel = $labels[$pick]
  if (-not $Mode) {
    $Mode = @('debug', 'profile', 'release')[(Menu 'Which mode?' @('Debug, with hot reload', 'Profile, for measuring performance', 'Release, as users get it'))]
  }
}
if (-not $Mode) { $Mode = 'debug' }
if (-not $platformLabel) { $platformLabel = if ($Platform) { $Platform } else { $Device } }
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
$code = Spin 'Getting packages' 'flutter' @('pub', 'get')
if ($code -ne 0) { Fail 'flutter pub get failed. Run it yourself to see why.'; exit 1 }
Info 'Packages are up to date'
Say ''

Box-Top 'Launch'
Box-Row "${MU}Platform     ${R}${B}${platformLabel}${R}"
Box-Row "${MU}Environment  ${R}${B}${EnvName}${R}"
Box-Row "${MU}Mode         ${R}${B}${Mode}${R}"
if ($Platform -in 'chrome', 'web', 'web-server') { Box-Row "${MU}Opens at     ${R}${CO}${B}http://localhost:${Port}${R}" }
Box-Bottom
Say "  ${MU}flutter $($cmd -join ' ')${R}"
Say ''
Say "  ${CO}r${R} hot reload     ${CO}R${R} hot restart     ${CO}q${R} quit"
Say ''
& flutter @cmd
exit $LASTEXITCODE
