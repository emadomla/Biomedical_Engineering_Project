$ErrorActionPreference = "Stop"

$RootDir = $PSScriptRoot
$ProjectDir = Join-Path $RootDir "Smart-Patient-monitor"
$VenvDir = Join-Path $ProjectDir ".venv"
$PythonExe = Join-Path $VenvDir "Scripts\python.exe"
$UvicornExe = Join-Path $VenvDir "Scripts\uvicorn.exe"
$ReqFile = Join-Path $ProjectDir "requiremens.txt"
$BackendDir = Join-Path $ProjectDir "backend"

Write-Host "======================================================" -ForegroundColor Cyan
Write-Host "  Smart Patient Monitor - One-Click Server Launcher   " -ForegroundColor Cyan
Write-Host "======================================================" -ForegroundColor Cyan

# 1. Ensure Python virtual environment exists
if (-not (Test-Path $UvicornExe)) {
    Write-Host "[SETUP] Creating virtual environment and installing dependencies..." -ForegroundColor Yellow
    python -m venv $VenvDir
    & $PythonExe -m pip install --upgrade pip
    & $PythonExe -m pip install -r $ReqFile
} else {
    Write-Host "[OK] Virtual environment found." -ForegroundColor Green
}

Push-Location $BackendDir
try {
    # 2. Ensure .env exists
    if (-not (Test-Path ".env") -and (Test-Path ".env.example")) {
        Copy-Item ".env.example" ".env"
        Write-Host "[SETUP] Created backend\.env from .env.example." -ForegroundColor Yellow
    }

    # 3. Ensure SSL certificates exist
    if (-not (Test-Path "cert.pem") -or -not (Test-Path "key.pem")) {
        Write-Host "[SETUP] Generating self-signed SSL certificates..." -ForegroundColor Yellow
        & $PythonExe "generate_cert.py"
    } else {
        Write-Host "[OK] SSL certificates (cert.pem / key.pem) found." -ForegroundColor Green
    }

    # 4. Detect local LAN IPv4 addresses
    $LocalIps = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object {
            $_.IPAddress -ne "127.0.0.1" -and
            $_.IPAddress -notlike "169.254.*" -and
            $_.PrefixOrigin -ne "WellKnown"
        } |
        Select-Object -ExpandProperty IPAddress -Unique

    Write-Host ""
    Write-Host "------------------------------------------------------" -ForegroundColor DarkGray
    Write-Host "  Enter one of these IPs in your ESP32 & Mobile App:  " -ForegroundColor White
    if ($LocalIps) {
        foreach ($ip in $LocalIps) {
            Write-Host "   -> https://$($ip):8000" -ForegroundColor Green
        }
    } else {
        Write-Host "   -> Run 'ipconfig' to find your IPv4 address" -ForegroundColor Yellow
    }
    Write-Host "  Default X-API-Key: bme_secret_esp32_key_2026        " -ForegroundColor Gray
    Write-Host "------------------------------------------------------" -ForegroundColor DarkGray
    Write-Host ""
    Write-Host "[START] Launching FastAPI HTTPS server on port 8000 (Press Ctrl+C to stop)..." -ForegroundColor Cyan

    & $UvicornExe app.main:app --host 0.0.0.0 --port 8000 --ssl-keyfile key.pem --ssl-certfile cert.pem
}
finally {
    Pop-Location
}
