#!/usr/bin/env python3
"""PostToolUse hook: after Edit or Write on a CLAUDE.md, report the check.py result as context.

hooks.json tries python3, py and python in turn, in a form that sh, Git Bash and PowerShell all accept.
The first one that starts reads stdin; any later one finds it empty and stays silent.
"""
import json
import os
import re
import subprocess
import sys

PLUGIN_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CHECK = os.path.join(PLUGIN_ROOT, "skills", "claude-md-review", "scripts", "check.py")
MAX_FINDINGS = "15"
TIMEOUT_SECONDS = 20


def edited_claude_md(raw):
    """Return the path of the edited CLAUDE.md, or None for any other input."""
    try:
        event = json.loads(raw.decode("utf-8"))
        if event["tool_name"] not in ("Edit", "Write"):
            return None
        path = event["tool_input"]["file_path"]
        return path if re.split(r"[\\/]", path)[-1] == "CLAUDE.md" else None
    except (ValueError, KeyError, TypeError):
        return None


def check_result(path, check):
    if not os.path.isfile(check):
        return f"check.py konnte nicht laufen: {check} fehlt."
    try:
        result = subprocess.run(
            [sys.executable, check, "--max-findings", MAX_FINDINGS, path],
            stdin=subprocess.DEVNULL,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            encoding="utf-8",
            errors="replace",
            timeout=TIMEOUT_SECONDS
        )
    except (OSError, subprocess.SubprocessError) as error:
        return f"check.py konnte nicht laufen: {error}"
    return f"check.py (exit {result.returncode}):\n{result.stdout.strip()}"


def reminder(raw, check=CHECK):
    """Return the hook output as JSON text, or an empty string if there is nothing to say."""
    path = edited_claude_md(raw)
    if path is None:
        return ""
    context = f"CLAUDE.md geaendert: {path}. Pflicht: Skill claude-md-review anwenden. {check_result(path, check)}"
    # ASCII escapes keep the output independent of the console encoding.
    return json.dumps({"hookSpecificOutput": {"hookEventName": "PostToolUse", "additionalContext": context}})


if __name__ == "__main__":
    output = reminder(sys.stdin.buffer.read())
    if output:
        print(output)
