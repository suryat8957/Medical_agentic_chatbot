#!/usr/bin/env bash
set -euo pipefail

echo "Setting up MedGuide AI..."

# Check Python availability and version (requires 3.11+)
if ! command -v python3 >/dev/null 2>&1; then
  echo "Error: python3 was not found on PATH. Install Python 3.11 or 3.12 and re-run this script." >&2
  exit 1
fi

PY_VERSION="$(python3 -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}")')"
PY_MAJOR="${PY_VERSION%%.*}"
PY_MINOR="${PY_VERSION#*.}"
if [ "$PY_MAJOR" -lt 3 ] || { [ "$PY_MAJOR" -eq 3 ] && [ "$PY_MINOR" -lt 11 ]; }; then
  echo "Error: Python 3.11+ is required, but found Python ${PY_VERSION}." >&2
  exit 1
fi
echo "Found Python ${PY_VERSION}."

# Check required project files exist in the current directory
if [ ! -f "requirements.txt" ]; then
  echo "Error: requirements.txt not found in '$(pwd)'. Run this script from the repository root." >&2
  exit 1
fi

if [ ! -f ".env.example" ]; then
  echo "Error: .env.example not found in '$(pwd)'. Run this script from the repository root." >&2
  exit 1
fi

# Create virtual environment if missing
if [ ! -d ".venv" ]; then
  echo "Creating virtual environment in .venv..."
  python3 -m venv .venv
else
  echo "Using existing .venv directory."
fi

VENV_PYTHON=".venv/bin/python"
if [ ! -x "$VENV_PYTHON" ]; then
  echo "Error: Expected virtual environment interpreter at '${VENV_PYTHON}' was not found." >&2
  exit 1
fi

"$VENV_PYTHON" -m pip install --upgrade pip
"$VENV_PYTHON" -m pip install -r requirements.txt

# Preserve existing .env; create from template only if missing
if [ ! -f ".env" ]; then
  cp .env.example .env
  echo "Created .env from .env.example. Please fill in your API keys."
else
  echo ".env already exists; leaving it unchanged."
fi

echo ""
echo "Setup complete!"
echo "Next steps:"
echo "  1. Edit .env with GEMINI_API_KEY and PINECONE_API_KEY (and optional API_TOKEN / ALLOWED_ORIGINS)"
echo "  2. Place a licensed/open-access PDF at data/Medical_book.pdf and run: .venv/bin/python inject.py"
echo "  3. Start server: .venv/bin/uvicorn app.main:app --host 127.0.0.1 --port 8000"
echo "  4. Verify health: .venv/bin/python skills/medguide-ai/scripts/check_health.py"
