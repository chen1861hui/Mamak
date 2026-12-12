# Full regression: practice bench, order variants, business day, kill-and-resume
# matrix, limits and the two-process co-op day with a host restart.
#   powershell -File qa\regress.ps1 -Godot <console exe> [-Pack build\KedaiMamak.pck] [-Log build\regress.log]
param(
	[string]$Godot = "$env:TEMP\mamak-godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe",
	[string]$Pack = "",
	[string]$Log = "",
	[int]$Port = 27418
)
$ErrorActionPreference = "Continue"
if (-not (Test-Path $Godot) -and (Test-Path "$env:LOCALAPPDATA\Temp\mamak-godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe")) {
	$Godot = "$env:LOCALAPPDATA\Temp\mamak-godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe"
}
# Godot prints UTF-8; read it as such so Chinese text survives into the log.
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
$source = if ($Pack -ne "") { @("--main-pack", (Resolve-Path $Pack).Path) } else { @("--path", "game") }
$work = Join-Path $env:TEMP ("mamak-regress-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force $work | Out-Null
$summary = New-Object System.Collections.Generic.List[string]
$bad = 0

function Run-Case([string]$name, [string]$script, [string[]]$extra, [hashtable]$envs, [switch]$expectExit) {
	$envs["MAMAK_PORT"] = "$Port"
	foreach ($k in $envs.Keys) { Set-Item "env:$k" $envs[$k] }
	$out = & $Godot --headless @source --fixed-fps 60 --script "$root\qa\$script" -- @extra 2>&1 | ForEach-Object { "$_" }
	$code = $LASTEXITCODE
	foreach ($k in $envs.Keys) { Remove-Item "env:$k" -ErrorAction SilentlyContinue }
	$pass = ($out | Where-Object { $_ -like "PASS:*" }).Count
	$fails = $out | Where-Object { $_ -like "FAIL:*" -or $_ -like "SCRIPT ERROR*" }
	$line = "{0,-34} pass {1,3}  fail {2}" -f $name, $pass, $fails.Count
	$script:summary.Add($line)
	Write-Host $line
	foreach ($f in $fails) { Write-Host "    $f"; $script:summary.Add("    $f") }
	if ($fails.Count -gt 0 -or $pass -eq 0) { $script:bad++ }
	return $out
}

$tips = Join-Path $work "tips.cfg"
foreach ($variant in @(@(), @("--order"), @("--order","--bare"), @("--order","--plate-later"))) {
	$save = Join-Path $work ("bench-" + [guid]::NewGuid().ToString("N") + ".txt")
	Run-Case ("bench " + ($variant -join " ")) "stall_smoke.gd" $variant @{MAMAK_SAVE=$save; MAMAK_QA_TIPS=""} | Out-Null
}
$dir = Join-Path $work "day"; New-Item -ItemType Directory -Force $dir | Out-Null
Run-Case "business day 1 + day 2" "business_smoke.gd" @("--day") @{MAMAK_SAVE="$dir\save.txt"; MAMAK_QA_DIR=$dir} | Out-Null
$dir = Join-Path $work "limits"; New-Item -ItemType Directory -Force $dir | Out-Null
Run-Case "cash / transit / bankruptcy" "business_smoke.gd" @("--limits") @{MAMAK_SAVE="$dir\save.txt"; MAMAK_QA_DIR=$dir} | Out-Null
$dir = Join-Path $work "plates"; New-Item -ItemType Directory -Force $dir | Out-Null
Run-Case "plates & dishwashing" "business_smoke.gd" @("--plates") @{MAMAK_SAVE="$dir\save.txt"; MAMAK_QA_DIR=$dir} | Out-Null
$dir = Join-Path $work "patience"; New-Item -ItemType Directory -Force $dir | Out-Null
Run-Case "patience & walk-out" "business_smoke.gd" @("--patience") @{MAMAK_SAVE="$dir\save.txt"; MAMAK_QA_DIR=$dir} | Out-Null
$dir = Join-Path $work "layout"; New-Item -ItemType Directory -Force $dir | Out-Null
Run-Case "corner layout & routes" "business_smoke.gd" @("--layout") @{MAMAK_SAVE="$dir\save.txt"; MAMAK_QA_DIR=$dir} | Out-Null
$dir = Join-Path $work "griddle"; New-Item -ItemType Directory -Force $dir | Out-Null
Run-Case "griddle slots & order rail" "business_smoke.gd" @("--griddle") @{MAMAK_SAVE="$dir\save.txt"; MAMAK_QA_DIR=$dir} | Out-Null
$dir = Join-Path $work "cashier"; New-Item -ItemType Directory -Force $dir | Out-Null
Run-Case "BAYAR POS & cashier flow" "business_smoke.gd" @("--cashier") @{MAMAK_SAVE="$dir\save.txt"; MAMAK_QA_DIR=$dir} | Out-Null
$dir = Join-Path $work "computer"; New-Item -ItemType Directory -Force $dir | Out-Null
Run-Case "computer / staff / expansion" "business_smoke.gd" @("--computer") @{MAMAK_SAVE="$dir\save.txt"; MAMAK_QA_DIR=$dir} | Out-Null
foreach ($mode in @("economy","rush")) {
	$dir = Join-Path $work $mode; New-Item -ItemType Directory -Force $dir | Out-Null
	Run-Case $mode "business_smoke.gd" @("--$mode") @{MAMAK_SAVE="$dir\save.txt"; MAMAK_QA_DIR=$dir} | Out-Null
}
$matrix = @("knead","one_side","await_pay","mid_sale","paid","transit","unloading","apron","stocked","sink_half","patience_low") | ForEach-Object { @{cp=$_; crash=$false} }
$matrix += @("knead","one_side","await_pay","mid_sale","paid","transit","sink_half","patience_low") | ForEach-Object { @{cp=$_; crash=$true} }
foreach ($m in $matrix) {
	$tag = $m.cp + $(if ($m.crash) { "-kill" } else { "" })
	$dir = Join-Path $work $tag; New-Item -ItemType Directory -Force $dir | Out-Null
	$envs = @{MAMAK_SAVE="$dir\save.txt"; MAMAK_QA_DIR=$dir}
	$flag = if ($m.crash) { @("--crash") } else { @() }
	Run-Case ("quit at " + $tag) "business_smoke.gd" (@("--stop=" + $m.cp) + $flag) $envs | Out-Null
	Run-Case ("  reopen " + $tag) "business_smoke.gd" (@("--resume=" + $m.cp) + $flag) $envs | Out-Null
}

# Four real processes over ENet in real time: the host and three friends. The host
# quits and relaunches mid-day; friends rejoin in reverse order; a fifth is refused.
$coop = Join-Path $work "coop"; New-Item -ItemType Directory -Force $coop | Out-Null
$env:MAMAK_COOP_QA = $coop
$env:MAMAK_SAVE = "$coop\host-save.txt"
$env:MAMAK_PORT = "$Port"
# Start-Process joins arguments verbatim, so paths with spaces need quotes.
function Quote([string[]]$list) { $list | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } } }
function Launch([string]$name, [string[]]$extra) {
	$argv = @("--headless") + $source + @("--script", "$root\qa\coop_smoke.gd", "--") + $extra
	Start-Process $Godot -ArgumentList (Quote $argv) -RedirectStandardOutput "$coop\$name.log" -RedirectStandardError "$coop\$name.err" -NoNewWindow -PassThru
}
$h1 = Launch "host1" @("--host","--phase=1")
$friends = 1..4 | ForEach-Object { Launch "friend$_" @("--guest","--slot=$_") }
$h1.WaitForExit()
$h2 = Launch "host2" @("--host","--phase=2")
$h2.WaitForExit()
$friends | ForEach-Object { $_.WaitForExit() }
Remove-Item env:MAMAK_COOP_QA, env:MAMAK_SAVE, env:MAMAK_PORT -ErrorAction SilentlyContinue
foreach ($part in @("host1","friend1","friend2","friend3","friend4","host2")) {
	$text = @(Get-Content -Encoding UTF8 "$coop\$part.log") + @(Get-Content -Encoding UTF8 "$coop\$part.err")
	$pass = ($text | Where-Object { $_ -like "PASS:*" }).Count
	$fails = $text | Where-Object { $_ -like "FAIL:*" -or $_ -like "SCRIPT ERROR*" }
	$line = "{0,-34} pass {1,3}  fail {2}" -f ("co-op " + $part), $pass, $fails.Count
	$summary.Add($line); Write-Host $line
	foreach ($f in $fails) { Write-Host "    $f"; $summary.Add("    $f") }
	foreach ($note in ($text | Where-Object { $_ -like "host*" })) { $summary.Add("    $note") }
	if ($fails.Count -gt 0 -or $pass -eq 0) { $bad++ }
}

$summary.Add($(if ($bad -eq 0) { "ALL GREEN" } else { "$bad case(s) failed" }))
if ($Log -ne "") { $summary | Set-Content -Encoding utf8 $Log }
Write-Host ($summary[-1])
exit $bad
