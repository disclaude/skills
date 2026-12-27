#!/usr/bin/env python3
import json
import os
import shutil
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import remind  # noqa: E402


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as handle:
        handle.write(text)
    return path


def event(tool, path):
    return json.dumps({"tool_name": tool, "tool_input": {"file_path": path}}).encode("utf-8")


def context_of(output):
    specific = json.loads(output)["hookSpecificOutput"]
    assert specific["hookEventName"] == "PostToolUse"
    return specific["additionalContext"]


def test_reports_findings(temp):
    path = write(os.path.join(temp, "dir with space/CLAUDE.md"), "Prüfung " + "x" * 60 + "\n")
    for tool in ("Edit", "Write"):
        context = context_of(remind.reminder(event(tool, path)))
        for part in ("claude-md-review", path, "check.py (exit 1)", "ERROR 1: prose: Prüfung"):
            assert part in context, (part, context)


def test_stays_silent():
    silent = [
        event("Edit", "/repo/README.md"),
        event("Write", "/repo/CLAUDE.md.bak"),
        event("Read", "/repo/CLAUDE.md"),
        b"",
        b"{not valid json",
        b"[]",
        b"\xff",
        b'{"tool_name": "Edit"}',
        b'{"tool_name": "Edit", "tool_input": {"file_path": null}}',
    ]
    for raw in silent:
        assert remind.reminder(raw) == "", raw


def test_windows_path():
    assert remind.edited_claude_md(event("Edit", "C:\\code\\shop\\CLAUDE.md")) == "C:\\code\\shop\\CLAUDE.md"
    assert remind.edited_claude_md(event("Edit", "C:\\code\\shop\\NOT-CLAUDE.md")) is None


def test_missing_checker(temp):
    context = context_of(remind.reminder(event("Edit", "/repo/CLAUDE.md"), os.path.join(temp, "missing.py")))
    assert "konnte nicht laufen" in context


def configured_command():
    with open(os.path.join(remind.PLUGIN_ROOT, "hooks", "hooks.json"), encoding="utf-8") as handle:
        command = json.load(handle)["hooks"]["PostToolUse"][0]["hooks"][0]["command"]
    return command.replace("${CLAUDE_PLUGIN_ROOT}", remind.PLUGIN_ROOT)


def run_configured_command(shell, raw, path):
    return subprocess.run(
        [shell, "-c", configured_command()],
        input=raw,
        capture_output=True,
        env={**os.environ, "PATH": path}
    )


def test_configured_command(temp):
    shell = shutil.which("sh")
    if shell is None:
        print("skipped: no sh")
        return
    path = write(os.path.join(temp, "repo/CLAUDE.md"), "- fine\n")
    result = run_configured_command(shell, event("Edit", path), os.environ["PATH"])
    assert result.returncode == 0
    assert "check.py (exit 0)" in context_of(result.stdout), result.stdout

    without_python = os.path.join(temp, "empty-path")
    os.makedirs(without_python)
    result = run_configured_command(shell, event("Edit", path), without_python)
    assert result.returncode == 0 and result.stdout == b"", result

    every_name = os.path.join(temp, "every-name")
    os.makedirs(every_name)
    for name in ("python3", "python", "py"):
        launcher = write(
            os.path.join(every_name, name),
            f'#!{shell}\n[ "$1" = "-3" ] && shift\nexec "{sys.executable}" "$@"\n'
        )
        os.chmod(launcher, 0o755)
    result = run_configured_command(shell, event("Edit", path), every_name)
    assert "check.py (exit 0)" in context_of(result.stdout), "more than one report"


def main():
    with tempfile.TemporaryDirectory() as temp:
        temp = os.path.realpath(temp)
        test_reports_findings(temp)
        test_stays_silent()
        test_windows_path()
        test_missing_checker(temp)
        test_configured_command(temp)
    print("ok")


if __name__ == "__main__":
    main()
