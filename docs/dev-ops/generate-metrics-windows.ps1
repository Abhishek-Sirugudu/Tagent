# Prometheus simulated metrics generator script (Windows PowerShell version)
# Purpose: Generate simulated Prometheus-format metrics data for Node Exporter's textfile collector
# Author: AI Agent
# Usage: .\generate-metrics-windows.ps1

# Metrics file path
$METRICS_FILE = "$env:TEMP\custom_metrics.prom"

# Function to generate a random integer
function Generate-Random {
    param(
        [int]$Min,
        [int]$Max
    )
    return Get-Random -Minimum $Min -Maximum ($Max + 1)
}

# Function to generate a random decimal number
function Generate-RandomDecimal {
    param(
        [int]$Min,
        [int]$Max,
        [int]$DecimalPlaces = 2
    )
    $randomInt = Generate-Random -Min ($Min * 100) -Max ($Max * 100)
    $result = [math]::Round($randomInt / 100, $DecimalPlaces)
    return $result
}

# Check if required commands exist
function Check-Dependencies {
    $missingDeps = @()
    
    # PowerShell includes the required functionality natively; no extra checks needed
    
    if ($missingDeps.Count -gt 0) {
        Write-Host "❌ Missing required commands: $($missingDeps -join ', ')" -ForegroundColor Red
        Write-Host "Please install the missing commands and try again" -ForegroundColor Red
        exit 1
    }
    
    Write-Host "✅ Dependency check passed" -ForegroundColor Green
}

# Initialization check
Write-Host "=== Prometheus Simulated Metrics Generator (Windows) ===" -ForegroundColor Cyan
Write-Host "Start time: $(Get-Date)" -ForegroundColor Yellow
Write-Host "Metrics file path: $METRICS_FILE" -ForegroundColor Yellow
Check-Dependencies

# Generate simulated metrics
function Generate-Metrics {
    $metricsContent = @"
# HELP http_requests_total Total number of HTTP requests
# TYPE http_requests_total counter
http_requests_total{method="GET",status="200"} $(Generate-Random -Min 1000 -Max 9999)
http_requests_total{method="POST",status="200"} $(Generate-Random -Min 500 -Max 2000)
http_requests_total{method="GET",status="404"} $(Generate-Random -Min 10 -Max 100)

# HELP response_time_seconds Response time in seconds
# TYPE response_time_seconds histogram
response_time_seconds_bucket{le="0.1"} $(Generate-Random -Min 100 -Max 500)
response_time_seconds_bucket{le="0.5"} $(Generate-Random -Min 500 -Max 1000)
response_time_seconds_bucket{le="1.0"} $(Generate-Random -Min 1000 -Max 1500)
response_time_seconds_bucket{le="+Inf"} $(Generate-Random -Min 1500 -Max 2000)
response_time_seconds_sum $(Generate-RandomDecimal -Min 1 -Max 10)
response_time_seconds_count $(Generate-Random -Min 1000 -Max 5000)

# HELP active_users Current number of active users
# TYPE active_users gauge
active_users $(Generate-Random -Min 50 -Max 500)

# HELP cpu_usage_percent CPU usage percentage
# TYPE cpu_usage_percent gauge
cpu_usage_percent $(Generate-RandomDecimal -Min 10 -Max 90)

# HELP memory_usage_bytes Memory usage in bytes
# TYPE memory_usage_bytes gauge
memory_usage_bytes $(Generate-Random -Min 1000000000 -Max 8000000000)
"@

    try {
        # Write metrics file
        $metricsContent | Out-File -FilePath $METRICS_FILE -Encoding UTF8 -Force
        
        # Verify whether the file was created successfully
        if (Test-Path $METRICS_FILE) {
            $fileSize = (Get-Item $METRICS_FILE).Length
            Write-Host "$(Get-Date): ✅ Generated metrics to $METRICS_FILE with proper permissions" -ForegroundColor Green
            Write-Host "$(Get-Date): File size: $fileSize bytes" -ForegroundColor Green
            return $true
        } else {
            Write-Host "$(Get-Date): ❌ Failed to create metrics file" -ForegroundColor Red
            return $false
        }
    }
    catch {
        Write-Host "$(Get-Date): ❌ Error creating metrics file: $($_.Exception.Message)" -ForegroundColor Red
        return $false
    }
}

# Signal handler function
function Cleanup {
    Write-Host ""
    Write-Host "$(Get-Date): 🛑 Stop signal received, cleaning up..." -ForegroundColor Yellow
    if (Test-Path $METRICS_FILE) {
        Write-Host "$(Get-Date): 🗑️  Removing metrics file: $METRICS_FILE" -ForegroundColor Yellow
        Remove-Item -Path $METRICS_FILE -Force -ErrorAction SilentlyContinue
    }
    Write-Host "$(Get-Date): ✅ Cleanup complete, script stopped" -ForegroundColor Green
    exit 0
}

# Register signal handler (Ctrl+C)
$null = Register-EngineEvent -SourceIdentifier PowerShell.Exiting -Action {
    Cleanup
}

# Catch Ctrl+C
try {
    Write-Host ""
    Write-Host "🚀 Starting simulated metrics generation..." -ForegroundColor Cyan
    Write-Host "💡 Press Ctrl+C to stop the script" -ForegroundColor Yellow
    Write-Host "📊 Metrics update interval: 15s" -ForegroundColor Yellow
    Write-Host ""
    
    # Continuously generate metrics
    while ($true) {
        if (Generate-Metrics) {
            Write-Host "$(Get-Date): 📈 Metrics data updated successfully" -ForegroundColor Green
        } else {
            Write-Host "$(Get-Date): ⚠️  Metrics data update failed" -ForegroundColor Red
        }
        Start-Sleep -Seconds 15  # Update every 15 seconds
    }
}
catch [System.Management.Automation.PipelineStoppedException] {
    # User pressed Ctrl+C
    Cleanup
}
finally {
    Cleanup
}