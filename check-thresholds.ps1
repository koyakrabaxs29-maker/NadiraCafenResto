Set-StrictMode -Version Latest; $ErrorActionPreference = 'Stop'
$appDir = 'D:\Aplikasi\NadiraCafe'; $bakDir = 'D:\Backups\NadiraCafe'; $now = Get-Date
$h = Get-Content -LiteralPath (Join-Path $bakDir 'health-latest.json') -Raw | ConvertFrom-Json
$dumpFile = Get-Item -LiteralPath (Join-Path $bakDir ([string]$h.latest_backup))
$errFile = Get-Item -LiteralPath (Join-Path $appDir 'server-test.err.log')
$freeGB = [double]$h.disk_d_free_gb; $errBytes = [int64]$errFile.Length
$ageHours = [math]::Round(($now - $dumpFile.LastWriteTime).TotalHours, 2)
$diskLvl = if ($freeGB -lt 5) {'CRIT'} elseif ($freeGB -lt 20) {'WARN'} else {'OK'}
$errLvl = if ($errBytes -gt 1024) {'CRIT'} elseif ($errBytes -gt 0) {'WARN'} else {'OK'}
$bakLvl = if ($ageHours -gt 36 -or $dumpFile.Length -eq 0) {'CRIT'} elseif ($ageHours -gt 24) {'WARN'} else {'OK'}
$levels = @($diskLvl, $errLvl, $bakLvl)
$overall = if ($levels -contains 'CRIT') {'CRIT'} elseif ($levels -contains 'WARN') {'WARN'} else {'OK'}
$exitCode = switch ($overall) {'CRIT'{2} 'WARN'{1} default{0}}
[PSCustomObject]@{ NowLocal=$now.ToString('yyyy-MM-dd HH:mm:ss zzz'); Gate2000=($now.Hour -ge 20); DiskDFreeGB="$freeGB GB ($diskLvl)"; ErrLogBytes="$errBytes B ($errLvl)"; BackupAgeHrs="$ageHours h ($bakLvl) [$($dumpFile.Name)]"; Overall=$overall; ExitCode=$exitCode } | Format-List
exit $exitCode
