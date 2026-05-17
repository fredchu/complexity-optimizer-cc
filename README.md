# complexity-optimizer-cc

Claude Code port of [`codex-complexity-optimizer`](https://github.com/Kappaemme-git/codex-complexity-optimizer) by [@Kappaemme-git](https://github.com/Kappaemme-git).

Analyzes a codebase for algorithmic complexity and performance hotspots (nested loops, N+1 queries, sort-in-loop, render-derived work), then proposes safe optimizations. Defaults to report-only — files are not modified unless you explicitly ask.

## Install (symlink-from-dev pattern)

```bash
git clone https://github.com/<you>/complexity-optimizer-cc ~/dev/complexity-optimizer-cc
ln -s ~/dev/complexity-optimizer-cc ~/.claude/skills/complexity-optimizer
```

Then in Claude Code:

```
/reload-plugins
/doctor   # confirm "complexity-optimizer" appears under skills
```

## Use

```
Use complexity-optimizer to analyze this codebase and give me a report.
```

To apply a change:

```
Use complexity-optimizer to implement the lowest-risk optimization from the report and run the relevant tests.
```

## What changed from upstream

- Removed `agents/openai.yaml` (Codex-only UI metadata; Claude Code does not use it).
- `SKILL.md` description: `Codex is asked to` → `Claude Code is asked to` (one line).
- Otherwise identical: same `scripts/analyze_complexity.py` (Python stdlib, scans 12 languages), same `references/optimization-playbook.md` and `references/report-template.md`, same workflow.

## Credit

All design and implementation credit goes to upstream. This port only adapts the activation surface for Claude Code's skill loader.

## License

Inherits upstream license (MIT). See [upstream LICENSE](https://github.com/Kappaemme-git/codex-complexity-optimizer/blob/main/LICENSE).
