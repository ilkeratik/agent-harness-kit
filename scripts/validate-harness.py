#!/usr/bin/env python3
"""Zero-dependency validator & regression test suite for agent-harness-kit.

Checks:
1. Open Agent Skills + Kilo Code SKILL.md frontmatter compliance, line-count budget, and reference links.
2. Kilo Code .kilo/commands/*.md and .kilo/agents/*.md schema and reserved-name checks.
3. Antigravity .agents/hooks.json schema and live contract regression tests for PreToolUse, PostToolUse, and Stop hooks.
4. Kilo worktree script syntax and deterministic port isolation.
5. Golden trigger-separation evals across all 7 skill descriptions (evals/trigger-eval-cases.json).
"""
from __future__ import annotations

import json
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile

KIT_ROOT = pathlib.Path(__file__).resolve().parent.parent
ALLOWED_SKILL_KEYS = {"name", "description", "license", "compatibility"}
ALLOWED_HOOK_EVENTS = {
    "SessionStart",
    "PreToolUse",
    "PostToolUse",
    "PreInvocation",
    "PostInvocation",
    "Stop",
}


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr)
    sys.exit(1)


def parse_top_frontmatter(text: str, path: pathlib.Path) -> dict[str, str]:
    match = re.match(r"^---\n(.*?)\n---\n", text, re.S)
    if not match:
        fail(f"{path}: missing YAML frontmatter block")
    fm: dict[str, str] = {}
    for line in match.group(1).splitlines():
        if not line.strip() or line.startswith((" ", "\t")):
            continue
        if ":" not in line:
            fail(f"{path}: malformed frontmatter line: {line!r}")
        k, v = line.split(":", 1)
        fm[k.strip()] = v.strip()
    return fm


def run_hook(script: pathlib.Path, payload: dict, env_extra: dict[str, str] | None = None) -> dict:
    env = os.environ.copy()
    if env_extra:
        env.update(env_extra)
    proc = subprocess.run(
        [str(script)],
        input=json.dumps(payload),
        text=True,
        capture_output=True,
        env=env,
        check=False,
    )
    if proc.returncode != 0:
        fail(f"{script.name} exited {proc.returncode}: {proc.stderr}")
    try:
        return json.loads(proc.stdout)
    except json.JSONDecodeError as exc:
        fail(f"{script.name} emitted invalid JSON {proc.stdout!r}: {exc}")
    return {}


def tokenize(text: str) -> set[str]:
    return set(re.findall(r"[a-z0-9][a-z0-9._-]{2,}", text.lower()))


def check_skills(eval_cfg: dict) -> dict[str, str]:
    skills_dir = KIT_ROOT / ".agents" / "skills"
    found = sorted(p for p in skills_dir.iterdir() if p.is_dir())
    names = [p.name for p in found]
    expected = sorted(eval_cfg["expected_skills"])
    if names != expected:
        fail(f"Skill set mismatch: found {names}, expected {expected}")

    max_lines = int(eval_cfg.get("max_skill_lines", 100))
    descriptions: dict[str, str] = {}

    for d in found:
        skill_md = d / "SKILL.md"
        if not skill_md.is_file():
            fail(f"Missing {skill_md}")
        txt = skill_md.read_text(encoding="utf-8")
        lines = txt.splitlines()
        if len(lines) > max_lines:
            fail(f"{skill_md} is {len(lines)} lines (budget <= {max_lines} to prevent prompt bloat)")

        fm = parse_top_frontmatter(txt, skill_md)
        extra = set(fm.keys()) - ALLOWED_SKILL_KEYS
        if extra:
            fail(f"{skill_md} uses non-portable frontmatter keys: {extra}")
        if fm.get("name") != d.name:
            fail(f"{skill_md} name {fm.get('name')!r} != folder {d.name!r}")
        if not re.match(r"^[a-z0-9]([a-z0-9-]{0,62}[a-z0-9])?$", fm["name"]):
            fail(f"{skill_md} invalid Open Agent Skills name: {fm['name']!r}")
        desc = fm.get("description", "")
        if not (20 <= len(desc) <= 1024):
            fail(f"{skill_md} description length {len(desc)} outside [20, 1024]")
        descriptions[d.name] = desc

        for rel_link in re.findall(r"\]\(((?:references|scripts|assets)/[^)#]+)", txt):
            if not (d / rel_link).exists():
                fail(f"{skill_md} broken bundled resource link: {rel_link}")

    print(f"[ok] Validated {len(found)} skills (Open Agent Skills + Kilo Code spec, <= {max_lines} lines)")
    return descriptions


def check_kilo_files() -> None:
    kilo_dir = KIT_ROOT / ".kilo"
    commands = sorted((kilo_dir / "commands").glob("*.md"))
    agents = sorted((kilo_dir / "agents").glob("*.md"))
    if not commands or not agents:
        fail("Expected non-empty .kilo/commands and .kilo/agents")

    for cmd in commands:
        if cmd.stem == "goal":
            fail(f"{cmd}: 'goal' is a reserved command name in Kilo Code")
        fm = parse_top_frontmatter(cmd.read_text(encoding="utf-8"), cmd)
        if not fm.get("description"):
            fail(f"{cmd}: missing description")

    for ag in agents:
        fm = parse_top_frontmatter(ag.read_text(encoding="utf-8"), ag)
        if not fm.get("description") or fm.get("mode") not in {"subagent", "primary", "all"}:
            fail(f"{ag}: must define description and valid mode")

    for sh_script in (kilo_dir / "setup-script", kilo_dir / "run-script"):
        proc = subprocess.run(["sh", "-n", str(sh_script)], capture_output=True, text=True, check=False)
        if proc.returncode != 0:
            fail(f"POSIX sh syntax error in {sh_script}: {proc.stderr}")

    with tempfile.TemporaryDirectory() as td1, tempfile.TemporaryDirectory() as td2:
        out1 = subprocess.check_output(
            [str(kilo_dir / "run-script")],
            env={**os.environ, "WORKTREE_PATH": td1},
            text=True,
        )
        out2 = subprocess.check_output(
            [str(kilo_dir / "run-script")],
            env={**os.environ, "WORKTREE_PATH": td2},
            text=True,
        )
        if "PORT=" not in out1 or out1.strip() == out2.strip():
            fail(f"Worktree run-script failed isolation check: {out1!r} vs {out2!r}")

    print(f"[ok] Validated {len(commands)} Kilo commands, {len(agents)} Kilo subagents, and worktree scripts")


def check_hooks_and_contracts() -> None:
    hooks_json = KIT_ROOT / ".agents" / "hooks.json"
    cfg = json.loads(hooks_json.read_text(encoding="utf-8"))
    for hook_name, spec in cfg.items():
        for key in spec:
            if key != "enabled" and key not in ALLOWED_HOOK_EVENTS:
                fail(f"hooks.json[{hook_name}]: unknown event {key!r}")

    fence = KIT_ROOT / ".agents" / "hooks" / "write-scope-fence.sh"
    loop_det = KIT_ROOT / ".agents" / "hooks" / "loop-detector.sh"
    stop_gate = KIT_ROOT / ".agents" / "hooks" / "stop-verify-gate.sh"

    # 1. PreToolUse: normal file allowed, .env denied, kgflow skill edit denied, worktree git stash denied
    res = run_hook(fence, {"toolCall": {"name": "write_to_file", "args": {"TargetFile": "/tmp/a.ts"}}, "cwd": "/tmp"})
    if res != {"decision": "allow"}:
        fail(f"Expected allow for normal file, got {res}")

    res = run_hook(fence, {"toolCall": {"name": "write_to_file", "args": {"TargetFile": "/tmp/.env.production"}}, "cwd": "/tmp"})
    if res.get("decision") != "deny" or set(res.keys()) - {"decision", "reason"}:
        fail(f"Expected strict protojson deny for .env.production, got {res}")

    with tempfile.TemporaryDirectory() as kg_repo:
        (pathlib.Path(kg_repo) / ".kgflow").mkdir()
        res = run_hook(
            fence,
            {
                "toolCall": {
                    "name": "replace_file_content",
                    "args": {"TargetFile": f"{kg_repo}/.agents/skills/foo/SKILL.md"},
                },
                "cwd": kg_repo,
            },
        )
        if res.get("decision") != "deny":
            fail(f"Expected deny for direct skill edit in .kgflow repo, got {res}")

    with tempfile.TemporaryDirectory() as wt_dir:
        (pathlib.Path(wt_dir) / ".git").write_text("gitdir: /tmp/main/.git/worktrees/wt1\n", encoding="utf-8")
        res = run_hook(
            fence,
            {
                "toolCall": {"name": "run_command", "args": {"CommandLine": "git stash", "Cwd": wt_dir}},
                "cwd": wt_dir,
            },
        )
        if res.get("decision") != "deny":
            fail(f"Expected deny for git stash inside worktree, got {res}")

    # 2. PostToolUse: loop detector fires on threshold with valid protojson {overwriteResult}
    with tempfile.TemporaryDirectory() as art_dir:
        payload = {
            "conversationId": "test-conv",
            "artifactDirectoryPath": art_dir,
            "toolCall": {"name": "replace_file_content", "args": {"TargetFile": "/tmp/churn.ts"}},
        }
        r1 = run_hook(loop_det, payload, {"LOOP_EDIT_THRESHOLD": "2"})
        r2 = run_hook(loop_det, payload, {"LOOP_EDIT_THRESHOLD": "2"})
        if r1 != {} or "overwriteResult" not in r2 or set(r2.keys()) != {"overwriteResult"}:
            fail(f"Loop detector contract mismatch: r1={r1}, r2={r2}")

    # 3. Stop hook: blocks dirty repo with [DEBUG-xxxx] tag, passes when continuationActive=true
    if shutil.which("git"):
        with tempfile.TemporaryDirectory() as git_dir:
            subprocess.run(["git", "init", "-q"], cwd=git_dir, check=True)
            subprocess.run(["git", "config", "user.email", "t@example.com"], cwd=git_dir, check=True)
            subprocess.run(["git", "config", "user.name", "Test"], cwd=git_dir, check=True)
            app = pathlib.Path(git_dir) / "app.js"
            app.write_text("export const x = 1;\n", encoding="utf-8")
            subprocess.run(["git", "add", "app.js"], cwd=git_dir, check=True)
            subprocess.run(["git", "commit", "-q", "-m", "init"], cwd=git_dir, check=True)

            app.write_text("export const x = 1;\nconsole.log('[DEBUG-1234] hit');\n", encoding="utf-8")
            blocked = run_hook(
                stop_gate,
                {"terminationReason": "NO_TOOL_CALL", "continuationActive": False, "cwd": git_dir},
            )
            if blocked.get("decision") != "continue" or set(blocked.keys()) - {"decision", "reason"}:
                fail(f"Stop gate failed to block leftover [DEBUG-] tag: {blocked}")

            bypass = run_hook(
                stop_gate,
                {"terminationReason": "NO_TOOL_CALL", "continuationActive": True, "cwd": git_dir},
            )
            if bypass != {"decision": "allow"}:
                fail(f"Stop gate must allow when continuationActive=true to prevent infinite loop: {bypass}")

    print("[ok] Validated Antigravity hooks.json and PreToolUse / PostToolUse / Stop protojson contracts")


def check_trigger_evals(descriptions: dict[str, str], eval_cfg: dict) -> None:
    skill_tokens = {
        name: tokenize(name.replace("-", " ") + " " + desc)
        for name, desc in descriptions.items()
    }

    for case in eval_cfg["trigger_cases"]:
        expected = case["expected_skill"]
        desc_lower = descriptions[expected].lower()
        for term in case["required_terms"]:
            if term.lower() not in desc_lower:
                fail(f"Skill {expected!r} description missing anchor term {term!r}")

        p_tokens = tokenize(case["prompt"])
        scores = {
            name: len(p_tokens & toks)
            for name, toks in skill_tokens.items()
        }
        ranked = sorted(scores.items(), key=lambda kv: (-kv[1], kv[0]))
        top_skill, top_score = ranked[0]
        second_score = ranked[1][1]
        if top_skill != expected or top_score <= second_score:
            fail(
                f"Trigger collision for prompt {case['prompt']!r}: "
                f"expected unique top={expected}, got ranked={ranked[:3]}"
            )

    print(f"[ok] Passed {len(eval_cfg['trigger_cases'])} golden skill-trigger separation evals")


def main() -> None:
    eval_path = KIT_ROOT / "evals" / "trigger-eval-cases.json"
    eval_cfg = json.loads(eval_path.read_text(encoding="utf-8"))
    descriptions = check_skills(eval_cfg)
    check_kilo_files()
    check_hooks_and_contracts()
    check_trigger_evals(descriptions, eval_cfg)
    print("validate-harness: ALL CHECKS PASSED")


if __name__ == "__main__":
    main()
