#!/usr/bin/env python3
import contextlib
import io
import ntpath
import os
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import check  # noqa: E402

CHECK = os.path.join(os.path.dirname(os.path.abspath(__file__)), "check.py")


def write(path, text=""):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as handle:
        handle.write(text)
    return path


def kinds(text, limit=8192):
    return [(severity, line, kind) for severity, line, kind, _ in check.check_text(text, limit)]


def clone(path):
    os.makedirs(os.path.join(path, ".git"))
    return path


def test_level_detection(home):
    team = os.path.join(home, "code/acme")
    shop = clone(os.path.join(team, "area/shop"))
    clone(os.path.join(team, "area/billing"))
    clone(team)
    worktree = os.path.join(team, "area/shop-feature")
    write(os.path.join(worktree, ".git"), "gitdir: elsewhere\n")
    outside = clone(os.path.join(home, "elsewhere/lib"))
    cases = {
        write(os.path.join(home, ".claude/CLAUDE.md")): "personal",
        write(os.path.join(home, "config/CLAUDE.md")): "personal",
        write(os.path.join(team, "CLAUDE.md")): "workspace",
        write(os.path.join(team, "area/CLAUDE.md")): "area",
        write(os.path.join(team, "empty-area/CLAUDE.md")): "area",
        write(os.path.join(shop, "CLAUDE.md")): "repo",
        write(os.path.join(shop, ".claude/CLAUDE.md")): "repo",
        write(os.path.join(worktree, "CLAUDE.md")): "repo",
        write(os.path.join(shop, "api/CLAUDE.md")): "subfolder",
        write(os.path.join(shop, "api/.claude/CLAUDE.md")): "subfolder",
        write(os.path.join(outside, "CLAUDE.md")): "repo",
        write(os.path.join(outside, "sub/CLAUDE.md")): "subfolder",
        write(os.path.join(home, "loose/CLAUDE.md")): "unknown",
    }
    environment = {"CLAUDE_CONFIG_DIR": os.path.join(home, "config")}
    for path, expected in cases.items():
        level = check.level_of(path, home, environment)
        assert level == expected, (path, level, expected)
    assert check.level_of(os.path.join(home, "config/CLAUDE.md"), home, {}) == "unknown"


def test_level_follows_links(home):
    repo = clone(os.path.join(home, "links/repo"))
    target = write(os.path.join(repo, "CLAUDE.md"))
    link = os.path.join(home, "link.md")
    try:
        os.symlink(target, link)
    except OSError:
        print("skipped: no right to create links")
        return
    assert check.level_of(link, home, {}) == "repo"


def test_workspace_without_own_git(home):
    team = os.path.join(home, "plain/acme")
    clone(os.path.join(team, "area/shop"))
    workspace = write(os.path.join(team, "CLAUDE.md"))
    area = write(os.path.join(team, "area/CLAUDE.md"))
    assert check.level_of(workspace, home, {}) == "workspace"
    assert check.level_of(area, home, {}) == "area"


def test_repo_with_nested_git_is_no_workspace(home):
    repo = clone(os.path.join(home, "nested/shop"))
    path = write(os.path.join(repo, "CLAUDE.md"))
    for submodule in ("libs/one", "libs/two"):
        write(os.path.join(repo, submodule, ".git"), "gitdir: ../../.git/modules/x\n")
    for ignored in (".cache/a", ".cache/b", "node_modules/a", "node_modules/b", "third-party/only-one"):
        clone(os.path.join(repo, ignored))
    assert check.level_of(path, home, {}) == "repo"


class WindowsTree:
    """Hand-written double of check.Disk: a Windows file tree given as a list of files and directories."""

    def __init__(self):
        self.path = self
        self.directories = set()
        self.files = set()

    def given_directory(self, path):
        while path not in self.directories:
            self.directories.add(path)
            path = ntpath.dirname(path)
        return self

    def given_file(self, path):
        self.files.add(path)
        return self.given_directory(ntpath.dirname(path))

    join = staticmethod(ntpath.join)
    dirname = staticmethod(ntpath.dirname)
    basename = staticmethod(ntpath.basename)
    normcase = staticmethod(ntpath.normcase)
    realpath = staticmethod(ntpath.normpath)

    def exists(self, path):
        return path in self.files or path in self.directories

    def is_directory(self, path):
        return path in self.directories

    def subdirectories(self, directory):
        return [
            ntpath.basename(path)
            for path in self.directories
            if ntpath.dirname(path) == directory and path != directory
        ]


def test_windows_paths():
    home = "C:\\Users\\Kim"
    tree = (
        WindowsTree()
        .given_directory(home)
        .given_directory("D:\\code\\acme\\.git")
        .given_directory("D:\\code\\acme\\shop\\.git")
        .given_directory("D:\\code\\acme\\area\\billing\\.git")
        .given_directory("D:\\code\\acme\\shop\\api")
        .given_file("D:\\code\\acme\\shop-feature\\.git")
        .given_directory("D:\\loose")
        .given_directory("\\\\server\\share\\lib\\.git")
    )
    environment = {"CLAUDE_CONFIG_DIR": "D:\\claude-config"}
    cases = {
        "C:\\Users\\Kim\\.claude\\CLAUDE.md": "personal",
        "c:/users/kim/.claude/CLAUDE.md": "personal",
        "D:\\Claude-Config\\CLAUDE.md": "personal",
        "D:\\code\\acme\\CLAUDE.md": "workspace",
        "D:/code/acme/CLAUDE.md": "workspace",
        "D:\\code\\acme\\area\\CLAUDE.md": "area",
        "D:\\code\\acme\\shop\\CLAUDE.md": "repo",
        "D:\\code\\acme\\shop\\.claude\\CLAUDE.md": "repo",
        "D:\\code\\acme\\shop-feature\\CLAUDE.md": "repo",
        "D:\\code\\acme\\shop\\api\\CLAUDE.md": "subfolder",
        "D:\\loose\\CLAUDE.md": "unknown",
        "\\\\server\\share\\lib\\CLAUDE.md": "repo",
    }
    for path, expected in cases.items():
        level = check.level_of(
            path,
            home,
            environment,
            tree
        )
        assert level == expected, (path, level, expected)


def test_windows_text(home):
    path = os.path.join(home, "crlf/CLAUDE.md")
    os.makedirs(os.path.dirname(path))
    with open(path, "wb") as handle:
        handle.write(b"\xef\xbb\xbf---\r\ntitle: x\r\n---\r\n- " + b"x" * 298 + b"\r\n- gr\xc3\xbcn\r\n")
    raw = check.read_text(path)
    assert raw == "---\ntitle: x\n---\n- " + "x" * 298 + "\n- grün\n", raw
    assert kinds(raw) == []


def test_size_and_line_checks():
    assert kinds("- ok\n", limit=3) == [("ERROR", 0, "size")]
    assert kinds("- " + "x" * 299 + "\n") == [("WARN", 1, "long-line")]
    assert kinds("- " + "x" * 499 + "\n") == [("ERROR", 1, "long-line")]
    assert kinds("**Nur `billing`:** Enum-Werte bleiben einzeilig, auch ab 3 Argumenten im Aufruf.") == []
    prose = "This sentence is plain running text and it is clearly longer than sixty chars."
    assert kinds(prose) == [("ERROR", 1, "prose")]
    structured = "\n".join(
        [
            "# " + prose,
            "- " + prose,
            "* " + prose,
            "+ " + prose,
            "12. " + prose,
            "| " + prose + " |",
            "> " + prose,
            "<!-- " + prose + " -->",
            "@" + prose,
            "**Nur `shop`:**",
            "Short line is fine.",
        ]
    )
    assert kinds(structured) == []


def test_stripped_regions_are_ignored():
    prose = "This sentence is plain running text and it is clearly longer than sixty chars."
    text = "\n".join(
        [
            "---",
            "title: " + prose + " weil 2026-01-01",
            "---",
            "```",
            prose + " #12 bisher",
            "```",
            "<!--",
            prose,
            "-->",
            "- see `2026-10-26-x.md` and `#42` and `weil`",
            "`" + "y" * 70 + "`",
            prose,
        ]
    )
    assert kinds(text) == [("ERROR", 12, "prose")]


def test_warnings():
    text = "\n".join(
        [
            "- Done on 2026-10-26.",
            "- Fixed in #42.",
            "- Fixed in PR 7 and PR-8.",
            "- Mach das, weil es hilft.",
            "- Deshalb so.",
            "- Sandbox, sonst Host.",
            "- Gibt es noch nicht.",
            "- Vorerst manuell.",
            "- Escaped &#123; and anchor (#section) are fine.",
            "| Entscheidung | Wahl | **Grund** |",
            "|---|---|---|",
            "| a | b | Grund |",
        ]
    )
    assert kinds(text) == [
        ("WARN", 1, "date"),
        ("WARN", 2, "pr-number"),
        ("WARN", 3, "pr-number"),
        ("WARN", 4, "why"),
        ("WARN", 5, "why"),
        ("WARN", 7, "transition"),
        ("WARN", 8, "transition"),
        ("WARN", 10, "reason-column"),
    ], kinds(text)


def test_report_format_and_truncation(home):
    path = write(os.path.join(home, "loose2/CLAUDE.md"), "- #1\n- #2\n- #3\n")
    out = io.StringIO()
    findings = check.report(
        path,
        "unknown",
        8192,
        2,
        out
    )
    assert len(findings) == 3
    assert out.getvalue().splitlines() == [
        f"{path} · unknown · 15 B / 8192 B",
        "WARN 1: pr-number: - #1",
        "WARN 2: pr-number: - #2",
        "… 1 more",
    ], out.getvalue()
    long_excerpt = check.check_text("- " + "z" * 400, 8192)[0][3]
    assert len(long_excerpt) == 80 and long_excerpt.endswith("…")


def test_exit_codes(home):
    env = dict(os.environ, HOME=home, USERPROFILE=home)

    def run(*args):
        return subprocess.run(
            [sys.executable, "-I", CHECK, *args],
            env=env,
            capture_output=True,
            encoding="utf-8"
        )

    clean = write(os.path.join(home, "loose3/CLAUDE.md"), "- fine\n")
    warned = write(os.path.join(home, "loose4/CLAUDE.md"), "- bisher\n")
    broken = write(os.path.join(home, "loose5/CLAUDE.md"), "x" * 61 + "\n")
    assert run(clean).returncode == 0
    assert run(warned).returncode == 0
    assert run(clean, broken).returncode == 1
    assert run("--max-findings", "0", broken).stdout.splitlines()[1] == "… 1 more"
    assert run(os.path.join(home, "missing.md")).returncode == 2
    assert run().returncode == 2
    assert run("--max-findings", "x", clean).returncode == 2
    limits = run("--limits")
    assert limits.returncode == 0 and "area" in limits.stdout and "2048" in limits.stdout


def test_options(home):
    path = write(os.path.join(home, "loose6/CLAUDE.md"), "- fine\n" * 400)

    def run(*args):
        out = io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(io.StringIO()):
            try:
                status = check.main(list(args))
            except SystemExit as error:
                status = error.code
        return status, out.getvalue()

    assert run(path) == (0, f"{path} · unknown · 2800 B / 8192 B\n")
    assert run("--level", "area", path) == (1, f"{path} · area · 2800 B / 2048 B\nERROR 0: size: 2800 B > 2048 B\n")
    assert run("--level", "area", "--limit", "area=3000", path)[0] == 0
    assert run("--limit", "unknown=100", path)[0] == 1
    assert "area         3000 B" in run("--limit", "area=3000", "--limits")[1]
    for wrong in (["--level", "team"], ["--limit", "team=1"], ["--limit", "area"], ["--limit", "area=-1"]):
        assert run(*wrong, path)[0] == 2, wrong


def main():
    with tempfile.TemporaryDirectory() as temp:
        home = os.path.realpath(temp)
        test_level_detection(home)
        test_level_follows_links(home)
        test_workspace_without_own_git(home)
        test_repo_with_nested_git_is_no_workspace(home)
        test_windows_paths()
        test_windows_text(home)
        test_size_and_line_checks()
        test_stripped_regions_are_ignored()
        test_warnings()
        test_report_format_and_truncation(home)
        test_exit_codes(home)
        test_options(home)
    print("ok")


if __name__ == "__main__":
    main()
