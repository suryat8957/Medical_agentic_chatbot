"""Lightweight health check for a running MedGuide AI server.

Exit codes:
  0: Server is healthy and required API keys are configured.
  1: Request failed, invalid JSON, or unexpected response format.
  2: Server is healthy, but required API keys are not configured.
"""

import argparse
import json
import sys
import urllib.error
import urllib.request


def check_health(base_url: str, timeout: float = 10.0) -> int:
    url = base_url.rstrip("/") + "/api/health"
    req = urllib.request.Request(url, method="GET")
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            raw_bytes = resp.read()
    except urllib.error.HTTPError as exc:
        print(f"Health check failed: HTTP {exc.code} at {url}", file=sys.stderr)
        return 1
    except urllib.error.URLError as exc:
        print(f"Health check failed: {exc.reason} ({url})", file=sys.stderr)
        return 1
    except TimeoutError:
        print(f"Health check failed: request timed out after {timeout}s ({url})", file=sys.stderr)
        return 1
    except OSError as exc:
        print(f"Health check failed: {exc} ({url})", file=sys.stderr)
        return 1

    try:
        text = raw_bytes.decode("utf-8")
    except UnicodeDecodeError as exc:
        print(f"Health check failed: response is not valid UTF-8 ({exc})", file=sys.stderr)
        return 1

    if not text.strip():
        print(f"Health check failed: empty response body from {url}", file=sys.stderr)
        return 1

    try:
        data = json.loads(text)
    except json.JSONDecodeError as exc:
        preview = text[:200].replace("\n", " ")
        print(
            f"Health check failed: invalid JSON response ({exc}). Body preview: {preview!r}",
            file=sys.stderr,
        )
        return 1

    if not isinstance(data, dict):
        print(
            f"Health check failed: expected JSON object, got {type(data).__name__}",
            file=sys.stderr,
        )
        return 1

    status = data.get("status")
    configured = data.get("configured")

    if status != "ok" or not isinstance(configured, bool):
        print(
            "Health check failed: unexpected response format "
            f"(expected status='ok' and boolean 'configured'). Got: {json.dumps(data)}",
            file=sys.stderr,
        )
        return 1

    print(json.dumps(data, indent=2))
    if not configured:
        print(
            "Warning: server is running, but GEMINI_API_KEY / PINECONE_API_KEY are not configured.",
            file=sys.stderr,
        )
        return 2
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Verify MedGuide AI /api/health endpoint.")
    parser.add_argument(
        "--url",
        default="http://127.0.0.1:8000",
        help="Base URL of the MedGuide AI server (default: http://127.0.0.1:8000)",
    )
    parser.add_argument(
        "--timeout",
        type=float,
        default=10.0,
        help="Request timeout in seconds (default: 10.0)",
    )
    args = parser.parse_args()
    if args.timeout <= 0:
        print("Error: --timeout must be greater than 0.", file=sys.stderr)
        return 1
    return check_health(args.url, timeout=args.timeout)


if __name__ == "__main__":
    raise SystemExit(main())
