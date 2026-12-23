# MedGuide AI — Installation & Web Publishing Guide

## Prerequisites

- **Python** 3.11 or 3.12 (available on `PATH` as `python` on Windows or `python3` on macOS/Linux)
- **Git**
- Project files present in the repository root: `requirements.txt` and `.env.example`
- API keys:
  - [Google AI Studio](https://aistudio.google.com/) (`GEMINI_API_KEY`) — required
  - [Pinecone](https://www.pinecone.io/) (`PINECONE_API_KEY`) — required
  - [Tavily](https://tavily.com/) (`TAVILY_API_KEY`) — optional, for web search fallback

## Option A: Automated Setup

Run from the repository root (where `requirements.txt` and `.env.example` are located). Both scripts verify Python availability (3.11+), check for `requirements.txt` and `.env.example`, create an isolated `.venv`, install dependencies, and preserve any existing `.env`.

### Windows (PowerShell)
```powershell
git clone <your-repo-url>
cd Medical_agentic_chatbot
.\skills\medguide-ai\scripts\setup.ps1
```

### macOS / Linux (Bash)
```bash
git clone <your-repo-url>
cd Medical_agentic_chatbot
bash skills/medguide-ai/scripts/setup.sh
```

## Option B: Manual Setup

```bash
python -m venv .venv
# Windows PowerShell:
.venv\Scripts\Activate.ps1
# macOS / Linux:
source .venv/bin/activate

pip install --upgrade pip
pip install -r requirements.txt
# Windows PowerShell:
Copy-Item .env.example .env
# macOS / Linux:
cp .env.example .env
```

## Configure `.env`

Edit `.env` and set at least:
```env
GEMINI_API_KEY=your_gemini_api_key_here
PINECONE_API_KEY=your_pinecone_api_key_here
PINECONE_INDEX=medical-agent-demo
PINECONE_DIMENSION=384
```

Optional settings:
```env
TAVILY_API_KEY=your_tavily_api_key_here
API_TOKEN=
ALLOWED_ORIGINS=http://localhost:8000,http://127.0.0.1:8000
```

## Configure and Test API Authentication

When `API_TOKEN` is **empty**, `/api/chat`, `/api/transcribe`, and `/api/speak` accept unauthenticated requests (convenient for local development only). When `API_TOKEN` is **set**, those `POST` endpoints require a matching token checked with constant-time comparison (`secrets.compare_digest`). `GET /api/health` remains public for monitoring.

### 1. Generate a Strong Token
```bash
python -c "import secrets; print(secrets.token_urlsafe(32))"
```
Add the generated value to `.env` (or your host's secret manager):
```env
API_TOKEN=<paste-generated-token>
```
Restart the server after changing `.env`.

### 2. Accepted Header Formats
- **Recommended:** `Authorization: Bearer <API_TOKEN>`
- **Also accepted:** `Authorization: <API_TOKEN>`

### 3. Test Authentication (Unauthorized vs Authorized)

**macOS / Linux / Git Bash (`curl`):**
```bash
# Should return HTTP 401 {"detail":"Invalid API token"}
curl -i -X POST "http://127.0.0.1:8000/api/chat" \
  -H "Content-Type: application/json" \
  -d '{"message": "hello"}'

# Should return HTTP 200 with answer, sources, tools, conversation_id
curl -i -X POST "http://127.0.0.1:8000/api/chat" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $API_TOKEN" \
  -d '{"message": "What is dehydration?"}'
```

**Windows (PowerShell):**
```powershell
# Should fail with HTTP 401 Unauthorized
Invoke-RestMethod -Method Post -Uri "http://127.0.0.1:8000/api/chat" `
  -ContentType "application/json" `
  -Body '{"message": "hello"}'

# Should return 200 OK with answer, sources, tools, and conversation_id
$headers = @{ Authorization = "Bearer $env:API_TOKEN" }
Invoke-RestMethod -Method Post -Uri "http://127.0.0.1:8000/api/chat" `
  -Headers $headers `
  -ContentType "application/json" `
  -Body '{"message": "What is dehydration?"}'
```

> **Note for browser-based frontends:** Do not hardcode a privileged `API_TOKEN` inside public client-side JavaScript. If users access the chatbot directly from a public website, put your API token in a server-side proxy/backend or add user authentication in front of `/api/chat`, and restrict `ALLOWED_ORIGINS` to your exact domain(s).

## Ingest Your Knowledge Base

Place a **licensed or open-access** PDF at `data/Medical_book.pdf`, then run:
```bash
python inject.py
```

> Do not commit `data/*.pdf` to public repositories. It is already listed in `.gitignore`.

## Run Locally

```bash
uvicorn app.main:app --host 127.0.0.1 --port 8000
```

Open `http://localhost:8000` in your browser, or run the health check:
```bash
python skills/medguide-ai/scripts/check_health.py
```

Health check exit codes:
- `0` — Server is healthy and configured (`GEMINI_API_KEY` and `PINECONE_API_KEY` set)
- `1` — Network error, HTTP error, invalid JSON, or unexpected response schema
- `2` — Server is running, but required API keys are not configured

## Publish on a Website

1. **Set production secrets** as environment variables on your host (do not upload `.env`):
   - `GEMINI_API_KEY`
   - `PINECONE_API_KEY`
   - `PINECONE_INDEX`
   - `TAVILY_API_KEY` (optional)
   - `API_TOKEN` (strong random secret to protect `/api/chat`)
   - `ALLOWED_ORIGINS=https://your-domain.com` (comma-separated for multiple domains)
2. **Start command** for hosting platforms (Render, Railway, Fly.io, VPS, etc.):
   ```bash
   uvicorn app.main:app --host 0.0.0.0 --port $PORT
   ```
3. **Verify deployment:**
   ```bash
   python skills/medguide-ai/scripts/check_health.py --url https://your-domain.com
   ```
4. **Verify auth protection** using the `401` and `200` test commands above against `https://your-domain.com/api/chat`.
