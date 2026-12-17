"""PostToolUse safety and syntax guard for ECHOBOUND Antigravity workspace."""
import json
import re
import sys
from pathlib import Path

SECRET_PATTERNS = [
    re.compile(r"AKIA[0-9A-Z]{16}"),
    re.compile(r"gh[pousr]_[A-Za-z0-9]{20,}"),
    re.compile(r"sk-[A-Za-z0-9_-]{20,}"),
    re.compile(r"AIza[0-9A-Za-z\-_]{35}"),
    re.compile(r"-----BEGIN (RSA|EC|OPENSSH|PRIVATE) KEY-----"),
]


def main() -> int:
    raw = sys.stdin.read()
    if not raw.strip():
        return 0

    try:
        payload = json.loads(raw)
    except json.JSONDecodeError:
        return 0

    tool_input = payload.get("tool_input") or payload.get("input") or {}
    path_str = tool_input.get("Path") or tool_input.get("path") or ""
    if not path_str:
        return 0

    target = Path(path_str)
    if not target.exists() or not target.is_file():
        return 0

    # Fast JSON sanity check inside .agents/ or Tools/
    if target.suffix.lower() == ".json":
        try:
            json.loads(target.read_text(encoding="utf-8"))
        except json.JSONDecodeError as exc:
            print(f"[ECHOBOUND Hook] Invalid JSON written to {target}: {exc}", file=sys.stderr)
            return 2

    # Fast secret scan on text files under workspace
    if target.suffix.lower() in {".json", ".md", ".ps1", ".py", ".gd", ".txt", ".yaml", ".yml"}:
        try:
            text = target.read_text(encoding="utf-8", errors="ignore")
            for pat in SECRET_PATTERNS:
                if pat.search(text):
                    print(
                        f"[ECHOBOUND Hook] Potential credential pattern detected in {target}!",
                        file=sys.stderr,
                    )
                    return 2
        except OSError:
            pass

    return 0


if __name__ == "__main__":
    sys.exit(main())
