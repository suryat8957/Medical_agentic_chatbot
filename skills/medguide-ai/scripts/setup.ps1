# MedGuide AI setup script for Windows PowerShell
$ErrorActionPreference = "Stop"

Write-Host "Setting up MedGuide AI..." -ForegroundColor Cyan

# Check Python availability and version (requires 3.11+)
$pythonCmd = Get-Command python -ErrorAction SilentlyContinue
if (-not $pythonCmd) {
    Write-Error "Python was not found on PATH. Install Python 3.11 or 3.12 from https://www.python.org/ and re-run this script."
    exit 1
}

$versionOutput = & python -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')" 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Error "Failed to execute Python: $versionOutput"
    exit 1
}
$pyVersion = ($versionOutput | Out-String).Trim()
$versionParts = $pyVersion.Split('.')
if ($versionParts.Count -lt 2 -or [int]$versionParts[0] -lt 3 -or ([int]$versionParts[0] -eq 3 -and [int]$versionParts[1] -lt 11)) {
    Write-Error "Python 3.11+ is required, but found Python $pyVersion."
    exit 1
}
Write-Host "Found Python $pyVersion." -ForegroundColor Green

# Check required project files exist in the current directory
if (-not (Test-Path "requirements.txt" -PathType Leaf)) {
    Write-Error "requirements.txt not found in '$(Get-Location)'. Run this script from the repository root."
    exit 1
}

if (-not (Test-Path ".env.example" -PathType Leaf)) {
    Write-Error ".env.example not found in '$(Get-Location)'. Run this script from the repository root."
    exit 1
}

# Create virtual environment if missing
if (-not (Test-Path ".venv")) {
    Write-Host "Creating virtual environment in .venv..." -ForegroundColor Cyan
    & python -m venv .venv
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Failed to create virtual environment."
        exit $LASTEXITCODE
    }
} else {
    Write-Host "Using existing .venv directory." -ForegroundColor Green
}

$venvPython = ".\.venv\Scripts\python.exe"
if (-not (Test-Path $venvPython -PathType Leaf)) {
    Write-Error "Expected virtual environment interpreter at '$venvPython' was not found."
    exit 1
}

& $venvPython -m pip install --upgrade pip
if ($LASTEXITCODE -ne 0) {
    Write-Error "Failed to upgrade pip."
    exit $LASTEXITCODE
}

& $venvPython -m pip install -r requirements.txt
if ($LASTEXITCODE -ne 0) {
    Write-Error "Failed to install dependencies from requirements.txt."
    exit $LASTEXITCODE
}

# Preserve existing .env; create from template only if missing
if (-not (Test-Path ".env" -PathType Leaf)) {
    Copy-Item ".env.example" ".env"
    Write-Host "Created .env from .env.example. Please fill in your API keys." -ForegroundColor Yellow
} else {
    Write-Host ".env already exists; leaving it unchanged." -ForegroundColor Green
}

Write-Host "`nSetup complete!" -ForegroundColor Green
Write-Host "Next steps:"
Write-Host "  1. Edit .env with GEMINI_API_KEY and PINECONE_API_KEY (and optional API_TOKEN / ALLOWED_ORIGINS)"
Write-Host "  2. Place a licensed/open-access PDF at data\Medical_book.pdf and run: .\.venv\Scripts\python.exe inject.py"
Write-Host "  3. Start server: .\.venv\Scripts\uvicorn.exe app.main:app --host 127.0.0.1 --port 8000"
Write-Host "  4. Verify health: .\.venv\Scripts\python.exe skills\medguide-ai\scripts\check_health.py"
