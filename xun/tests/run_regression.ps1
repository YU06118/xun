# 《醺》v1.3 规则基线 headless 一键回归
# 遍历 tests/test_*.gd + validate_data.gd，逐脚本跑 headless，汇总 pass/fail/SCRIPT ERROR。
# 用法：在 xun 目录下执行  pwsh -File tests/run_regression.ps1
# 退出码：0=全部通过且无 SCRIPT ERROR；1=存在失败或脚本错误。

$ErrorActionPreference = "Continue"
$env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'

$ProjectDir = Split-Path -Parent $PSScriptRoot
$Godot = "D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe"
if (-not (Test-Path $Godot)) {
	Write-Host "找不到 Godot: $Godot" -ForegroundColor Red
	exit 1
}

$scripts = Get-ChildItem -Path $PSScriptRoot -File -Filter "test_*.gd" | Sort-Object Name
$validate = Join-Path $PSScriptRoot "validate_data.gd"

$totalPass = 0
$totalFail = 0
$scriptErrors = 0
$results = @()

function Invoke-Test([string]$scriptPath) {
	$name = Split-Path $scriptPath -Leaf
	$out = & $Godot --headless --path $ProjectDir --script "res://tests/$name" 2>&1
	$outText = ($out | Out-String)

	$pass = 0
	$fail = 0
	if ($outText -match "RESULT pass=(\d+)\s+fail=(\d+)") {
		$pass = [int]$Matches[1]
		$fail = [int]$Matches[2]
	}
	$errCount = ([regex]::Matches($outText, "SCRIPT ERROR")).Count

	return [PSCustomObject]@{
		Name       = $name
		Pass       = $pass
		Fail       = $fail
		ScriptErr  = $errCount
		Raw        = $outText
	}
}

foreach ($script in $scripts) {
	$r = Invoke-Test $script.FullName
	$results += $r
	$totalPass += $r.Pass
	$totalFail += $r.Fail
	if ($r.ScriptErr -gt 0) { $scriptErrors += $r.ScriptErr }
	$status = if ($r.Fail -eq 0 -and $r.ScriptErr -eq 0) { "PASS" } else { "FAIL" }
	Write-Host ("[{0}] {1} pass={2} fail={3} script_err={4}" -f $status, $r.Name, $r.Pass, $r.Fail, $r.ScriptErr)
}

# 数据校验（GDScript 侧）
if (Test-Path $validate) {
	$r = Invoke-Test $validate
	$results += $r
	$totalPass += $r.Pass
	$totalFail += $r.Fail
	if ($r.ScriptErr -gt 0) { $scriptErrors += $r.ScriptErr }
	$status = if ($r.Fail -eq 0 -and $r.ScriptErr -eq 0) { "PASS" } else { "FAIL" }
	Write-Host ("[{0}] {1} pass={2} fail={3} script_err={4}" -f $status, $r.Name, $r.Pass, $r.Fail, $r.ScriptErr)
}

Write-Host "----------------------------------------"
Write-Host ("RESULT pass={0} fail={1} script_error={2}" -f $totalPass, $totalFail, $scriptErrors)

if ($totalFail -eq 0 -and $scriptErrors -eq 0) {
	exit 0
} else {
	exit 1
}
