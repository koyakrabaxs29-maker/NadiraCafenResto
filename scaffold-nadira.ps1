param(
    [string]$RootPath = 'D:\Aplikasi\NadiraCafe'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Write-FileUtf8 {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Content
    )
    $parent = Split-Path -Parent $Path
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    $normalized = ($Content -replace "`r?`n", "`r`n")
    [System.IO.File]::WriteAllText($Path, $normalized, $utf8NoBom)
}

$directories = @(
    'backend/src/config',
    'backend/src/security',
    'backend/src/db/migrations/nadira_core',
    'backend/src/db/migrations/nadira_menu',
    'backend/src/db/migrations/nadira_pos',
    'backend/src/db/migrations/nadira_ledger',
    'backend/src/modules/waiter',
    'backend/src/modules/barista',
    'backend/src/modules/chef',
    'backend/src/modules/cashier',
    'backend/src/modules/owner',
    'frontend/src/app/router',
    'frontend/src/app/stores',
    'frontend/src/shared/contracts',
    'frontend/src/shared/http',
    'frontend/src/shared/realtime',
    'frontend/src/shared/ui',
    'docs',
    'scripts'
)

$roles = @('waiter', 'barista', 'chef', 'cashier', 'owner')
$roleSubdirs = @('views', 'components', 'composables', 'stores', 'services', 'rules', 'calc', 'types')

foreach ($role in $roles) {
    foreach ($sub in $roleSubdirs) {
        $directories += "frontend/src/roles/$role/$sub"
    }
}

foreach ($dir in $directories) {
    $fullDir = Join-Path $RootPath $dir
    New-Item -ItemType Directory -Path $fullDir -Force | Out-Null
}

$files = @{
    'backend/src/security/integrity.verifier.ts' = "export interface IntegrityCheckResult { valid: boolean; reason?: string; }`r`nexport function verifyAppIntegrity(): IntegrityCheckResult { return { valid: true }; }"
    'backend/src/security/integrity.policy.ts'   = "export const DEFAULT_INTEGRITY_POLICY = { allowReadOnFailure: true, blockMutationsOnFailure: true, notifyOwnerAudit: true };"
    'backend/src/modules/owner/ledger.calc.ts'   = "export function calcProfitMarginPct(incomeCents: bigint, expenseCents: bigint): number { if (incomeCents <= 0n) return 0; return Number(((incomeCents - expenseCents) * 10000n) / incomeCents) / 100; }"
    'frontend/src/app/router/role.guards.ts'     = "// RBAC route guard: waiter, barista, chef, cashier, owner"
    'frontend/src/shared/contracts/stations.contract.ts' = "export type StationCode = 'BAR' | 'KITCHEN';"
    'frontend/src/shared/contracts/order.contract.ts'    = "export type OrderStatus = 'OPEN' | 'IN_PROGRESS' | 'READY_TO_SERVE' | 'PAID' | 'CANCELLED';"
    'frontend/src/shared/http/idempotency.ts'    = "// Idempotency key helper"
    'docs/nadira-db-erd.md'                      = "# Nadira Cafe & Resto - ERD nadira_db"
}

foreach ($relPath in $files.Keys) {
    $fullPath = Join-Path $RootPath $relPath
    Write-FileUtf8 -Path $fullPath -Content $files[$relPath]
}

Write-Host "Struktur Nadira Cafe & Resto berhasil dibuat di: $RootPath" -ForegroundColor Green