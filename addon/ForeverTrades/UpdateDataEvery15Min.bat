@echo off
rem Forever Trades: leave this window open while you play; every 15 minutes it puts the newest prices into the addon.
rem In the game, type /reload whenever you want to use them.
title Forever Trades prices (close this window to stop)
set "FT_BAT=%~f0"
set "FT_LOOP=1"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$s=[IO.File]::ReadAllText($env:FT_BAT); Invoke-Expression $s.Substring($s.LastIndexOf('#PS'+'-START#'))"
pause
exit /b
#PS-START#
# Everything below is PowerShell, run by the line above. It finds the ForeverTrades addon folder of the game itself,
# so this file works from anywhere (a copy on the Desktop included), and says exactly what it updated.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }
$url = 'https://dargeron.github.io/forever-trades/data/ForeverTrades_Data.lua'

function Get-PriceDate($text) {
  if ($text -match 'generated = (\d+)') { return ([DateTimeOffset]::FromUnixTimeSeconds([int64]$Matches[1])).LocalDateTime.ToString('d MMM yyyy, HH:mm') }
  return 'no prices yet'
}

function Find-AddonFolders {
  $roots = @()
  # the running game, then the installed ones, then the usual places on every disk
  try { Get-Process -Name 'Wow*' -ErrorAction SilentlyContinue | ForEach-Object { if ($_.Path) { $roots += (Split-Path -Parent $_.Path) } } } catch { }
  foreach ($key in 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*') {
    try {
      Get-ItemProperty -Path $key -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like 'World of Warcraft*' -and $_.InstallLocation } |
        ForEach-Object { $roots += $_.InstallLocation; $roots += (Split-Path -Parent $_.InstallLocation.TrimEnd('\')) }
    } catch { }
  }
  try {
    foreach ($d in [IO.DriveInfo]::GetDrives()) {
      if ($d.DriveType -ne 'Fixed' -or -not $d.IsReady) { continue }
      foreach ($p in 'Program Files (x86)', 'Program Files', '', 'Games', 'Juegos', 'Battle.net', 'Blizzard') {
        $roots += [IO.Path]::Combine($d.Name, $p, 'World of Warcraft')
      }
    }
  } catch { }
  if ($env:FT_EXTRA_ROOT) { $roots += $env:FT_EXTRA_ROOT }

  $places = @(Split-Path -Parent $env:FT_BAT)
  foreach ($r in ($roots | Where-Object { $_ } | Select-Object -Unique)) {
    if (-not (Test-Path -LiteralPath $r)) { continue }
    $games = @($r) + @(Get-ChildItem -LiteralPath $r -Directory -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })
    foreach ($g in $games) { $places += [IO.Path]::Combine($g, 'Interface', 'AddOns', 'ForeverTrades') }
  }
  $places | Where-Object { Test-Path -LiteralPath ([IO.Path]::Combine($_, 'ForeverTrades.toc')) } |
    ForEach-Object { (Get-Item -LiteralPath $_).FullName } | Select-Object -Unique
}

function Update-Prices {
  $folders = @(Find-AddonFolders)
  if ($folders.Count -eq 0) {
    Write-Host 'I could not find the ForeverTrades addon in your World of Warcraft folder.' -ForegroundColor Yellow
    Write-Host 'Put this file inside  Interface\AddOns\ForeverTrades  of your WoW: Forever folder and run it from there.'
    return
  }
  $tmp = [IO.Path]::Combine([IO.Path]::GetTempPath(), 'ForeverTrades_Data.' + [guid]::NewGuid().ToString('N') + '.lua')
  try {
    Invoke-WebRequest -UseBasicParsing -Uri ($url + '?t=' + [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()) -OutFile $tmp
    $text = [IO.File]::ReadAllText($tmp)
  } catch {
    Write-Host ('Could not download the prices: ' + $_.Exception.Message) -ForegroundColor Red
    return
  }
  if ($text.Length -lt 200 -or $text -notmatch 'ForeverTradesData = \{') {
    Remove-Item -LiteralPath $tmp -ErrorAction SilentlyContinue
    Write-Host 'The download looks wrong; the old prices were kept.' -ForegroundColor Red
    return
  }
  $new = Get-PriceDate $text
  foreach ($f in $folders) {
    $file = [IO.Path]::Combine($f, 'ForeverTrades_Data.lua')
    $old = 'none'
    try { $old = Get-PriceDate ([IO.File]::ReadAllText($file)) } catch { }
    try {
      Copy-Item -LiteralPath $tmp -Destination $file -Force
      if ([IO.File]::ReadAllText($file) -ne $text) { throw 'the file did not change' }
      Write-Host ('UPDATED  ' + $file) -ForegroundColor Green
      Write-Host ('         prices were from: ' + $old + '   now from: ' + $new)
    } catch {
      Write-Host ('NOT updated  ' + $file + ': ' + $_.Exception.Message) -ForegroundColor Red
      Write-Host '         Right-click this file and choose "Run as administrator", then try again.'
    }
  }
  Remove-Item -LiteralPath $tmp -ErrorAction SilentlyContinue
  Write-Host 'In the game, type /reload'
}

if ($env:FT_LOOP -eq '1') {
  while ($true) { Write-Host ('--- ' + (Get-Date).ToString('HH:mm')); Update-Prices; Start-Sleep -Seconds 900 }
} else { Update-Prices }
