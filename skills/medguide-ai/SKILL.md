---
name: medguide-ai
description: Set up, verify, and invoke the MedGuide AI educational medical agentic chatbot API (FastAPI, LangGraph, Gemini, local HuggingFace embeddings, Pinecone, optional Tavily web search, SQLite memory). Use when answering educational medical questions via a running MedGuide AI server, managing multi-turn conversation sessions, ingesting a licensed PDF knowledge base, or installing and deploying the web app safely.
---

# MedGuide AI

Educational, retrieval-augmented medical assistant built with FastAPI, LangGraph, Google Gemini, local HuggingFace embeddings (`all-MiniLM-L6-v2`), Pinecone, optional Tavily web search, and persistent SQLite session memory (`medical_memory.db`).

> **Safety & Legal Notice**
> - **Educational use only.** Not a medical device and not a substitute for professional medical advice, diagnosis, treatment, or emergency care.
> - **Emergencies first.** If the user reports potentially life-threatening symptoms (e.g., chest pain, severe shortness of breath, stroke signs, severe bleeding, suicidal thoughts, anaphylaxis), immediately advise contacting local emergency services before anything else.
> - **Do not redistribute copyrighted PDFs.** `data/*.pdf` and `*.db*` are git-ignored. Users must supply their own licensed or open-access medical PDF (e.g., OpenStax, MedlinePlus, or PubMed Central open-access articles).
> - **Do not commit secrets or user data.** Keep `.env` and `medical_memory.db*` out of version control.

## How to Use MedGuide AI (Agent Instructions)

Follow this workflow whenever a user asks you to query or interact with a running MedGuide AI instance:

### 1. Determine Base URL and Authentication
- Default local base URL: `http://127.0.0.1:8000` (use the user's deployed URL if provided, e.g., `https://medguide.example.com`).
- Check whether `API_TOKEN` is configured in the environment. If it is, include `Authorization: Bearer <API_TOKEN>` on every `POST` request (`/api/chat`, `/api/transcribe`, `/api/speak`). Never print or log the token value.

### 2. Check Server Health Before Calling `/api/chat`
Run the bundled health-check script:
```bash
python skills/medguide-ai/scripts/check_health.py --url http://127.0.0.1:8000
```
- Exit code `0`: Server is reachable and configured (`GEMINI_API_KEY` and `PINECONE_API_KEY` are set). Proceed to step 3.
- Exit code `2`: Server is up, but required API keys are missing. Ask the user to configure `GEMINI_API_KEY` and `PINECONE_API_KEY` (see [INSTALL.md](INSTALL.md)) before retrying.
- Exit code `1`: Server is unreachable or returned an invalid/unexpected response. Confirm the server URL/process is running or check logs.

### 3. Invoke `POST /api/chat`

**Headers:**
- `Content-Type: application/json` (required)
- `Authorization: Bearer <API_TOKEN>` (required if `API_TOKEN` is set; raw token is also accepted)
- `X-Conversation-ID: <id>` (optional; reuse the `conversation_id` returned by the previous turn to continue persistent SQLite memory)

**Request JSON schema:**
```json
{
  "message": "What are common symptoms of iron deficiency anemia?",
  "history": [
    {"role": "user", "content": "Previous user message"},
    {"role": "assistant", "content": "Previous assistant reply"}
  ],
  "image_data": null
}
```
- `message` (string, required): 1–4000 characters.
- `history` (array, optional): Up to 10 `{role, content}` items where `role` is `"user"` or `"assistant"`.
- `image_data` (string or `null`, optional): Base64 data URI (`data:image/jpeg;base64,...`, `image/png`, or `image/webp`) with decoded size ≤ 5 MB.

**Example with `curl`:**
```bash
curl -sS -X POST "http://127.0.0.1:8000/api/chat" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $API_TOKEN" \
  -H "X-Conversation-ID: $CONVERSATION_ID" \
  -d '{"message": "What are common symptoms of iron deficiency anemia?", "history": []}'
```

**Example with Python (stdlib only):**
```python
import json, os, urllib.request

url = "http://127.0.0.1:8000/api/chat"
headers = {"Content-Type": "application/json"}
if token := os.getenv("API_TOKEN"):
    headers["Authorization"] = f"Bearer {token}"
if conv_id := os.getenv("CONVERSATION_ID"):
    headers["X-Conversation-ID"] = conv_id

payload = json.dumps({"message": "Explain oral rehydration therapy.", "history": []}).encode("utf-8")
req = urllib.request.Request(url, data=payload, headers=headers, method="POST")
with urllib.request.urlopen(req, timeout=60) as resp:
    result = json.loads(resp.read().decode("utf-8"))
print(result["answer"])
print("conversation_id:", result["conversation_id"])
print("sources:", result["sources"])
print("tools:", result["tools"])
```

### 4. Parse the Response and Present It Safely
**Response JSON schema (`200 OK`):**
```json
{
  "answer": "Educational explanation...",
  "sources": [
    {"type": "pdf", "page": 42, "score": 0.78},
    {"type": "web", "url": "https://medlineplus.gov/...", "title": "Iron Deficiency Anemia"}
  ],
  "tools": ["pinecone", "tavily"],
  "conversation_id": "550e8400-e29b-41d4-a716-000000000000"
}
```
- **Preserve session state:** Save `conversation_id` and pass it back via `X-Conversation-ID` on follow-up questions from the same user/thread.
- **Cite returned sources accurately:** Reference PDF page numbers (`[PDF p.<page>]`) and web titles/URLs returned in `sources`. Do not fabricate citations that are absent from `sources`.
- **Note tools used when helpful:** `pinecone` (local indexed PDF), `tavily` (live web search fallback when relevance score < 0.62 or current guidance is needed), `vision` (objective image feature observation).
- **Keep medical guardrails intact:** Present answers as educational information, not a diagnosis or prescription, and never claim an image rules out illness.

### 5. Handle Errors Gracefully
| HTTP Status | Meaning | Action |
|---|---|---|
| `400` | Invalid `image_data` (unsupported MIME or > 5 MB) or missing `text` | Validate payload/image format and retry |
| `401` | Missing or invalid `API_TOKEN` | Request/configure the correct `API_TOKEN` (see [INSTALL.md](INSTALL.md)) |
| `422` | Request validation error (e.g., empty `message`, > 4000 chars, > 10 `history` entries) | Fix request fields to match schema |
| `501` | Optional backend speech package missing (`/api/transcribe` or `/api/speak`) | Use browser Web Speech API or handle text-only |
| `502` | Upstream AI, Pinecone, or connectivity error | Inspect server logs, credentials, and Pinecone index; retry later |
| `503` | `GEMINI_API_KEY` or `PINECONE_API_KEY` not configured | Configure required keys in `.env` and restart server |

## API Endpoints

| Method | Path | Auth Required | Description |
|---|---|---|---|
| `GET` | `/` | No | Web UI (`templates/index.html`) |
| `GET` | `/api/health` | No | Service status, configuration flags, active LLM and embedding provider |
| `POST` | `/api/chat` | If `API_TOKEN` set | Educational medical Q&A with RAG, optional web search, optional image, SQLite memory |
| `POST` | `/api/transcribe` | If `API_TOKEN` set | Optional multipart audio upload (≤ 10 MB); returns `501` if `SpeechRecognition` is unavailable |
| `POST` | `/api/speak` | If `API_TOKEN` set | Optional JSON `{"text": "..."}` (≤ 3000 chars) → `audio/mpeg`; returns `501` if `gTTS` is unavailable |

## Quick Setup (Developer Reference)

1. Run the setup script from the repository root:
   - Windows (PowerShell): `.\skills\medguide-ai\scripts\setup.ps1`
   - macOS / Linux (Bash): `bash skills/medguide-ai/scripts/setup.sh`
2. Fill in `.env` (copied from `.env.example`): required `GEMINI_API_KEY`, `PINECONE_API_KEY`; optional `TAVILY_API_KEY`, `API_TOKEN`, `ALLOWED_ORIGINS`.
3. Place a licensed/open-access PDF at `data/Medical_book.pdf` and index it: `python inject.py`
4. Start the server: `uvicorn app.main:app --host 127.0.0.1 --port 8000`
5. Verify health: `python skills/medguide-ai/scripts/check_health.py`

## Publishing Checklist

- Set a strong `API_TOKEN` when exposing `/api/chat` publicly (or sit behind an authenticated backend proxy).
- Restrict `ALLOWED_ORIGINS` to your production domain(s) (comma-separated, no trailing slashes).
- Confirm `.env`, `*.db*`, and `data/*.pdf` are **not** committed to git.
- Replace any copyrighted PDF with a licensed or open-access source before indexing or deploying.
- Serve over HTTPS and verify `/api/health` returns exit code `0`.

See [INSTALL.md](INSTALL.md) for full installation, authentication testing, and deployment instructions.
