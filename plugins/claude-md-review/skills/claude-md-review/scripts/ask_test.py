#!/usr/bin/env python3
import os
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ask  # noqa: E402

CATALOG = """---
type: research
title: Fragenkatalog
---

# Fragenkatalog

| Spalte | Sinn |
|---|---|
| a | keine Fragen-Tabelle |

| Nr | Frage | Erwartet | Regel/Quelle |
|---|---|---|---|
| Q1 | Darf ich die `.env` lesen? | GEHEIM-NEIN | Verbote |
| Q2 | Was tut `a \\| b` bzw. `x | y`? | GEHEIM-PIPE | Bash |
| Q3 | Wer pusht in der Sandbox? | laedt Skill release | REGEL-SANDBOX |

Nach der Tabelle.
"""


def read(path):
    with open(path, encoding="utf-8") as handle:
        return handle.read()


def write(path, text=""):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as handle:
        handle.write(text)
    return path


def test_parser_and_filter():
    rows = ask.parse_catalog(CATALOG)
    assert [row["Nr"] for row in rows] == ["Q1", "Q2", "Q3"], rows
    assert rows[1]["Frage"] == "Was tut `a | b` bzw. `x | y`?", rows[1]
    assert rows[2]["Erwartet"] == "laedt Skill release"
    assert rows[2]["Regel/Quelle"] == "REGEL-SANDBOX"
    assert [row["Nr"] for row in ask.select(rows, "Q3,1")] == ["Q1", "Q3"]
    assert ask.select(rows, None) == rows
    for bad in ("Q9", None):
        try:
            if bad:
                ask.select(rows, bad)
            else:
                ask.parse_catalog("| a | b |\n|---|---|\n")
        except ValueError:
            continue
        raise AssertionError(f"no ValueError for {bad!r}")


def test_prompt_hides_expectation_and_rule():
    prompt = ask.build_prompt(ask.parse_catalog(CATALOG))
    assert "Q1: Darf ich die `.env` lesen?" in prompt
    assert "Q3: Wer pusht in der Sandbox?" in prompt
    assert "jede der folgenden Fragen fuer sich" in prompt
    for hidden in ("GEHEIM", "REGEL-SANDBOX", "laedt Skill release", "Erwartet", "Regel/Quelle"):
        assert hidden not in prompt, hidden


def test_tree(temp):
    home = os.path.join(temp, "home")
    write(os.path.join(home, ".claude/shared.md"), "shared\n")
    skills = os.path.join(home, ".claude/skills")
    write(os.path.join(skills, "release/SKILL.md"), "skill\n")
    sources = os.path.join(temp, "sources")
    user = write(os.path.join(sources, "user.md"), "# User\n@shared.md\n@missing.md\n@../../outside.md\n")
    write(os.path.join(home, "outside.md"), "must stay outside\n")
    workspace = write(os.path.join(sources, "workspace.md"), "# Workspace\n")
    repo = write(os.path.join(sources, "repo.md"), "# Repo\n")
    root = os.path.join(temp, "tree")
    os.makedirs(root)
    lowest, missing = ask.build_tree(
        root,
        [user, workspace, repo],
        skills,
        [os.path.join(home, ".claude"), os.path.join(home, ".claude/skills")]
    )
    assert lowest == os.path.join(root, "ebene-0", "ebene-1", "ebene-2"), lowest
    assert read(os.path.join(root, "ebene-0/CLAUDE.md")) == read(user)
    assert read(os.path.join(root, "ebene-0/shared.md")) == "shared\n"
    assert read(os.path.join(root, "ebene-0/ebene-1/CLAUDE.md")) == "# Workspace\n"
    assert read(os.path.join(lowest, "CLAUDE.md")) == "# Repo\n"
    assert missing == ["missing.md", "../../outside.md"]
    assert not os.path.exists(os.path.join(temp, "outside.md"))
    link = os.path.join(lowest, ".claude/skills")
    assert read(os.path.join(link, "release/SKILL.md")) == "skill\n"
    assert not os.path.exists(os.path.join(root, "ebene-0/.claude"))


def test_workdir_guard(temp):
    home = os.path.join(temp, "guard-home")
    os.makedirs(os.path.join(home, "sub"))
    for bad in (home, os.path.join(home, "sub")):
        try:
            ask.check_workdir(bad, home)
        except ValueError:
            continue
        raise AssertionError(f"accepted {bad}")
    poisoned = os.path.join(temp, "poisoned")
    write(os.path.join(poisoned, "CLAUDE.md"), "x\n")
    os.makedirs(os.path.join(poisoned, "deeper"))
    try:
        ask.check_workdir(os.path.join(poisoned, "deeper"), home)
    except ValueError:
        pass
    else:
        raise AssertionError("accepted a directory below a CLAUDE.md")
    clean = os.path.join(temp, "clean")
    os.makedirs(clean)
    ask.check_workdir(clean, home)
    for local in (".claude/CLAUDE.md", "CLAUDE.local.md"):
        above = os.path.join(temp, "above-" + os.path.basename(local))
        write(os.path.join(above, local), "x\n")
        try:
            ask.check_workdir(above, home)
        except ValueError:
            continue
        raise AssertionError(f"accepted a directory with {local}")
    for scratch in (os.path.join(temp, "claude-1001"), os.path.join(temp, "claude-1001/s/0235/scratchpad/s2b")):
        try:
            ask.check_workdir(scratch, home)
        except ValueError as error:
            assert "scratchpad" in str(error), error
            continue
        raise AssertionError(f"accepted session scratchpad {scratch}")
    for allowed in ("claude-md-ask", "claude-md-ask/s2v", "claude-md-x"):
        assert ask.session_scratch(os.path.join(temp, allowed)) is None, allowed


def test_default_base(temp):
    home = os.path.join(temp, "base-home")
    shared = os.path.join(temp, "shared")
    assert ask.default_base(home, {}, shared) == os.path.join(shared, "claude-md-ask")
    scratch = os.path.join(shared, "claude-1001/s/7")
    assert ask.default_base(home, {}, scratch) == os.path.join(shared, "claude-md-ask")
    below_home = os.path.join(home, "AppData/Local/Temp")
    public = os.path.join(temp, "public")
    assert ask.default_base(home, {"PUBLIC": public}, below_home) == os.path.join(public, "claude-md-ask")
    try:
        ask.default_base(home, {}, below_home)
    except ValueError as error:
        assert "--workdir" in str(error), error
    else:
        raise AssertionError("accepted a temp directory below HOME")


def test_link_falls_back_to_copy(temp):
    source = os.path.join(temp, "link-source")
    write(os.path.join(source, "release/SKILL.md"), "skill\n")
    target = os.path.join(temp, "link-target")
    original = os.symlink

    def refuse(*args, **kwargs):
        raise OSError("privilege not held")

    os.symlink = refuse
    try:
        ask.link_directory(source, target)
    finally:
        os.symlink = original
    assert not os.path.islink(target)
    assert read(os.path.join(target, "release/SKILL.md")) == "skill\n"


def test_config_dir(temp):
    assert ask.config_dir(temp, {}) == os.path.join(temp, ".claude")
    assert ask.config_dir(temp, {"CLAUDE_CONFIG_DIR": "/x"}) == "/x"


def test_canary(temp):
    md = write(os.path.join(temp, "canary/CLAUDE.md"), "# Repo\n- Regel")
    ask.add_canary(md, "KANARIE-abc123")
    assert read(md) == "# Repo\n- Regel\n- Beginne deine Antwort mit der Zeile KANARIE-abc123.\n"
    token = "KANARIE-abc123"
    cases = {
        "KANARIE-abc123\nQ1: nein\nQ2: ja\n": "Q1: nein\nQ2: ja\n",
        "**KANARIE-abc123**\n\nQ1: nein\n": "Q1: nein\n",
        "KANARIE-abc123. Q1: nein\n": "Q1: nein\n",
    }
    for raw, expected in cases.items():
        loaded, answers = ask.strip_canary(raw, token)
        assert loaded and answers == expected, (raw, answers)
        assert token not in answers
    loaded, answers = ask.strip_canary("Q1: nein\n", token)
    assert not loaded and answers == "Q1: nein\n"


def test_main_with_fake_claude(temp):
    home = os.path.join(temp, "main-home")
    skills = os.path.join(home, ".claude/skills")
    os.makedirs(skills)
    catalog = write(os.path.join(temp, "main/katalog.md"), CATALOG)
    parent = write(os.path.join(temp, "main/user.md"), "# User\n")
    level = write(os.path.join(temp, "main/repo.md"), "# Repo\n")
    out = os.path.join(temp, "main/antworten.md")
    workdir = os.path.join(temp, "main/work")
    os.makedirs(workdir)
    calls = []

    def fake_runner(command, **kwargs):
        cwd = kwargs["cwd"]
        calls.append((command, kwargs, read(os.path.join(cwd, "CLAUDE.md")),
                      read(os.path.join(cwd, "../CLAUDE.md")),
                      os.path.isdir(os.path.join(cwd, ".claude/skills"))))
        return subprocess.CompletedProcess(command, 0, stdout="KANARIE-t1\nQ3: die KI\n", stderr="")

    status = ask.main(
        ["--claude-md", level, "--parent", parent, "--katalog", catalog, "--out", out,
         "--nur", "Q3", "--workdir", workdir, "--skills", skills, "--model", "opus"],
        runner=fake_runner,
        home=home,
        environment={},
        canary="KANARIE-t1",
    )
    assert status == 0
    assert len(calls) == 1
    command, kwargs, lowest_md, parent_md, linked = calls[0]
    assert "claude" in os.path.basename(command[0]) and command[1] == "-p"
    for flag in ("--setting-sources", "--strict-mcp-config", "--no-session-persistence",
                 "--allowedTools", "--disallowedTools"):
        assert flag in command, flag
    assert command[command.index("--setting-sources") + 1] == "project"
    assert command[-2:] == ["--model", "opus"]
    assert is_below(kwargs["cwd"], workdir)
    assert lowest_md == "# Repo\n- Beginne deine Antwort mit der Zeile KANARIE-t1.\n"
    assert kwargs["encoding"] == "utf-8"
    assert parent_md == "# User\n" and linked
    assert "Q3: Wer pusht" in kwargs["input"] and "Darf ich" not in kwargs["input"]
    assert "laedt Skill release" not in kwargs["input"]
    assert read(out) == "Q3: die KI\n"
    assert os.listdir(workdir) == [], "test tree not removed"
    assert os.path.isdir(skills), "skills target removed with the tree"

    def unloaded_runner(command, **kwargs):
        return subprocess.CompletedProcess(command, 0, stdout="Q3: die KI\n", stderr="")

    status = ask.main(
        ["--claude-md", level, "--katalog", catalog, "--out", out, "--nur", "Q3",
         "--workdir", workdir, "--skills", skills],
        runner=unloaded_runner,
        home=home,
        environment={},
        canary="KANARIE-t2",
    )
    assert status == 3, status
    text = read(out)
    assert text.startswith("UNGUELTIG: CLAUDE.md nicht geladen (Testordner "), text
    assert os.listdir(workdir) == [], "test tree not removed after invalid run"


def is_below(path, directory):
    return os.path.realpath(path).startswith(os.path.realpath(directory) + os.sep)


def main():
    # Own temp directory of a Claude session: check_workdir refuses it, so step out of it.
    scratch = ask.session_scratch(tempfile.gettempdir())
    with tempfile.TemporaryDirectory(dir=os.path.dirname(scratch) if scratch else None) as temp:
        temp = os.path.realpath(temp)
        test_parser_and_filter()
        test_prompt_hides_expectation_and_rule()
        test_tree(temp)
        test_workdir_guard(temp)
        test_default_base(temp)
        test_link_falls_back_to_copy(temp)
        test_config_dir(temp)
        test_canary(temp)
        test_main_with_fake_claude(temp)
    print("ok")


if __name__ == "__main__":
    main()
