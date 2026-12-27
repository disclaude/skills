#!/usr/bin/env python3
"""Check CLAUDE.md files against the writing rule of the skill claude-md-review."""
import argparse
import os
import re
import sys

LIMITS = {
    "personal": 10 * 1024,
    "workspace": 12 * 1024,
    "area": 2 * 1024,
    "repo": 8 * 1024,
    "subfolder": 4 * 1024,
    "unknown": 8 * 1024,
}
# Area and repo below a workspace: two levels, plus one to spare.
SCAN_DEPTH = 3
LONG_LINE = 300
# Above 500 characters a line holds more than one thought.
LONG_LINE_ERROR = 500
PROSE_LINE = 60
EXCERPT = 80

DATE = re.compile(r"\b20\d\d-\d\d-\d\d\b")
PR_NUMBER = re.compile(r"(?<![\w&])#\d+\b|\bPR[ -]\d+\b")
# "sonst" left out: in rules it marks the else branch ("Sandbox, sonst Host"), not a reason.
WHY = re.compile(r"\b(weil|damit|denn|deshalb|daher|darum)\b", re.IGNORECASE)
TRANSITION = re.compile(
    r"\b(noch nicht|bisher|vorerst|ausstehend|seit dem|bis auf weiteres)\b",
    re.IGNORECASE,
)
REASON_CELLS = {"grund", "warum", "begruendung", "begründung", "reason", "why"}
# "**Nur `x`:** …" marks a rule that holds for one part only, it is no prose.
STRUCTURE = re.compile(r"(#|[-*+]\s|[-*+]$|\d+[.)]\s|\||>|<|@|\*\*Nur\b)")
TABLE_SEPARATOR = re.compile(r"^\s*\|?\s*:?-{3,}")
INLINE_CODE = re.compile(r"(`+).+?\1")
FENCE = re.compile(r"^\s*(```|~~~)")


class Disk:
    """The questions level_of asks the file system."""

    path = os.path

    def exists(self, path):
        return os.path.exists(path)

    def is_directory(self, path):
        return os.path.isdir(path)

    def subdirectories(self, directory):
        try:
            with os.scandir(directory) as entries:
                return [entry.name for entry in entries if entry.is_dir(follow_symlinks=False)]
        except OSError:
            return []


def ancestors(directory, disk):
    """Yield the directory itself and every directory above it."""
    while True:
        yield directory
        parent = disk.path.dirname(directory)
        if parent == directory:
            return
        directory = parent


def nearest_git_root(directory, disk):
    return next(
        (candidate for candidate in ancestors(directory, disk) if disk.exists(disk.path.join(candidate, ".git"))),
        None
    )


def has_clones_below(
        directory,
        wanted,
        disk
):
    """Tell whether at least `wanted` clones lie below; submodules and worktrees have a .git file and do not count."""
    found = 0
    level = [directory]
    for _ in range(SCAN_DEPTH):
        following = []
        for parent in level:
            for name in disk.subdirectories(parent):
                if name.startswith(".") or name == "node_modules":
                    continue
                child = disk.path.join(parent, name)
                if disk.is_directory(disk.path.join(child, ".git")):
                    found += 1
                    if found >= wanted:
                        return True
                elif not disk.exists(disk.path.join(child, ".git")):
                    following.append(child)
        level = following
    return False


def is_workspace(directory, disk):
    """A git root needs two clones below: a single one may be an ignored dependency."""
    is_git_root = disk.exists(disk.path.join(directory, ".git"))
    return has_clones_below(directory, 2 if is_git_root else 1, disk)


def personal_files(home, environment, disk):
    directories = [disk.path.join(home, ".claude")]
    if environment.get("CLAUDE_CONFIG_DIR"):
        directories.append(environment["CLAUDE_CONFIG_DIR"])
    return [disk.path.join(directory, "CLAUDE.md") for directory in directories]


def level_of(
        path,
        home,
        environment=os.environ,
        disk=Disk()
):
    """Derive the level from where the file lies, never from directory names."""
    def key(name):
        return disk.path.normcase(disk.path.realpath(name))

    if key(path) in {key(file) for file in personal_files(home, environment, disk)}:
        return "personal"
    directory = disk.path.dirname(disk.path.realpath(path))
    if disk.path.basename(directory) == ".claude":
        directory = disk.path.dirname(directory)
    git_root = nearest_git_root(directory, disk)
    if git_root == directory:
        return "workspace" if is_workspace(directory, disk) else "repo"
    if git_root:
        return "area" if is_workspace(git_root, disk) else "subfolder"
    if not is_workspace(directory, disk):
        return "unknown"
    above = list(ancestors(directory, disk))[1:]
    return "area" if any(disk.exists(disk.path.join(parent, "CLAUDE.md")) for parent in above) else "workspace"


def text_lines(raw):
    """Yield (line number, raw line, line without inline code) outside frontmatter and fences."""
    lines = raw.split("\n")
    start = 0
    if lines and lines[0].strip() == "---":
        for index in range(1, len(lines)):
            if lines[index].strip() == "---":
                start = index + 1
                break
    fence = None
    in_comment = False
    for index in range(start, len(lines)):
        line = lines[index]
        match = FENCE.match(line)
        if fence:
            if match and match.group(1) == fence:
                fence = None
            continue
        if match:
            fence = match.group(1)
            continue
        if in_comment or line.lstrip().startswith("<!--"):
            in_comment = "-->" not in line
            continue
        yield index + 1, line, INLINE_CODE.sub("", line)


def is_reason_header(line, next_line):
    if not line.lstrip().startswith("|") or not TABLE_SEPARATOR.match(next_line or ""):
        return False
    cells = {cell.strip().strip("*_").strip().lower() for cell in line.strip().strip("|").split("|")}
    return bool(cells & REASON_CELLS)


def size_of(raw):
    return len(raw.encode("utf-8"))


def check_text(raw, limit):
    """Return findings as (severity, line, kind, excerpt)."""
    findings = []
    size = size_of(raw)
    if size > limit:
        findings.append(("ERROR", 0, "size", f"{size} B > {limit} B"))
    all_lines = raw.split("\n")
    for number, line, text in text_lines(raw):
        stripped = text.strip()
        excerpt = line.strip()
        if len(excerpt) > EXCERPT:
            excerpt = excerpt[:EXCERPT - 1] + "…"
        found = []
        if len(line) > LONG_LINE:
            found.append(("ERROR" if len(line) > LONG_LINE_ERROR else "WARN", "long-line"))
        if len(stripped) > PROSE_LINE and not STRUCTURE.match(stripped):
            found.append(("ERROR", "prose"))
        if DATE.search(text):
            found.append(("WARN", "date"))
        if PR_NUMBER.search(text):
            found.append(("WARN", "pr-number"))
        if WHY.search(text):
            found.append(("WARN", "why"))
        if TRANSITION.search(text):
            found.append(("WARN", "transition"))
        following = all_lines[number] if number < len(all_lines) else ""
        if is_reason_header(line, following):
            found.append(("WARN", "reason-column"))
        findings.extend((severity, number, kind, excerpt) for severity, kind in found)
    return findings


def read_text(path):
    """Read as UTF-8 with LF, so a Windows checkout has the same size and findings."""
    with open(path, "rb") as handle:
        return handle.read().decode("utf-8-sig", errors="replace").replace("\r\n", "\n")


def report(
        path,
        level,
        limit,
        max_findings,
        out
):
    """Print one file's report; return its findings, or None if unreadable."""
    try:
        raw = read_text(path)
    except OSError as error:
        print(f"{path}: cannot read: {error.strerror}", file=sys.stderr)
        return None
    findings = check_text(raw, limit)
    print(f"{path} · {level} · {size_of(raw)} B / {limit} B", file=out)
    for severity, line, kind, excerpt in findings[:max_findings]:
        print(f"{severity} {line}: {kind}: {excerpt}", file=out)
    if len(findings) > max_findings:
        print(f"… {len(findings) - max_findings} more", file=out)
    return findings


def level_limit(value):
    level, _, limit = value.partition("=")
    if level not in LIMITS or not limit.isdecimal():
        raise argparse.ArgumentTypeError(f"{value!r} is not LEVEL=BYTES with a level of {', '.join(LIMITS)}")
    return level, int(limit)


def natural_number(value):
    if not value.isdecimal():
        raise argparse.ArgumentTypeError(f"{value!r} is not a natural number")
    return int(value)


def parse_args(argv):
    parser = argparse.ArgumentParser(
        description=__doc__,
        epilog="exit 0: no error, 1: errors found, 2: wrong call or unreadable file"
    )
    parser.add_argument("files", nargs="*", metavar="FILE")
    parser.add_argument("--level", choices=LIMITS, help="level of all files, instead of deriving it")
    parser.add_argument(
        "--limit",
        action="append",
        default=[],
        type=level_limit,
        metavar="LEVEL=BYTES",
        help="other limit for one level, repeatable"
    )
    parser.add_argument("--limits", action="store_true", help="print the limits and stop")
    parser.add_argument("--max-findings", type=natural_number, default=40, metavar="N")
    args = parser.parse_args(argv)
    if not args.files and not args.limits:
        parser.error("no FILE given")
    return args


def main(argv):
    args = parse_args(argv)
    limits = {**LIMITS, **dict(args.limit)}
    if args.limits:
        for level, limit in limits.items():
            print(f"{level:<10} {limit:>6} B")
        return 0
    home = os.path.expanduser("~")
    status = 0
    for path in args.files:
        level = args.level or level_of(path, home)
        findings = report(
            path,
            level,
            limits[level],
            args.max_findings,
            sys.stdout
        )
        if findings is None:
            status = 2
        elif status == 0 and any(finding[0] == "ERROR" for finding in findings):
            status = 1
    return status


if __name__ == "__main__":
    # A Windows console may use a code page that lacks characters of the excerpts.
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    sys.stderr.reconfigure(encoding="utf-8", errors="replace")
    sys.exit(main(sys.argv[1:]))
