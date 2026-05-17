---
name: complexity-optimizer
description: Analyze a software codebase for algorithmic complexity and performance hotspots, then propose or implement safe optimizations without breaking behavior. Use when Claude Code is asked to scan many files, find inefficient loops, nested iteration, repeated scans, costly rendering/recomputation, N+1 queries, avoidable O(n^2) or O(n) operations, or reduce complexity such as O(n^2) to O(n log n) / O(n), while preserving tests, APIs, outputs, and maintainability.
---

# Complexity Optimizer

## Core Rule

Optimize only when the current behavior is understood and can be preserved. Prefer a small, proven improvement with tests over a broad rewrite with unclear correctness.

## Default Behavior

When the user asks to analyze, scan, audit, review, or "give me a report" for a codebase, produce the full complexity report automatically. Do not require the user to specify report fields.

Default report contents:

- Scope analyzed and detected stack/test commands.
- Top findings ranked by likely impact.
- File and line for each finding.
- Current pattern and why it may be costly.
- Estimated current complexity.
- Recommended change.
- Estimated complexity after the change.
- Risk level.
- Tests, benchmarks, or manual checks needed.
- Clear statement that no files were modified, unless the user explicitly requested implementation.

Only edit files when the user asks to implement, fix, optimize, apply, change, refactor, or otherwise clearly requests code modification. If the user only asks for analysis or a report, do not modify files.

## Workflow

1. Establish the baseline:
   - Identify the language, framework, test command, build command, and performance-sensitive paths.
   - Inspect existing tests before touching code.
   - Run `scripts/analyze_complexity.py <repo>` for a first-pass hotspot list when scanning a repository.

2. Rank opportunities:
   - Prioritize code on hot paths, large input paths, rendering loops, database/API loops, and shared utilities.
   - Separate algorithmic complexity from constant-factor cleanup.
   - Do not patch every warning. Treat scanner output as leads, not proof.
   - For report-only requests, inspect enough surrounding code to estimate current and proposed complexity; do not stop at raw scanner output.

3. Prove behavior:
   - Locate or add focused tests for the function/component being changed.
   - Capture edge cases: empty input, duplicates, ordering stability, null/missing values, errors, permissions, pagination, time zones, and mutation side effects.
   - If tests are absent and behavior is ambiguous, make the smallest refactor or ask for expected behavior before changing semantics.

4. Optimize conservatively:
   - Replace repeated linear lookup with maps/sets when key equality is stable.
   - Replace nested scans with indexing, grouping, two-pointer scans, sweep-line logic, binary search, memoization, batching, or precomputation only when the data shape supports it.
   - In UI code, reduce unnecessary renders with stable props, memoized derived data, virtualization, debounced work, and moving expensive work out of render paths.
   - In data access code, remove N+1 behavior with bulk fetches, joins, preloading, caching, or batching while preserving authorization and filtering.

5. Verify:
   - Run relevant tests and type/lint/build commands.
   - Add a micro-benchmark or measurement when the complexity improvement is non-obvious or performance-critical.
   - Report the original complexity, new complexity, changed files, tests run, and any residual risk.

## First-Pass Scanner

Use the bundled scanner from the skill directory:

```bash
python3 scripts/analyze_complexity.py /path/to/repo --format markdown
python3 scripts/analyze_complexity.py /path/to/repo --format json
```

The scanner flags common patterns in Python, JavaScript, TypeScript, JSX/TSX, Java, Go, C, C++, C#, Ruby, PHP, and Swift files. It intentionally favors readable leads over perfect static analysis.

If the scanner reports nothing, still inspect known hot paths manually. Rendering churn, database query patterns, and framework lifecycle issues often require repository-specific context.

## Codex dispatch (large codebases)

For large codebases where you want the whole scanner-plus-context-reading-plus-report-synthesis flow done by Codex (saves orchestrator tokens), use:

```bash
scripts/run_via_codex.sh /path/to/target/repo
scripts/run_via_codex.sh /path/to/target/repo --max-findings 50
```

The wrapper builds a `reviewer`-mode task packet, dispatches via the local `codex-dispatch` skill, and the report lands at `<target>/.codex-dispatch/runs/<id>/result.md`. The target repo is never written to (read-only contract).

When to use the wrapper vs running the scanner directly:

- **Direct scanner** — small codebase, you want raw JSON/markdown findings to inspect yourself, or you only need a hotspot list.
- **Codex dispatch** — large codebase, many findings, you want a curated report with file context already inlined.

Requires `codex-dispatch` skill installed. Override the dispatch script path with `CODEX_DISPATCH_SCRIPT` or `CLAUDE_SKILLS_DIR` env vars if your install differs from `$HOME/.claude/skills/codex-dispatch/`.

## Optimization Safety Checklist

Before editing:

- Confirm the data sizes are large enough for complexity to matter.
- Confirm the optimization preserves output ordering where callers may rely on it.
- Confirm object identity, mutability, and reference sharing are not part of the public behavior.
- Confirm caches have a valid invalidation strategy.
- Confirm deduplication does not collapse distinct records that share a display label.
- Confirm database batching preserves tenant, permission, soft-delete, pagination, and sorting constraints.

After editing:

- Run the narrow test first, then the broadest relevant test/build command.
- Compare before/after benchmark numbers when a benchmark exists or was added.
- Keep the patch localized. Avoid formatting churn in unrelated files.

## Cross-reference: deepening + optimization together

If a flagged hotspot lives inside a module whose interface is nearly as complex as its implementation (the "shallow module" pattern), do NOT fix it in isolation. Surface the candidate as a deepening opportunity first — the right fix is often "merge the shallow modules into a deeper one and apply the optimization at the new interface."

When this applies:

- Hotspot is in a module that exists only to pass data through (deletion test: would removing it concentrate complexity at N callers, or just move it?).
- Multiple thin modules share the same data shape and call each other in a chain.
- Tests for the module exist only because the module exists, not because the behavior is meaningfully testable through that interface.

When it does NOT apply:

- Hotspot is inside a single function with a small, clear interface — just fix it.
- Hotspot is in third-party code or a generated file — skip the deepening question.

If applicable, suggest the user invoke `improve-codebase-architecture` BEFORE accepting any patch from this skill.

## References

- Read `references/optimization-playbook.md` for common O(n^2) to O(n log n) / O(n) transformations and framework-specific patterns.
- Read `references/report-template.md` when preparing the final analysis or audit output.
