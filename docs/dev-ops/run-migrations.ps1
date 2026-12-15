# One-Click SQL Migration Script (Windows / PowerShell)
# Usage:
#   1. Open PowerShell in the project root directory
#   2. Run: ./docs/dev-ops/run-migrations.ps1
# Stops on error; safe to re-run (V001 uses ALTER ADD COLUMN, so re-running reports "Duplicate column", which is normal)
#
# Database connection from application-dev.yml: 127.0.0.1:13306 / root / 123456 / ai-agent-station-study

$ErrorActionPreference = 'Stop'

$mysqlHost = '127.0.0.1'
$mysqlPort = '13306'
$mysqlUser = 'root'
$mysqlPass = '123456'
$mysqlDb   = 'ai-agent-station-study'

# Try local mysql client first; fall back to Docker container (auto-detect container name)
$useDocker = $false
$mysqlCmd  = 'mysql'

try {
    & mysql --version 2>&1 | Out-Null
} catch {
    Write-Host "Local mysql client not found, automatically switching to Docker mode..." -ForegroundColor Yellow
    $useDocker = $true
    $container = (docker ps --filter "expose=3306" --format "{{.Names}}" | Select-Object -First 1)
    if (-not $container) {
        $container = (docker ps --format "{{.Names}}" | Where-Object { $_ -match 'mysql' } | Select-Object -First 1)
    }
    if (-not $container) {
        throw "No running MySQL container found; please run docker-compose -f docs/dev-ops/docker-compose-mysql.yml up -d first"
    }
    Write-Host "Using container: $container" -ForegroundColor Cyan
}

$migrationDir = Join-Path $PSScriptRoot 'sql-migrations'
$files = Get-ChildItem -Path $migrationDir -Filter 'V*.sql' | Sort-Object Name

if (-not $files) {
    Write-Host "No migration files found ($migrationDir/V*.sql)" -ForegroundColor Yellow
    exit 0
}

foreach ($f in $files) {
    Write-Host "`n=== Running $($f.Name) ===" -ForegroundColor Green
    $sql = Get-Content -Path $f.FullName -Raw -Encoding UTF8

    if ($useDocker) {
        # Docker exec: pass SQL via stdin
        $sql | docker exec -i $container mysql --default-character-set=utf8mb4 -u $mysqlUser "-p$mysqlPass" $mysqlDb
    } else {
        # Local mysql client
        $sql | & $mysqlCmd -h $mysqlHost -P $mysqlPort --default-character-set=utf8mb4 -u $mysqlUser "-p$mysqlPass" $mysqlDb
    }

    if ($LASTEXITCODE -ne 0) {
        Write-Host "$($f.Name) failed (exit=$LASTEXITCODE); if the error is 'Duplicate column' or similar, it was already applied and can be ignored before running the next file; please review other errors manually" -ForegroundColor Yellow
    } else {
        Write-Host "$($f.Name) OK" -ForegroundColor Green
    }
}

Write-Host "`nAll migrations attempted." -ForegroundColor Cyan
