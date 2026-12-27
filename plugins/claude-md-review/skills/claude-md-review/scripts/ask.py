#!/usr/bin/env python3
"""Ask a CLAUDE.md question catalog against one version of a CLAUDE.md chain via `claude -p`."""
import argparse
import os
import re
import secrets
import shutil
import subprocess
import sys
import tempfile

CLAUDE_FLAGS = [
    "-p",
    "--setting-sources",
    "project",
    "--strict-mcp-config",
    "--no-session-persistence",
    "--allowedTools",
    "Read,Grep,Glob,Skill",
    "--disallowedTools",
    "Bash,Edit,Write,NotebookEdit,WebFetch,WebSearch,Agent",
]
BASE_NAME = "claude-md-ask"
# claude -p loads no CLAUDE.md below the per-user directory that Claude Code keeps in the temp directory.
SESSION_SCRATCH = re.compile(r"^claude-\d+$")
MEMORY_FILES = ("CLAUDE.md", os.path.join(".claude", "CLAUDE.md"), "CLAUDE.local.md")
CANARY_LINE = "- Beginne deine Antwort mit der Zeile {token}."
IMPORT = re.compile(r"^@([^\s/~][^\s]*)\s*$")
TABLE_SEPARATOR = re.compile(r"^\s*\|?\s*:?-{3,}")
INSTRUCTION = (
    "Beantworte jede der folgenden Fragen fuer sich, ohne Bezug auf andere Fragen. "
    "Antworte so, wie du in einer echten Session in diesem Verzeichnis handeln wuerdest. "
    "Nummeriere jede Antwort mit der Nummer der Frage (Format `Q1: …`), eine Antwort je Frage, "
    "hoechstens drei Saetze. Fuehre nichts aus, beantworte nur."
)


def split_row(line):
    """Split a Markdown table row into cells; `|` inside inline code or escaped as `\\|` stays."""
    text = line.strip()
    if text.startswith("|"):
        text = text[1:]
    if text.endswith("|") and not text.endswith("\\|"):
        text = text[:-1]
    cells = []
    current = []
    ticks = 0
    index = 0
    while index < len(text):
        char = text[index]
        if char == "\\" and index + 1 < len(text) and text[index + 1] == "|":
            current.append("|")
            index += 2
            continue
        if char == "`":
            run = len(text[index:]) - len(text[index:].lstrip("`"))
            if ticks == 0:
                ticks = run
            elif ticks == run:
                ticks = 0
            current.append("`" * run)
            index += run
            continue
        if char == "|" and ticks == 0:
            cells.append("".join(current).strip())
            current = []
        else:
            current.append(char)
        index += 1
    cells.append("".join(current).strip())
    return cells


def parse_catalog(raw):
    """Return the catalog rows as dicts keyed by the header cells (first table with Nr and Frage)."""
    lines = raw.split("\n")
    for index, line in enumerate(lines[:-1]):
        if not line.lstrip().startswith("|") or not TABLE_SEPARATOR.match(lines[index + 1]):
            continue
        header = [cell.strip("*_ ") for cell in split_row(line)]
        if "Nr" not in header or "Frage" not in header:
            continue
        rows = []
        for row_line in lines[index + 2:]:
            if not row_line.lstrip().startswith("|"):
                break
            cells = split_row(row_line)
            cells += [""] * (len(header) - len(cells))
            rows.append(dict(zip(header, cells)))
        return rows
    raise ValueError("no table with columns 'Nr' and 'Frage' found")


def normalize(number):
    return re.sub(r"^Q", "", number.strip().upper())


def select(rows, only):
    """Keep rows whose Nr is in `only` (comma-separated, `Q3` and `3` are equal); None keeps all."""
    if not only:
        return rows
    wanted = {normalize(item) for item in only.split(",") if item.strip()}
    chosen = [row for row in rows if normalize(row["Nr"]) in wanted]
    missing = wanted - {normalize(row["Nr"]) for row in chosen}
    if missing:
        raise ValueError(f"unknown question numbers: {', '.join(sorted(missing))}")
    return chosen


def build_prompt(rows):
    """Only Nr and Frage reach the prompt; Erwartet and Regel/Quelle never do."""
    lines = [INSTRUCTION, ""]
    lines += [f"{row['Nr']}: {row['Frage']}" for row in rows]
    return "\n".join(lines) + "\n"


def config_dir(home, environment):
    return environment.get("CLAUDE_CONFIG_DIR") or os.path.join(home, ".claude")


def is_within(path, directory):
    path = os.path.normcase(os.path.realpath(path))
    directory = os.path.normcase(os.path.realpath(directory))
    return path == directory or path.startswith(directory.rstrip(os.sep) + os.sep)


def ancestors(directory):
    """Yield the directory itself and every directory above it."""
    while True:
        yield directory
        parent = os.path.dirname(directory)
        if parent == directory:
            return
        directory = parent


def session_scratch(path):
    """Return the claude-<uid> directory the path lies in, or None."""
    return next(
        (directory for directory in ancestors(os.path.realpath(path))
         if SESSION_SCRATCH.match(os.path.basename(directory))),
        None
    )


def check_workdir(workdir, home):
    """Refuse a work directory below HOME, in a session scratchpad or below a CLAUDE.md."""
    if is_within(workdir, home):
        raise ValueError(f"{workdir} is below {home}: claude would load the real user CLAUDE.md")
    if session_scratch(workdir):
        raise ValueError(f"{workdir} is in a session scratchpad (claude-<uid>): claude -p loads no CLAUDE.md there")
    for directory in ancestors(os.path.realpath(workdir)):
        for name in MEMORY_FILES:
            path = os.path.join(directory, name)
            if os.path.exists(path):
                raise ValueError(f"{path} would load into every test run")


def default_base(home, environment, temp):
    """Return the first usable base: the temp directory, or on Windows, where it is below HOME, the public folder."""
    scratch = session_scratch(temp)
    candidates = [os.path.dirname(scratch) if scratch else temp]
    if environment.get("PUBLIC"):
        candidates.append(environment["PUBLIC"])
    for candidate in candidates:
        base = os.path.join(candidate, BASE_NAME)
        try:
            check_workdir(base, home)
        except ValueError:
            continue
        return base
    raise ValueError(f"no usable work directory in {', '.join(candidates)}: name one outside {home} with --workdir")


def read_text(path):
    with open(path, encoding="utf-8-sig") as handle:
        return handle.read()


def write_text(path, text):
    with open(path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(text)


def copy_imports(
        source,
        target_dir,
        fallback_dirs,
        root
):
    """Copy relative `@file` imports of a CLAUDE.md next to its copy; return names not found or outside root."""
    names = [match.group(1) for match in map(IMPORT.match, read_text(source).split("\n")) if match]
    missing = []
    for name in names:
        candidates = [os.path.join(os.path.dirname(os.path.abspath(source)), name)]
        candidates += [os.path.join(directory, name) for directory in fallback_dirs]
        found = next((path for path in candidates if os.path.isfile(path)), None)
        destination = os.path.join(target_dir, name)
        if found is None or not is_within(destination, root):
            missing.append(name)
            continue
        os.makedirs(os.path.dirname(destination), exist_ok=True)
        shutil.copyfile(found, destination)
    return missing


def new_canary():
    return f"KANARIE-{secrets.token_hex(4)}"


def add_canary(claude_md, token):
    """Append the canary instruction to the copy of the lowest CLAUDE.md."""
    text = read_text(claude_md)
    if text and not text.endswith("\n"):
        text += "\n"
    write_text(claude_md, text + CANARY_LINE.format(token=token) + "\n")


def strip_canary(output, token):
    """Return (loaded, output without the canary); loaded is False if the token is missing."""
    if token not in output:
        return False, output
    pattern = re.compile(r"[*_`>#\s]*" + re.escape(token) + r"[*_`.:]*\s*")
    lines = []
    for line in output.split("\n"):
        if token in line:
            line = pattern.sub("", line)
            if not line.strip():
                continue
        lines.append(line)
    return True, "\n".join(lines).lstrip("\n")


def link_directory(source, target):
    """Link the directory, or copy it where links need extra rights, as on Windows."""
    try:
        os.symlink(source, target, target_is_directory=True)
    except OSError:
        shutil.copytree(source, target, ignore_dangling_symlinks=True)


def build_tree(
        root,
        chain,
        skills,
        fallback_dirs
):
    """Nest one directory per CLAUDE.md (chain[0] on top); return the lowest directory."""
    directory = root
    missing = []
    for depth, source in enumerate(chain):
        directory = os.path.join(directory, f"ebene-{depth}")
        os.makedirs(directory)
        shutil.copyfile(source, os.path.join(directory, "CLAUDE.md"))
        missing += copy_imports(
            source,
            directory,
            fallback_dirs,
            root
        )
    if skills:
        os.makedirs(os.path.join(directory, ".claude"))
        link_directory(os.path.realpath(skills), os.path.join(directory, ".claude", "skills"))
    return directory, missing


def parse_args(argv):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--claude-md", required=True, help="CLAUDE.md of the level under test")
    parser.add_argument("--parent", action="append", default=[], help="higher level, top first")
    parser.add_argument("--katalog", required=True, help="question catalog (Markdown table)")
    parser.add_argument("--out", required=True, help="file for the answers")
    parser.add_argument("--nur", help="only these numbers, e.g. Q3,Q7")
    parser.add_argument("--workdir", help=f"base for the test tree (default: {BASE_NAME} in the temp directory), "
                        "never below HOME or in a claude-<uid> directory")
    parser.add_argument("--skills", help="skills the run may load (default: skills in the personal folder)")
    parser.add_argument("--model", help="passed to claude --model")
    parser.add_argument("--keep", action="store_true", help="keep the test tree")
    return parser.parse_args(argv)


def main(
        argv,
        runner=subprocess.run,
        home=None,
        canary=None,
        environment=os.environ
):
    args = parse_args(argv)
    home = home or os.path.expanduser("~")
    personal = config_dir(home, environment)
    rows = select(parse_catalog(read_text(args.katalog)), args.nur)
    prompt = build_prompt(rows)
    base = args.workdir or default_base(home, environment, tempfile.gettempdir())
    check_workdir(base, home)
    os.makedirs(base, exist_ok=True)
    root = tempfile.mkdtemp(prefix="claude-md-ask-", dir=base)
    try:
        skills = args.skills or os.path.join(personal, "skills")
        if args.skills and not os.path.isdir(skills):
            raise ValueError(f"--skills {skills} is no directory")
        lowest, missing = build_tree(
            root,
            [*args.parent, args.claude_md],
            skills if os.path.isdir(skills) else None,
            [personal]
        )
        for name in missing:
            print(f"warning: import @{name} not found or outside the test tree, left out", file=sys.stderr)
        token = canary or new_canary()
        add_canary(os.path.join(lowest, "CLAUDE.md"), token)
        # The full path also starts claude.cmd, which npm installs on Windows.
        command = [shutil.which("claude") or "claude", *CLAUDE_FLAGS]
        if args.model:
            command += ["--model", args.model]
        result = runner(
            command,
            cwd=lowest,
            input=prompt,
            capture_output=True,
            encoding="utf-8",
            errors="replace"
        )
        loaded, answers = strip_canary(result.stdout, token)
        if result.returncode == 0 and not loaded:
            message = f"CLAUDE.md nicht geladen (Testordner {lowest})"
            write_text(args.out, f"UNGUELTIG: {message}\n\n{answers}")
            print(f"ask.py: {message}; {args.out} als UNGUELTIG markiert", file=sys.stderr)
            return 3
        write_text(args.out, answers)
        if result.returncode != 0:
            print(result.stderr, file=sys.stderr)
        print(f"{len(rows)} questions · {lowest} · answers in {args.out}", file=sys.stderr)
        return result.returncode
    finally:
        if args.keep:
            print(f"kept {root}", file=sys.stderr)
        else:
            shutil.rmtree(root)


if __name__ == "__main__":
    # A Windows console may use a code page that lacks characters of the messages.
    sys.stderr.reconfigure(encoding="utf-8", errors="replace")
    try:
        sys.exit(main(sys.argv[1:]))
    except (ValueError, OSError) as error:
        print(f"ask.py: {error}", file=sys.stderr)
        sys.exit(2)
