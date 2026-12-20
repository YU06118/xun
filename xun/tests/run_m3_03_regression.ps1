# M3-3 回归脚本：逐个跑 headless 测试，日志落 TEMP（不写 docs/qa/logs/final/）
$env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'
$godot = 'D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe'
$proj = 'D:\文档\游戏文件\游戏骨架\xun'
$logDir = $env:TEMP
$tests = @(
	'qa_smoke', 'run_smoke', 'test_player', 'test_world', 'test_battle',
	'test_ui', 'test_fx', 'test_world_visual', 'test_actor_visual',
	'test_screen_labels', 'test_pool_shader', 'test_soul_loss', 'test_wine_effects',
	'test_m3_02_drink_slot', 'test_m3_03_intox_filter'
)
$results = @()
foreach ($t in $tests) {
	$out = Join-Path $logDir "m3_03_$t.out.txt"
	$err = Join-Path $logDir "m3_03_$t.err.txt"
	$p = Start-Process $godot -ArgumentList '--headless','--path',$proj,'--script',"res://tests/$t.gd" `
		-NoNewWindow -PassThru -RedirectStandardOutput $out -RedirectStandardError $err
	if (-not $p.WaitForExit(120000)) { $p.Kill(); $code = -1 } else { $code = $p.ExitCode }
	$last = (Get-Content $out -ErrorAction SilentlyContinue | Where-Object { $_ -match 'passed=|ALL PASS|TEST_RESULT|RESULT|PASS|FAIL' } | Select-Object -Last 3) -join ' | '
	$results += [PSCustomObject]@{ Test=$t; Exit=$code; Summary=$last }
	Write-Host ("{0,-24} exit={1}  {2}" -f $t, $code, $last)
}
$results | Format-Table -AutoSize
$bad = $results | Where-Object { $_.Exit -ne 0 }
if ($bad) { exit 1 } else { exit 0 }
