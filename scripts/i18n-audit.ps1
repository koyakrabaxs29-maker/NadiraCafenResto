Set-StrictMode -Version Latest; $ErrorActionPreference = 'Stop'
$root = 'D:\Aplikasi\NadiraCafe'

$idObj = Get-Content (Join-Path $root 'frontend\src\locales\id.json') -Raw | ConvertFrom-Json
$enObj = Get-Content (Join-Path $root 'frontend\src\locales\en.json') -Raw | ConvertFrom-Json

function Get-KeyPaths($obj, $prefix = '') {
  $list = @()
  foreach ($p in $obj.PSObject.Properties) {
    $path = if ($prefix) { "$prefix.$($p.Name)" } else { $p.Name }
    if ($p.Value -is [pscustomobject]) { $list += Get-KeyPaths $p.Value $path }
    else { $list += $path }
  }
  return $list
}

$idKeys = Get-KeyPaths $idObj | Sort-Object
$enKeys = Get-KeyPaths $enObj | Sort-Object
$diff = Compare-Object -ReferenceObject $idKeys -DifferenceObject $enKeys
"Parity: ID=$($idKeys.Count), EN=$($enKeys.Count), Diff=$(@($diff).Count)"
if ($diff) { $diff | Format-Table -AutoSize }

$pattern = 'Akun:|Rasio|Proporsi|Rangkuman|Catat Mutasi|Keterangan|Manajemen|AKUN SHIFT|Reservasi|Pemesan|Tamu|Kedatangan|Daftar Menu|Catatan|Dikonfirmasi|Menunggu|Tidak ada|Semua|Masuk|Keluar|Kanal|Petugas|Nominal|Tunai|Kas Kecil|Belanja|Operasional|Terhubung|Fallback|Pembukuan|Audit Refund'
Get-ChildItem -Path (Join-Path $root 'frontend\src\components') -Recurse -Filter '*.vue' |
  Select-String -Pattern $pattern |
  Group-Object Path |
  Sort-Object Count -Descending |
  ForEach-Object { '{0,2}  {1}' -f $_.Count, $_.Name }