---
title: The 2.0 default changes (load_path under --test-command, Action globs, since_paired_tests) and mutant id format 3 - Plan
type: feat
date: 2026-11-29
issues: [581, 406, 553, 508]
pull_requests: []
artifact_contract: ce-unified-plan/v1
product_contract_source: ce-plan-bootstrap
execution: code
---

# The 2.0 default changes (load_path under --test-command, Action globs, since_paired_tests) and mutant id format 3 - Plan

Planned by: Fable 5.2, effort high, 2026-11-29

Suggested model and effort for the build: 20-E1 (#581, #406, #553) on Opus 5.5, `medium`. 20-E2 (#508) on Opus 5.5, `high`.
20-E1 is three small changes, and this plan gives each text and each test.
20-E2 changes every mutant id. A wrong id matches another mutant with no error, and ids are a public contract. That is the "risky code" case for `high`.

**Verdict: go for all four issues, as two pull requests. 20-E2 waits for 20-D1 (#244).**

## Goal Capsule

- **Group:** 20-E "Changed defaults" of the mutineer 2.0 run. Two pull requests, built one after the other: 20-E1, then 20-E2.
- **Objective of 20-E1:** three defaults change. A `load_path` entry that `--test-command` cannot use exits 2 (#581). The Action passes a glob in `test` and `extra-args` to the CLI, so `**` matches every directory level (#406). A `--since` run with no gate runs only the tests paired with the changed sources (#553).
- **Objective of 20-E2:** a declined candidate keeps its occurrence number, so a change to a decline rule does not move the id of another mutant (#508). Ids move to format 3, and no format 3 id equals a 1.x id.
- **Means:** five commits. U1 (#581), U2 (#406) and U3 (#553) in 20-E1. U4 (#508) and U5 (the Fizzy record) in 20-E2. Three trial patches are in the run folder: `plans/20-E-trial-508.patch`, `plans/20-E-trial-553.patch`, `plans/20-E-trial-406.patch`. Each is a tested start, not the final text.
- **Authority:** this plan, then `AGENTS.md`, then the issue text. Where this plan differs from an issue, this plan wins (see "Corrections to the issues").
- **Depends on, 20-E1:** `main` merged forward into `integration/v2.0` (merge rule 5). U1 changes code of #586, and U3 changes code of #601. Both are on `main` only today. Check: `git grep -n "skips these load_path entries" origin/integration/v2.0 -- lib` and `git grep -n "tests_narrowed" origin/integration/v2.0 -- lib/mutineer/reporter.rb` each print a line. If one prints nothing, do the sync first. Default order: after 20-D1, which creates the "Upgrade from 1.x" list of the CHANGELOG. If 20-D1 is not merged when 20-E1 builds, the builder creates that list as 20-D1 U6, step 2 describes it, with the three items of this plan.
- **Depends on, 20-E2:** 20-D1 (#244) merged, and 20-E1 merged. 20-D1 U4 removes the code that matches old ids in a run and writes the old-id warning. U4 here uses both. If 20-D1 is not merged, do not build 20-E2. Set it to `waiting`.
- **Order with other groups:** after 20-D (worklist order). Before 20-J: U4 changes one condition in `Baseline.load` and nothing in `Baseline#diff`, so 20-J starts from the tree that holds it. Before 20-H1: a new operator or subject kind passes `candidates:` (U4, step 3).
- **Drop rule:** each of U1, U2 and U3 can leave 20-E1 alone. They share no code. 20-E2 ships whole or not at all.
- **Who ships:** the builder opens each pull request against `integration/v2.0` as a draft and marks it ready after the pre-PR gate. The orchestrator merges it (squash, title `feat!:`). No agent merges into `main`, tags, or releases.
- **Labels, 20-E1:** `enhancement`, `github_actions`, `v2.0`, `breaking change`, `priority: low`, `risk: medium`. **20-E2:** `enhancement`, `v2.0`, `breaking change`, `priority: low`, `risk: medium`. All exist. Issue #508 has `backlog` and no `breaking change`: the builder adds `breaking change` and removes `backlog` (it already has `v2.0`).
- **Size:** 20-E1 is small: about 45 lines in `lib/`, 10 lines of Bash, about 200 lines of tests, and doc rows. 20-E2 is medium: about 110 changed lines in `lib/` (the trial patch is +108 and -76 in 14 files), about 250 lines of tests, and doc rows.

---

## Product Contract

### Summary

After 20-E1:

| Case | 1.x | 2.0 |
|---|---|---|
| `--test-command` with a `load_path` entry that is not a directory, cannot be resolved, or has `:` in its path | Warning, the entry is skipped, the run goes on | Exit 2, before any test runs. Also under `--dry-run`. |
| Action input `test: test/**/*_test.rb` | Bash expands it. `**` matches one directory level. | The CLI expands it. `**` matches every level. The same for a `--test` value in `extra-args`. Each other word of `extra-args` reaches the CLI as typed, and nothing expands it. |
| Action input `test: test/*` (a pattern that matches a directory) | Bash passes the directory, and the CLI runs every test in it | The CLI's glob keeps files only, so the tests in that directory do not run. Pass the directory. |
| `--since` run, tests paired by Mutineer, no `--threshold`, no `--baseline` | Every paired test runs | Only the tests paired with the changed sources run. `--no-since-paired-tests` runs every test. |
| `--since` run with `--threshold` or `--baseline` | Every paired test runs | The same. `--since-paired-tests` narrows a `--threshold` run, as in 1.x. |
| A narrowed run and the coverage cache | The narrowed map replaces the full-run map | The narrowed map is in `<cache_dir>/since/`. The full-run map stays. |

After 20-E2:

| Case | 1.x | 2.0 |
|---|---|---|
| An operator starts or stops declining a swap | Later swaps of the same name in that method change id | No other id changes |
| `summary.id_format` | `2` | `3` |
| A 1.x id in `ignore:` | Matches | Matches nothing. One warning for each entry names `mutineer migrate`. |
| `mutineer migrate` | Rewrites ids older than 1.3.0 | Rewrites each 1.x id (format 2) to the format 3 id of the mutant that the id names on the last 1.x release |
| A 1.x report as `--baseline` | Read | Exit 2 before the run, with the text "Generate a new baseline" |

### Probes run for this plan

All probes ran on 2026-11-29. P1 to P6 used a scratch worktree of `origin/integration/v2.0` at `1bec6cdb`. P7 to P10 used a plain export of `origin/main` at `f998b2b3`, because that code is not on the integration branch yet. No file in the repository changed.

- **P1. #508 reproduced.** The file `lib/shop.rb` holds `class Shop`, `def pick(xs, ys)`, `xs.first` on line 3 (value discarded), `ys.first` on line 4 (returned), and two `end` lines. The run folder is the parent of `lib`, and the one operator is `collection_method`. With an operator that declines nothing (the rule before #460), the ids are `3e6f2df2f256` (line 3) and `2307b652dcd6` (line 4). With the operator of today, line 3 is declined and line 4 gets `3e6f2df2f256`. A saved `ignore: [3e6f2df2f256]` then ignores the line 4 mutant. `CLI.unmatched_ignore_ids` returns `[]`, so no warning prints.
- **P2. The fix of U4, by hand.** With `plans/20-E-trial-508.patch`: line 4 has the id `a7d42844c460` under both operators. The saved id of line 3 ignores nothing and is in `CLI.unmatched_ignore_ids`.
- **P3. The suite on the trial.** `bundle exec rake test`: 2581 runs, 28 not green, all in `test/cli_test.rb` (14), `test/equivalent_mutant_test.rb` (8), `test/migrate_test.rb` (3), `test/mutant_id_test.rb` (2) and `test/daemon_backend_contract_test.rb` (1). Each one pins the id formula of 1.x or the old-id match that 20-D1 removes. All 252 operator tests pass with no edit, so no `declined` count moved.
- **P4. How many ids the new numbering alone moves.** With all 22 operators: 24 of 31,117 mutants in Mutineer's own `lib/` (0.08%, in 16 methods), 0 of 11,663 in Fizzy's `app` and `lib`, 0 of 150 in the fixture app. See Decision D2.
- **P5. #406 reproduced.** In a folder with `test/top_test.rb`, `test/a/one_test.rb` and `test/a/b/two_test.rb`, the Action's loop `for t in $TESTS` with `TESTS="test/**/*_test.rb"` gives 1 file of 3 (bash 5.3 and bash 3.2, the macOS system shell). `SOURCES="lib/**/*.rb"` gives 1 source of 2. Ruby's `Dir.glob` gives all 3.
- **P6. The change of U2, by hand.** With `plans/20-E-trial-406.patch`: the stub CLI gets `--test test/**/*_test.rb` and `--test spec/**/*_spec.rb` as typed. `SOURCES='lib/*.rb'` still expands. The harness prints 122 OK lines (118 before) and no FAIL. `set -f` works on bash 3.2.
- **P7. #581 today.** `--test-command` with `-I no/such/dir`, with `-I lib/alpha.rb` (a file), with `-I a:b` (a directory) and with `-I '~nosuchuser581/lib'`: each exits 0 with the warning, also under `--dry-run`. In-process: the first two exit 2 with `mutineer: not a directory: ...`, the last exits 2 with `mutineer: user nosuchuser581 doesn't exist`, and `-I a:b` exits 0, which is right there.
- **P8. The rate of lost kills (#553, step 1).** Fizzy at the commit of `rake fizzy:sample`, the 8 sample files, `mutineer run app --since <ref> --daemon --jobs 4`. Each ref makes the chosen files read as fully changed.

  | Run | Test files | Killed | Survived | `no_coverage` | Seconds |
  |---|---|---|---|---|---|
  | Every test (`--no-since-paired-tests`), 8 files changed | 218 | 44 | 16 | 3 | 1304 cold, 365 with a warm cache |
  | Narrowed, 8 files changed | 8 | 41 | 16 | 6 | 51 |
  | Narrowed, 1 file changed (8 runs, summed) | 1 each | 40 | 17 | 6 | 17 to 30 each |

  With one changed file, 4 of 44 kills are lost (9.1%). Three become `no_coverage` (`User::Role#can_change?`, line 18) and one becomes `survived` (`Account::JoinCode#active?`, line 20). With 8 changed files, 3 of 44 are lost (6.8%). No survivor of the full run became `no_coverage` (0 of 16). The first full run had 4 timeouts on a loaded machine. The second had none, and the table uses it.
- **P9. The two limits of #552 that the default makes common.** A fixture of two sources and two tests, where only `beta_test` covers the changed line of `lib/alpha.rb`. (a) The narrowed run prints "Mutation score: N/A (no covered mutants)". The full run kills the mutant. (b) Sequence full, full, narrowed, full on `main`: the second full run captures 0 tests, the narrowed run captures 1, and the next full run captures both tests again. The narrowed run replaced the map (#552 item 5).
- **P10. The change of U3, by hand.** With `plans/20-E-trial-553.patch`: no flag narrows. `--threshold 50` keeps every test and prints nothing. `--threshold 50 --since-paired-tests` narrows. `--no-since-paired-tests` keeps every test. `--baseline` keeps every test, and prints the "has no effect" line only when the flag is written. `--test` and `--test-command` print no "has no effect" line. Sequence full, full, narrowed, full, narrowed, full: captures 2, 0, 1, 0, 0, 0. The same with `--cache-dir cachex`, a folder that git does not ignore. Before the rule of R12 was in the trial, that last sequence gave 2, 0, 1, 2, 1, 2: each map took the other's file for a project change, in both directions. The trial also loads `lib/mutineer/coverage_map.rb` alone, as the daemon does, and finds the folder name there.
- **P11. The sync that 20-E1 needs.** A trial `git merge origin/main` on `1bec6cdb` stops with conflicts in `CHANGELOG.md`, `STABILITY.md`, `docs/json-schema.md`, `lib/mutineer/reporter.rb`, `test/baseline_test.rb` and `test/json_reporter_test.rb`. The sync is not part of this group.

Not run: no probe ran on a tree that holds 20-D1, because it is not built. U4 names each function of 20-D1 it relies on, and the builder checks them first (A1).

### Requirements

**`load_path` under `--test-command` (U1)**

- R1. Under `--test-command`, `CLI.validate_paths!` exits 2 when `ExternalBackend.split_load_dirs` returns a skipped entry. The line is: `mutineer: --test-command cannot use these load_path entries: <entries joined by ", "> (<origin>). Each must be a directory with no ":" in its path: fix a mistyped path, and pass -I inside the test command for a path RUBYLIB cannot hold.` The separator in the text is `File::PATH_SEPARATOR`. An entry is printed as `ExternalBackend.split_load_dirs` returns it: the absolute path when it resolves, and the text as typed when it does not (`~nosuchuser/lib`).
- R2. The exit comes before the smoke check, so the test command never runs. It also applies to `--dry-run`.
- R3. In-process and `--daemon` runs do not change. A directory with the separator in its path is valid there.
- R4. No text in `lib/` says "Mutineer 2.0 exits 2".

**Action globs (U2)**

- R5. The `Run mutineer` step of `action.yml` runs with pathname expansion off (`set -f`). A word of the `test` input and a word of `extra-args` reach the CLI as typed.
- R6. Pathname expansion is on only for the loop over `$SOURCES`. The CLI takes no glob for a source, so bash still expands one there.
- R7. No Bash in the step tests for glob characters or reads a gem version for this change ("Shell passes values, never parses them").

**`since_paired_tests` (U3)**

- R8. `Config#since_paired_tests` has three values: `nil` (not set), `true`, `false`. `Config#initialize` no longer changes `nil` to `false`.
- R9. `JobPlan.since_paired_tests?(config)` is the one rule: a written value wins. For `nil` the answer is true when `config.threshold` is not above 0.
- R10. `JobPlan.since_tests` uses R9. Every other rule of today stays: no `--since`, a reused `--coverage-from`, `--baseline`, no pairing rows, no jobs, and a live source with no row each keep the full list.
- R11. A narrowed config copy has `cache_dir` set to `File.join(config.cache_dir, CoverageMap::SINCE_DIR)`. The constant is `"since"`. It is in `CoverageMap`, because the daemon loads `coverage_map.rb` with no `JobPlan`. The caller's config does not change.
- R12. Each coverage map counts the other map's `coverage.json` and `coverage.json.tmp` as Mutineer's own files (`WorkTreeCheck#own_rels`), so a save of one map does not make the other capture every test.
- R13. The stderr line of a narrowed run ends with `--no-since-paired-tests runs every test.` When `config.threshold` is above 0, it has the sentence about a `--threshold` gate. When it is not, it has the sentence `A run with --threshold or --baseline runs every test, so its score can differ.`
- R14. The "has no effect" line prints only for a written `true`. This needs no code change: `CLI.warn_unused_since_paired_tests` already returns for a value that is not truthy.
- R15. The Action's step summary has one line for a report with `summary.tests_narrowed` equal to `true`. The human report has one line under the score for a narrowed run, also when the score is N/A.
- R16. `summary.tests_narrowed` does not change its meaning.

**Mutant ids (U4, U5)**

- R17. `Mutators::Base#decline` takes the mutation the candidate would be. `Mutators::Base#candidates` returns every candidate of the last `mutations_for` call in visit order: the returned mutations and the declined ones. `mutations_for` returns the same list as today. `declined` returns the same count as today. `drop_dangling_heredocs` gets the name `decline_dangling_heredocs`, because it no longer removes a mutation.
- R18. `MutantId.with_occurrences(mutations, source, candidates: mutations)` numbers over `candidates` and yields only for `mutations`. `for_subject` takes the same keyword. It raises `ArgumentError` when a mutation is not among its candidates.
- R19. `MutantId::FORMAT` is `3`. `MutantId.for` hashes it as the first part. `Reporter` writes it as `summary.id_format` in the report and in the dry-run document.
- R20. `MutantId.legacy_for` is the 1.x formula: the parts of `for` without `FORMAT`, numbered over the mutations only. The formula of ids older than 1.3.0 is gone.
- R21. `JobPlan.collect_jobs` passes the candidates of every operator to `MutantId.for_subject`. `id_map` and `dropped_id_map` map each current id to its 1.x id.
- R22. For every method of a real corpus and every operator: the id of each mutation is the same when every candidate is live and when its declined candidates are declined.
- R23. A 1.x id in `ignore:` matches no mutant. One stderr line names every such id of the run and `mutineer migrate`, however many there are. `mutineer migrate` rewrites each one to the current id of the mutant that the id names on the last 1.x release.
- R24. `Baseline.load` raises `ConfigError` unless `summary.id_format` equals `MutantId::FORMAT`. The CLI maps it to exit 2 before the run (`CLI.preflight_baseline!`).
- R25. `rake fizzy:sample` passes on the head of 20-E2 with the counts of before, `id_format` 3 and 16 new survivor ids for the same 16 mutants.
- R26. The score, the statuses and every exit code of a run with no `ignore:` and no `--baseline` are the same as before.

**All units**

- R27. Each contract copy changes in the commit that makes it false. `STABILITY.md` gets one item for each break, with the line "Built on `integration/v2.0`."
- R28. `lib/mutineer/version.rb` does not change.

### Acceptance Examples

- AE1. **Covers R1, R2.** A project with `load_path: [no/such/dir, support]` in `.mutineer.yml`. `mutineer run calculator.rb --test calculator_strong_test.rb --test-command "ruby %{files}"` exits 2. Stderr holds the line of R1 with the absolute path and `(load_path in .mutineer.yml)`. The log that the test helper writes for each command run is empty.
- AE2. **Covers R1, R3.** `-I a:b`, where `a:b` is a directory. With `--test-command` the run exits 2 and names `(--load-path)`. Without it, the run exits 0 and prints no such line.
- AE3. **Covers R5.** The harness runs the step with `TESTS='test/**/*_test.rb test/a'` and `EXTRA_ARGS='--test spec/**/*_spec.rb'`, in a tree that has matching files at three levels. The stub CLI gets `--test test/**/*_test.rb --test test/a` and `--test spec/**/*_spec.rb`.
- AE4. **Covers R6.** `SOURCES='lib/*.rb'` with `lib/one.rb` and `lib/two.rb`: the stub CLI gets `lib/one.rb lib/two.rb`.
- AE5. **Covers R8 to R10.** Two sources, two tests, one changed line in the first source. `--since HEAD`: 1 of 2 test files runs. `--since HEAD --threshold 50`: both run, and stderr has no narrowing line. `--since HEAD --threshold 50 --since-paired-tests`: 1 runs. `--since HEAD --no-since-paired-tests`: both run.
- AE6. **Covers R11, R12.** The run sequence of P10, with the default cache folder and with `--cache-dir cachex`: the full run after a narrowed run captures no test, and `cachex/coverage.json` and `cachex/since/coverage.json` both exist.
- AE7. **Covers R17 to R21.** The method of P1. The id of the line 4 swap is the same with `CollectionMethod` and with a subclass whose `equivalent_swap?` returns false. An `ignore:` entry with the id that the subclass gives line 3 ignores nothing, and `CLI.unmatched_ignore_ids` returns it.
- AE8. **Covers R23.** A config whose `ignore:` holds the 1.x id of a mutant. `mutineer run` prints the old-id warning for it and runs the mutant. `mutineer migrate` prints `<1.x id> -> <current id>` and writes the file. A second `mutineer run` ignores the mutant and prints no warning.
- AE9. **Covers R24.** `--baseline` with a report whose `summary.id_format` is `2` exits 2 and runs no test. The same report with `3` is read. With `baseline: old.json` in `.mutineer.yml` and that key taken out for one run, `mutineer run ... --format json --output new.json` exits 0 and writes the new report.
- AE10. **Covers R23.** The file of P1 with `ignore: [3e6f2df2f256]`. `mutineer migrate --dry-run` prints `3e6f2df2f256 -> <current id of the line 4 swap>`: the mutant that this id names on the last 1.x release, not the line 3 swap it named before #460.
- AE11. **Covers R5.** A tree with `test/top_test.rb`, `test/a/one_test.rb` and `test/a/b/two_test.rb`. The real CLI with `--test 'test/*'` selects 1 test file. With `--test test/a --test test/top_test.rb`, which is what bash passed in 1.x, it selects 3. The stderr count line shows each number.
- AE12. **Covers R23.** A config with 30 ignore entries that are 1.x ids of mutants of the run. Stderr holds one old-id line, and it lists the 30 ids.

### Scope Boundaries

Considered and not built:

- **A glob for a source in the CLI.** Then the Action could pass every input as typed. It is a new CLI feature with its own cases (a glob that matches test files, #554). Limit L5.
- **A gem floor in the Action for a glob.** It needs Bash that tests for glob characters, which the "Shell passes values" rule forbids. An older gem rejects the pattern itself with `mutineer: no such file: <pattern>`.
- **`since_paired_tests` for a `--test-command` run** (#552 item 1) and for an explicit `--test` list (item 2). Both stay as they are.
- **A mark for a narrowed run in the human and HTML reports** (#552 item 4). The stderr line, the JSON key and the new step summary line say it.
- **A narrowed run that reads the full-run map.** It would save the capture of the kept tests. It needs a change to the cache key. The narrowed run captures its few tests once, into its own folder.
- **Reading a 1.x baseline through the 1.x id of each mutant.** See Decision D3.
- **Support for ids older than 1.3.0 in the 2.0 `migrate`.** See Decision D5.
- **Removing `Migrate::Outcome#split` and its warning.** A 1.x id maps to one mutant, so `mutineer migrate` cannot reach that path after U4. The code stays, the docs stop naming the case, and limit L4 tracks the removal.
- **A check of the report's id format in `mutineer triage`.** Limit L2.
- **Numbering by source position.** U4 keeps the visit order, so the 1.x id of each mutant is still computable for `migrate`.

### Corrections to the issues

| Issue text | This plan | Why |
|---|---|---|
| #553: "If the share is low, flip the default." | The share is 9.1% for one changed file (P8). The default is on only for a run with no `--threshold` and no `--baseline`. | A gate must not get weaker without a written choice. See D6. |
| #553: "Close the limits in #552 that the default would make common first." | U3 closes item 5 (the cache), adds the step summary line for item 4, and gives item 8 its first measurement. Items 1, 2, 6 and 7 stay open in #552. | P9 shows items 3 and 5 on a small fixture. |
| Run decision D7 (`DECISIONS.md`): "#553 makes it the default in 2.0." | The decision stands, with one limit: a `--threshold` run keeps every test unless the key is written, as a `--baseline` run already does. | New evidence, P8. See D6 of this plan. |
| #581: "Move the planned break from '2.0 changes' to the 2.0 release notes." | The item stays in the list and gets "Built on `integration/v2.0`." The upgrade step goes in the "Upgrade from 1.x" list of the CHANGELOG. | That is the form 20-D1 U6 sets for every break. |
| #406: "pass those patterns through for mutineer 1.9.0 or later." | The Action passes them for every gem. | A version test in Bash copies a CLI rule (R7). A gem older than 1.9.0 exits 2 with `no such file`. |
| #508: "count declined candidates when numbering, or document the exception and warn." | Count them, and also put the format number in the hash. | Counting alone moves 0.08% of ids, and an old entry can then match another mutant with no warning (D2). |
| #508 has the labels `backlog` and no `breaking change`. | The builder sets `breaking change` and removes `backlog`. | Decision D6 of the run (2026-11-23) puts it in 2.0, and it changes every id. |

---

## Planning Contract

### Key Technical Decisions

- **KTD1. Two pull requests.** 20-E1 holds the three default changes. 20-E2 holds #508. See D1.
- **KTD2. #581 changes one branch.** `CLI.validate_paths!` already finds the skipped entries. The `warn` becomes a usage error. `ExternalBackend.split_load_dirs` and `Runner` do not change: a library caller that skips the CLI still gets the usable directories (limit L6).
- **KTD3. #406 is `set -f` for the whole step, with one window.** The step has six unquoted expansions of `$TESTS` and `$EXTRA_ARGS` and one of `$SOURCES`. One switch at the top covers a later seventh. Nothing else in the step needs pathname expansion (checked: the 531 lines have no other glob).
- **KTD4. #553 keeps `nil` for "not set".** `explicit?` is false for a library caller that passes `since_paired_tests: true` to `Config.new`, so a rule on `explicit?` would ignore that caller. A `nil` value needs no such test, and `CLI.warn_unused_since_paired_tests` then stays silent for the default with no edit.
- **KTD5. The narrowed map gets its own folder through `cache_dir`.** `cache_dir` has one use in `lib/`: the folder of the coverage map (`Runner.execute` twice, `DaemonBackend` to `DaemonServer#build_coverage_map`). The CLI keeps the caller's config, so `mutineer config cache_dir` and the output folder rule do not change. A file name beside `coverage.json` would need a new `Config` field and five call sites. The folder name is the constant `CoverageMap::SINCE_DIR`: `DaemonServer` loads `coverage_map.rb` and never loads `JobPlan`, so a constant in `JobPlan` raises `NameError` in the daemon.
- **KTD6. A declined candidate is a real `Mutation`.** Each decline site builds the mutation it would emit and passes it to `decline`. So the candidate has the exact operator and token of the mutant it would be, and it takes exactly that occurrence number. `Base#mutations_for` keeps the declined ones in the visit order and filters them from its return value. `drop_dangling_heredocs` marks its mutations as declined in place.
- **KTD7. The format number is hashed.** `MutantId.for` puts `FORMAT` first in the hashed parts. Then every 2.0 id differs from every 1.x id, so an old entry is found by its 1.x id and never matches a mutant in a run. `mutineer migrate` maps it to the mutant that the id names on the last 1.x release. That is not the mutant it was saved for when an earlier 1.x release moved it (#460, #506, #550): limit L9. The cost: each user runs `mutineer migrate` one time.
- **KTD8. One old format in 2.0.** `MutantId.legacy_for` becomes the 1.x formula. The plumbing of 20-D1 (`id_map`, `dropped_id_map`, `Migrate.id_maps`, the old-id warning) needs no new shape. The formula of ids older than 1.3.0 is deleted.
- **KTD9. A baseline of another id format is refused.** One condition in `Baseline.load`. `Baseline#diff` does not change, so 20-J has no conflict.

### Decisions for David

The run takes each recommendation. David can change any of them before `integration/v2.0` goes to `main`.

| # | Choice | Recommendation | Other option | Why |
|---|---|---|---|---|
| D1 | One pull request or several. | Two: 20-E1 (#581, #406, #553), then 20-E2 (#508). | One pull request with four commits. | #508 is the only item with id risk and the only one that needs 20-D1. The three small changes must not wait for it. |
| D2 | #508: which ids change. | Every id (the format number is in the hash). | Change only the ids that the new numbering moves: 0.08% in Mutineer's `lib/`, 0% in Fizzy (P4). | With the other option, a saved entry for a moved id can match a different mutant in a run with no warning, one last time, and nothing can tell a 1.x entry from a 2.0 entry then. With the recommendation, no run matches an old entry, and only `migrate` reads one. |
| D3 | #508: a 1.x report as `--baseline`. | Exit 2, with "Generate a new baseline". | Read it through the 1.x id of each mutant. The map is one to one. About 12 lines in `Baseline#diff` and `CLI.execute`, after 20-J. | `STABILITY.md` already tells users to make a new baseline. 20-D2 changes some verdicts of a Rails run, so a 1.x baseline is a weak reference anyway. The other option makes the upgrade pull request green with no baseline step. It is the friendlier choice if David wants it. |
| D4 | #508: a 1.x id in `ignore:`. | It matches nothing. The warning of 20-D1 names `mutineer migrate`. | Keep it working through the 1.x id, with a warning. | Decision D1 of the 20-D plan (part 20-D1) set this rule for old ids, and David wrote on #508 that users save their ignores one time. |
| D5 | #508: ids older than 1.3.0. | The 2.0 `migrate` does not know them. The upgrade list says: run `mutineer migrate` on the last 1.x release first. | Keep both old formulas, so one `migrate` on 2.0 rewrites every id. About 15 more lines and a list as the value of `id_map`. | Those ids were written for a few weeks of 2026-10, and 1.3 to 1.11 warn about each one on every run. |
| D6 | #553: when the default narrows. | A `--since` run with no `--threshold` and no `--baseline`. A written `since_paired_tests: true` also narrows a `--threshold` run, as in 1.x. | (a) Every `--since` run, as the 1.x setting does. (b) No change of the default ("go without #553"). | P8: 9.1% of kills are lost for one changed file. With (a), a pull request gate gets weaker with no edit by the user. With the recommendation, a gate is as strong as in 1.x, and an ungated run on Fizzy takes 17 to 51 seconds where the full list takes 365 with a warm cache. |
| D7 | #553: the cache of a narrowed run. | Its own folder, `<cache_dir>/since/`. | Leave #552 item 5 open. | P9: one narrowed run costs the next full run its whole map, 20 minutes on Fizzy. The default would do that to every user. |
| D8 | #553: where a narrowed run is marked. | Stderr, `summary.tests_narrowed`, one new line in the Action step summary, and one new line in the human report. | Also the HTML report. | The Action adds `--since` itself, so its summary is where the default shows. P9 shows a human report that ends with "N/A" and no reason. The HTML report stays in #552. |
| D9 | #406: a glob in the `sources` input. | Bash still expands it. Limit L5. | Add a source glob to the CLI now and pass every input as typed. | `sources` is documented as files and directories. A source glob in the CLI is a feature with its own cases. |
| D10 | #406: a gem older than 1.9.0 with a glob. | No check in the Action. The CLI exits 2 with `no such file`. The docs say so. | A version check in the Action. | The check needs Bash that looks for glob characters. `extra-args` can hold a `*` that is not a path. |
| D11 | #581: an entry that cannot be resolved, such as `~nosuchuser/lib`. | Exit 2 with the same line, and the entry as typed. | Keep the warning for this one case. | The in-process run already exits 2 for it (P7). |
| D12 | #508: an entry that a 1.x release had already moved to another mutant. | `migrate` keeps the match of the last 1.x release. The upgrade list tells the user to check each rewritten entry with `mutineer run --dry-run`. Limit L9. | `CLI.migrate` prints the file, the line and the operator of the new mutant on each `old -> new` line. About 10 lines. | The wrong match is from 1.x, and its CHANGELOG entries named it. 2.0 adds no new wrong match. The other option makes the check easy, and it can go in later with no break. |
| D13 | #406: a `test` pattern that matches a directory (`test/*`). | Keep the CLI rule: a `--test` glob keeps files only. The docs and the upgrade list say that such a pattern selects fewer files in 2.0. Limit L11. | `Pairing` reads a directory that a `--test` glob matches as a directory value, which keeps the 1.x selection. | `docs/cli.md` states the files-only rule for `--test`, and a CLI user already has it. The stderr count shows the number. |
| D14 | #508: how a user with `baseline:` in `.mutineer.yml` makes the new baseline. | Take the key out for that run. The message and the upgrade list say so. | A `--no-baseline` flag, as `--no-since` exists for `since:`. | `docs/ci.md` already tells users to leave `baseline:` unset when they refresh the baseline. A flag is a new feature. |

### Assumptions

- A1. 20-D1 is built as `plans/20-D-plan.md` says: `JobPlan.collect_jobs` passes one id to `suppressed?`, `CLI.warn_unmatched_ignores(ids, old_ids)` prints the old-id warning, `Baseline.load` raises when `summary.id_format` is missing, and `id_map` and `dropped_id_map` stay in the extras. The builder of 20-E2 checks each name first. If one differs, the builder keeps the rule of this plan and adapts the place.
- A2. The sync of `main` keeps `schema_version` `2.0` and keeps `summary.tests_narrowed`.
- A3. No operator class outside `Mutators::Base` is passed to `JobPlan.collect_jobs`. It already calls `declined` on each one.
- A4. The `rubygems` and release settings are not part of this group.

### Places that compare reports or expect fixed text

| Place | Effect | Unit |
|---|---|---|
| `test/runner_external_test.rb` | Pins the warning text of #535. | U1 |
| `test/fixtures/action_harness.sh`, `test/action_harness_test.rb` | A new scenario, and one more `caseNN: exit=N` row in the Ruby test. | U2, U3 |
| `test/since_test_scope_test.rb` | A table of the narrowing rule, and two tests of the cache. | U3 |
| `test/docs_contract_test.rb`, `rake docs:check` | The usage text of `--since-paired-tests` and the Action descriptions are contract copies. Run `bundle exec rake docs:generate` after each text change. | U1, U2, U3 |
| `rake/fizzy_sample.json` | Pins `id_format` 2 and 16 survivor ids. | U5 |
| Tests that pin a computed id or the 1.x formula (the 28 of P3) | Convert each one. Do not delete a test because it fails. | U4 |
| `test/v2_contract_guard_test.rb` (20-D1) | Not changed. U1 has its own assertion for R4. | U1 |

---

## Implementation Units

# 20-E1: the three default changes

Branch: `feat/553-changed-defaults`. Title: `feat!: load_path errors under --test-command, Action globs reach the CLI, since_paired_tests on by default (#581, #406, #553)`. Body: `Closes #581`, `Closes #406`, `Closes #553`.

### U1. A `load_path` entry that `--test-command` cannot use exits 2

- **Goal:** R1 to R4.
- **Commit:** `feat!: a load_path entry that --test-command cannot use exits 2 (#581)`.
- **Files:** `lib/mutineer/cli.rb`, `lib/mutineer/external_backend.rb` (comments), `test/runner_external_test.rb`, `docs/cli.md`, `STABILITY.md`, `CHANGELOG.md`, `.expectation-fit/decisions/cli-contract-and-exit-codes.md`.
- **Approach:**
  1. `CLI.validate_paths!`: in the `config.test_command` branch, replace the `warn` with the line of R1 as `warn "mutineer: ..."`, then `exit 2`. Keep `config.origin(:extra_load_paths)` and `File::PATH_SEPARATOR`. Remove the last sentence, "Mutineer 2.0 exits 2 here." Update the method comment: an entry that fails either check exits 2 under `--test-command` (#581).
  2. `ExternalBackend.split_load_dirs` and `usable_load_dirs`: change only the comments. They say "CLI.validate_paths! warns for the rest" and "must not exit 2 before 2.0". The new text: the CLI exits 2 for a skipped entry (#581), and a library caller that skips the CLI still gets only the usable ones.
  3. `docs/cli.md`, both `load_path` rows: replace "It skips an entry ... with a warning; Mutineer 2.0 exits 2 there" by "With `--test-command`, an entry that is not a directory, that cannot be resolved (such as `~nosuchuser/lib`), or that has the path separator (`:` on Linux and macOS) in its path exits 2 with `mutineer: --test-command cannot use these load_path entries: ...` (2.0, #581). 1.11 skipped such an entry with a warning."
  4. `STABILITY.md`, the item "A `load_path` entry that `--test-command` cannot use fails the run": add "Built on `integration/v2.0`." and "The run exits before the test command starts, also under `--dry-run`."
  5. `CHANGELOG.md`, `[Unreleased]`, `### Changed`: "**Breaking: a `load_path` entry that `--test-command` cannot use exits 2 (#581).**" with two sentences: what counts as such an entry, and what to do (fix the path, or pass `-I` inside the command). Add one item to the "Upgrade from 1.x" list of 20-D1 with the same advice. If the #535 entry of 1.11.0 is still under `[Unreleased]`, leave its text: it describes 1.11.0.
  6. `.expectation-fit/decisions/cli-contract-and-exit-codes.md`: one line, "**Unusable Load Path Under Test-Command.** Under `--test-command`, a `load_path` entry that is not a directory, cannot be resolved, or has the path separator in its path is a usage error (exit 2), also under `--dry-run`. In-process and `--daemon` runs accept a directory with the separator (#581)."
- **Test scenarios** (`test/runner_external_test.rb`, each asserts the stderr text and the code):
  - `test_unusable_load_path_entry_warns_and_is_skipped` becomes `test_unusable_load_path_entry_exits_two`: AE1. Also `refute_includes err, "Mutineer 2.0"` (R4), the `--dry-run` leg exits 2, and the in-process leg stays exit 2 with `not a directory`.
  - `test_load_path_with_the_path_separator_is_skipped` becomes `test_load_path_with_the_path_separator_exits_two`: AE2, with both legs.
  - New `test_each_unusable_load_path_kind_exits_two_before_the_command_runs`: a table of four kinds (a missing directory, a file, a directory with the separator, `~nosuchuser581/lib`) times two modes (run, `--dry-run`). Each exits 2, names the entry and leaves the command log empty. One more row: a directory with a space exits 0 ("Test the rule, not the example").
  - `test/external_backend_test.rb`: `test_split_load_dirs_skips_an_entry_that_does_not_resolve` stays. Change its comment only.

### U2. The Action passes a glob in `test` and `extra-args` to the CLI

- **Goal:** R5 to R7.
- **Commit:** `feat!: the Action passes a glob in test and extra-args to the CLI (#406)`.
- **Files:** `action.yml`, `test/fixtures/action_harness.sh`, `test/action_harness_test.rb`, `docs/ci.md`, `STABILITY.md`, `CHANGELOG.md`, `.expectation-fit/decisions/github-action-and-ci.md`.
- **Approach:** start from `plans/20-E-trial-406.patch`.
  1. `action.yml`, the `Run mutineer` step: after `set -o pipefail`, add `set -f` with the comment "#406: no pathname expansion. The CLI expands a glob in `test` and in a `--test` value of `extra-args`, so `**` matches every directory level on every runner."
  2. The same step: put `set +f` before `for s in $SOURCES` and `set -f` after it, with the comment "The CLI takes no glob for a source, so bash still expands one here (#406)."
  3. `action.yml`, input descriptions. `test`: "Space-separated test files, directories or globs covering the sources. The CLI expands a glob, so `**` matches every directory level. A directory or a glob needs mutineer 1.9.0 or later. An older gem rejects it." Keep the rest. `extra-args`: "Any additional raw flags appended to the mutineer invocation. The words are split on spaces and passed as typed: the shell expands no glob. The CLI expands a glob only in a `--test` value." `sources`: add "A glob here is expanded by the shell, where `**` matches one directory level: pass the directory."
  4. `docs/ci.md`: the `test` row and the paragraph under the table. Remove "Bash expands a glob in `test` and in `extra-args`. `**` matches one directory level. That limit is issue #406." New text: "The Action passes each word of `test` and of `extra-args` to the CLI as typed (2.0, #406). The CLI expands a glob in a `--test` value, and `**` matches every directory level. In 1.x, bash expanded it and `**` matched one level, so a 2.0 run can select more or fewer test files. A pattern that matches a directory (`test/*`, `test/*/`) no longer runs the tests in that directory, because the CLI's glob keeps files only (issue of L11): pass the directory. No input brings the bash expansion back: write a narrower pattern when the count on stderr (`--test <glob>: N test files`) is too high. Another pattern in `extra-args`, such as a source pattern, reaches the CLI as written and exits 2 with `no such file`: pass the files or the directory. A gem older than 1.9.0 has no glob for `--test` and exits 2 with `no such file` (issue of L8). A glob in `sources` is still expanded by bash at one level (issue of L5): pass the directory."
  5. `STABILITY.md`: in "Action inputs", change the three lines after the list to the 2.0 rule. In "2.0 changes", add: "**The Action passes a glob in `test` and `extra-args` to the CLI.** Documented only. In 1.x bash expands it, and `**` matches one directory level. In 2.0 the CLI expands a `--test` pattern at every level and keeps files only, so a run can select more or fewer test files. Each other word of `extra-args` reaches the CLI as typed. Built on `integration/v2.0`."
  6. `CHANGELOG.md`: "**Breaking (Action): a glob in `test` and `extra-args` reaches the CLI as typed (#406).**" Add one item to the "Upgrade from 1.x" list: "Action users: the CLI now expands a `test` glob. `**` matches every directory level, and a pattern that matches a directory no longer runs the tests in it. Check the test count on stderr (`--test <glob>: N test files`), and pass a directory or a narrower pattern when it is wrong. A source pattern in `extra-args` exits 2: pass the files or the directory."
  7. `.expectation-fit/decisions/github-action-and-ci.md`: one line, "**Globs Reach The CLI.** The `Run mutineer` step runs with `set -f`. Only the loop over `sources` turns pathname expansion on. A new unquoted expansion of an input in that step must not need a glob (#406)."
- **Test scenarios** (`test/fixtures/action_harness.sh`, a new section 27; add each `case27*` exit code to the hash in `test/action_harness_test.rb`):
  - `case27`: AE3, with `OUTPUT` set so the `cli_setting` call also gets `extra-args`. The check compares the whole `STUB-ARGS` line, before and after the `--output <temp file>` pair.
  - `case27b`: AE4.
  - `test/cli_test.rb`, new `test_a_test_glob_that_matches_a_directory_keeps_files_only`: AE11 with the real CLI, both counts asserted from the stderr line. Run it first on the tree after the sync. If the two counts are equal there, the rule of D13 is false: stop and report.
  - Remove the third check of the trial patch (`case27c`): its pattern never matched a file before the change, so it proves nothing.
  - Section 19 (the table of unusual names) must stay at the same OK and GAP counts. If a `TABLE-GAP` row now passes, the harness prints FAIL: remove that row from `KNOWN_GAPS`.

### U3. `since_paired_tests` is on by default for a `--since` run with no gate

- **Goal:** R8 to R16.
- **Commit:** `feat!: since_paired_tests is on by default for a --since run with no gate (#553)`.
- **Files:** `lib/mutineer/config.rb`, `lib/mutineer/job_plan.rb`, `lib/mutineer/coverage_map.rb`, `lib/mutineer/coverage_map/work_tree_check.rb`, `lib/mutineer/reporter.rb`, `lib/mutineer/cli.rb` (usage text, comments), `action.yml`, `test/reporter_test.rb`, `test/since_test_scope_test.rb`, `test/cli_test.rb`, `test/config_test.rb`, `test/daemon_backend_contract_test.rb`, `test/coverage_map_work_tree_test.rb`, `test/fixtures/action_harness.sh`, `test/action_harness_test.rb`, `README.md`, `docs/cli.md`, `docs/ci.md`, `docs/json-schema.md`, `STABILITY.md`, `CHANGELOG.md`, `.expectation-fit/decisions/coverage-and-test-selection.md`.
- **Approach:** start from `plans/20-E-trial-553.patch`.
  1. `lib/mutineer/config.rb`: delete the line `self.since_paired_tests = false if since_paired_tests.nil?`. Rewrite the struct comment: "`since_paired_tests` narrows the test list of an in-process or `--daemon` run under `--since` to the tests paired with the sources that have a mutant on a changed line (`JobPlan.since_tests`, #496). `nil` means not set: the run then narrows unless `--threshold` is set (`JobPlan.since_paired_tests?`, #553)."
  2. `lib/mutineer/job_plan.rb`:
     - New `JobPlan.since_paired_tests?(config)` above `since_tests`, with YARD:

       ```ruby
       def self.since_paired_tests?(config)
         setting = config.since_paired_tests
         setting.nil? ? !config.threshold.to_f.positive? : setting
       end
       ```

     - `since_tests`: the first line reads `since_paired_tests?(config)` in place of `config.since_paired_tests`. Add to its comment: the default keeps the full list under `--threshold`, because a narrowed gate can pass where a full run fails.
     - `lib/mutineer/coverage_map.rb`: new constant `CoverageMap::SINCE_DIR = "since"`, with a comment that names its two readers and says why it is not in `JobPlan` (KTD5).
     - `narrow_tests_for_since`: after `narrowed.tests = tests`, add `narrowed.cache_dir = File.join(config.cache_dir, CoverageMap::SINCE_DIR)`. Pass `gated: config.threshold.to_f.positive?` to `since_narrowing_line`.
     - `since_narrowing_line(kept_tests, all_tests, live_sources, all_sources, gated:)`: the first two sentences of today. When `gated`, the sentence "no_coverage is outside the score, so this --threshold gate can pass where a full run fails: gate on a full run, or add --baseline, which keeps every test." When not `gated`, the sentence "A run with --threshold or --baseline runs every test, so its score can differ." Then always: "--no-since-paired-tests runs every test."
     - Each new method gets its own YARD block. The trial patch puts `since_paired_tests?` between the comment of `since_tests` and its `def`, and `other_map_paths` between the comment of `own_rels` and its `def`: keep each existing comment directly above its method.
  3. `lib/mutineer/coverage_map/work_tree_check.rb`: a private `other_map_paths` and its use in `own_rels`, as in the trial patch. `other_map_paths` returns the `coverage.json` and `.tmp` of the other folder: `<cache_dir>/since` for a full-run map, the parent folder for a map whose folder is named `since`. Comment, both halves: a map whose folder is named `since` counts the parent's `coverage.json` as its own, which only means that a change of that file does not force a capture. A full-run map whose own folder is named `since` does not count `<cache_dir>/since/coverage.json`, so for that user a narrowed run can still make the full run capture every test (limit L10).
  4. `lib/mutineer/cli.rb`: the usage text of the two flags, in this order: what it does ("With --since, run only the tests paired with the sources that have a mutant on a changed line"), then the default on its own line ("Default: on for a --since run with no --threshold and no --baseline. The flag also narrows a --threshold run"), then the runs that never narrow ("Never with --test, --test-command, --baseline, or --coverage-from on an in-process --rails/--boot run"). And "--no-since-paired-tests  Run every test (beats a .mutineer.yml since_paired_tests:)". Update the comment of `warn_unused_since_paired_tests`: it prints for a written `true` only, because the default value is `nil`. Then `bundle exec rake docs:generate`.
  5. `action.yml`, the step summary `jq` program: after the "Unpaired" block, add:

     ```text
     (if (.summary.tests_narrowed // false) then
        "",
        "Tests: this run used only the test files paired with the changed sources (`since_paired_tests`). A mutant that only another test reaches shows as survived or as no coverage. To run every test, pass `--no-since-paired-tests` in `extra-args`."
      else empty end),
     ```

     In the `since` input description, add: "With no `threshold` and no `baseline`, such a run uses only the tests paired with the changed sources (mutineer 2.0)."
  5a. `lib/mutineer/reporter.rb`, the human report (`summary(out, ...)`): when `@tests_narrowed` is true, print one line right after the score line, for a number and for "N/A": `Tests: narrowed by since_paired_tests. A mutant that only another test reaches shows as survived or no_coverage. --no-since-paired-tests runs every test.` The JSON and HTML reports do not change. This needs `tests_narrowed:` of #601 on `Reporter#report`. Add `lib/mutineer/reporter.rb` and `test/reporter_test.rb` to the files of this unit.
  6. Docs. `README.md` and `docs/cli.md`, the flag rows and the `since_paired_tests` key row ("Boolean. Not set: on for a `--since` run with no `--threshold`. ..."). `docs/cli.md`, "Tests of the changed sources": the first paragraph states the 2.0 default, the three values and the opt-out. Give the numbers of P8 in one sentence. Replace the cache paragraph ("Either way, the narrowed run saves its map over the full-run one ... Pass `--cache-dir .mutineer/since`") by: "A narrowed run keeps its map in the `since` folder of the cache directory, so the full-run map stays. A `--cache-dir` that you added only to keep the two apart is no longer needed." `docs/ci.md`: the paragraph that starts "To run only the tests of the changed sources" and the section "A survivor that appears only with `since_paired_tests`": state the default, remove the `--cache-dir .mutineer/since` advice, and say that a run with a `threshold` or `baseline` input keeps every test. `docs/json-schema.md`, the `tests_narrowed` row: add "From 2.0 this is the default for a `--since` run with no gate."
  7. `STABILITY.md`: the sentence "`since_paired_tests` is new in 1.10.0. It is off by default." becomes "... In 1.x it is off by default. From 2.0, a `--since` run with no `--threshold` and no `--baseline` narrows unless the key is `false`." In "2.0 changes", add: "**`since_paired_tests` is on by default.** Documented only. In 1.x a `--since` run uses every paired test. In 2.0 a `--since` run with no `--threshold` and no `--baseline` uses only the tests paired with the sources that have a mutant on a changed line. A mutant that only another test kills then shows as `survived` or `no_coverage`: 4 of 44 kills on the Fizzy sample (#553). Pass `--no-since-paired-tests` (or `since_paired_tests: false`) to keep the 1.x run. A narrowed run keeps its coverage map in `<cache_dir>/since/`. Built on `integration/v2.0`."
  8. `CHANGELOG.md`: "**Breaking: `since_paired_tests` is on by default for a `--since` run with no `--threshold` and no `--baseline` (#553).**" with the rule, the opt-out, the cache folder, and the Action line. One item in the "Upgrade from 1.x" list.
  9. `.expectation-fit/decisions/coverage-and-test-selection.md`: rewrite "Scope of since_paired_tests" (it says "off by default") and "A Baseline Keeps Every Test" to the rule of R9 and R10. Add "**Narrowed Map Has Its Own Folder.** A narrowed run saves its map in `<cache_dir>/since/`, and each map counts the other's file as Mutineer's own (#553)."
  10. After the merge, post one comment on #552 (start with `**Claude:**`): item 5 is closed, item 4 has the step summary line, item 8 has the numbers of P8, and items 1, 2, 3 (a written `true` with `--threshold`), 6 and 7 are open.
- **Test scenarios:**
  - `test/since_test_scope_test.rb`, the table of `test_since_tests_keeps_the_rows_of_the_live_sources_in_full_list_order`: `scope_config` must now leave `since_paired_tests` unset by default. Add rows: "not set" narrows, "not set, threshold 50" keeps all, "true, threshold 50" narrows, "false" keeps all, "not set, baseline" keeps all. Add `test_since_paired_tests_rule` for `JobPlan.since_paired_tests?` with the six pairs of (nil, true, false) and (0.0, 50.0).
  - `test_narrow_tests_for_since_copies_the_config_and_keeps_every_source`: also assert the copy's `cache_dir` and that the caller's `cache_dir` is the same object as before.
  - `test_narrowing_line_for_one_and_for_many`: both variants of R13.
  - `test_a_narrowed_run_can_partly_reuse_a_full_run_cache` becomes `test_a_narrowed_run_leaves_the_full_run_map_in_place`: AE6, with the number of captured tests in each run (the mechanism), not only the exit code. `test_a_second_narrowed_run_hits_the_narrowed_cache` stays, and reads the map in `since/`.
  - `test/coverage_map_work_tree_test.rb`: a full-run map does not capture again when `<cache_dir>/since/coverage.json` changes, and the reverse, for a cache folder that git does not ignore.
  - `test/cli_test.rb`: `test_since_paired_tests_narrows_a_since_run` gets a leg with no flag. New `test_the_default_keeps_every_test_under_threshold` (AE5) and `test_the_default_prints_no_no_effect_line` (with `--test`, with `--test-command`, with `--baseline`). `test_since_paired_tests_file_key_and_negation` stays.
  - `test/daemon_backend_contract_test.rb`, `test_since_paired_tests_narrows_the_tests_sent_to_the_daemon`: also assert that the daemon config holds the `since` cache folder.
  - `test/config_test.rb`: a config with no value has `since_paired_tests` equal to `nil`.
  - `test/reporter_test.rb`: the human report of a narrowed run has the "Tests: narrowed" line with a score and with "N/A". A run that is not narrowed has no such line.
  - A test that loads `lib/mutineer/coverage_map.rb` alone in a child Ruby and calls the own-file rule (`ruby -e 'require "<path>/coverage_map"; ...'`): no `NameError`. The daemon has no `JobPlan`.
  - Harness: `case28` with a report that has `"tests_narrowed":true`: the summary holds the "Tests:" line. `case1` (no key): no such line.
  - Run `bundle exec rake test:daemon`.

# 20-E2: mutant id format 3

Branch: `feat/508-stable-occurrence-ids`. Title: `feat!: a declined candidate keeps its id number, and ids move to format 3 (#508)`. Body: `Closes #508`.

### U4. A declined candidate keeps its occurrence number, and ids move to format 3

- **Goal:** R17 to R24, R26.
- **Dependencies:** 20-D1 merged (A1). 20-E1 merged.
- **Commit:** `feat!: a declined candidate keeps its id number, and ids move to format 3 (#508)`.
- **Files:** `lib/mutineer/mutators/base.rb`, the nine operators with a decline site (`array_literal.rb`, `call_to_receiver.rb`, `chain_link.rb`, `collection_method.rb`, `condition_forcing.rb`, `literal_mutation.rb`, `operand_removal.rb`, `range_literal.rb`, `rescue_body.rb`), `lib/mutineer/mutators/return_nil.rb`, `lib/mutineer/mutant_id.rb`, `lib/mutineer/job_plan.rb`, `lib/mutineer/reporter.rb`, `lib/mutineer/baseline.rb`, `lib/mutineer/migrate.rb` and `lib/mutineer/cli.rb` (comments and one message), `test/mutant_id_test.rb`, `test/mutant_id_occurrence_test.rb` (new), `test/mutators/base_test.rb`, `test/equivalent_mutant_test.rb`, `test/migrate_test.rb`, `test/cli_test.rb`, `test/baseline_test.rb`, `test/json_reporter_test.rb`, `test/daemon_backend_contract_test.rb`, `AGENTS.md`, `STABILITY.md`, `CHANGELOG.md`, `README.md`, `docs/results.md`, `docs/json-schema.md`, `docs/cli.md`, `.expectation-fit/decisions/json-schema-and-baseline.md`, `.expectation-fit/decisions/mutators-and-equivalent-skips.md`.
- **Approach:** start from `plans/20-E-trial-508.patch`. It applies to `1bec6cdb`. On the tree with 20-D1, apply it by hand where a hunk does not fit.
  1. `Mutators::Base` (KTD6), as in the patch:
     - `mutations_for` sets `@declined = {}.compare_by_identity`, calls the new private `walk`, calls `drop_dangling_heredocs`, stores `@candidates = @mutations`, and returns the candidates that are not declined.
     - `walk` is `@body&.accept(self)`. `ReturnNil` overrides `walk` (visit, then `final_expression_nil`) and loses its own `mutations_for`.
     - `candidates` returns `@candidates || []`. `declined` returns the size of `@declined`, or 0.
     - `decline(mutation)` records the mutation in `@declined`, appends it to `@mutations` and returns nil.
     - `drop_dangling_heredocs` becomes `decline_dangling_heredocs`: it marks each dangling mutation in `@declined` and removes nothing. The patch keeps the old name.
  2. Each decline site builds the mutation first, then either declines it or appends it. The patch has all nine. `RangeLiteral#emit` becomes `build`, and `ChainLink#drop` becomes `removal`: each returns the mutation. `LiteralMutation` gets `build(loc, replacement)`. A skip that is not counted today (`return if LITERALS.include?`, `next if JUMPS.any?`, `nil_value?`, an empty string) stays a plain `return`: it is not a candidate (limit L1).
  3. `MutantId` (KTD7, KTD8):
     - `FORMAT = 3`, with the comment "The id format this version writes (`summary.id_format`). It is hashed into every id, so no id of this format equals an id of another (#508)."
     - `for`: `parts = [FORMAT, path, subject.qualified_name, mutation.operator, normalized_token(mutation, source), occurrence]`.
     - `for_subject(subject, source, mutations, path:, subject_ordinal: 0, candidates: mutations)` passes `candidates` on.
     - `with_occurrences(mutations, source, candidates: mutations)` (a keyword, as in `for_subject`; the patch has a positional argument): number over `candidates`, collect the block result for each candidate that is in `mutations` (by identity), and `raise ArgumentError, "a mutation is missing from its candidates"` when the result count differs from `mutations.size`.
     - `legacy_for(subject, mutation, source, occurrence = 0, path:, subject_ordinal: 0)`: the 1.x formula, which is the body of today's `for`. `legacy_for_subject` takes `path:` and `subject_ordinal:` and numbers over the mutations only. Comments: "the Mutineer 1.x id (format 2)". Update the module comment: it lists the format number and says a declined candidate takes a number.
  4. `JobPlan.collect_jobs`: collect `operator.candidates` of each operator into one list, in the same loop that collects the mutations. Pass `candidates:` to `MutantId.for_subject`, and `path:` and `subject_ordinal:` to `legacy_for_subject`. Update the method comment: `id_map` and `dropped_id_map` hold the 1.x id of each mutant.
  5. `Reporter`: both `id_format: 2` become `id_format: MutantId::FORMAT`. Fix the comments beside them.
  6. `Baseline.load` (KTD9): replace the check of 20-D1 by

     ```ruby
     format = doc.dig("summary", "id_format")
     unless format == MutantId::FORMAT
       found = format ? "summary.id_format #{format}" : "no summary.id_format"
       raise ConfigError, "#{path} has #{found}, so Mutineer 1.x wrote it. This version reads only " \
                          "id_format #{MutantId::FORMAT} (#508). Make a new baseline: run this version one time " \
                          "with no baseline (leave out --baseline, or take the baseline key out of " \
                          ".mutineer.yml for that run) and with --format json --output <new file>."
     end
     ```

     Keep any other check of 20-D1 that the new condition does not cover.

  7. The old-id warning of 20-D1 (`CLI.warn_unmatched_ignores(ids, old_ids)`): 20-D1 prints one line for each old id. After this unit every 1.x entry is an old id, so print one line for all of them: `[mutineer] <N> ignore entries are Mutineer 1.x ids: <ids joined by ", ">. Mutineer 2.0 does not match them, so the mutants they ignored now run. Run `mutineer migrate` with the sources and --operators of this run to rewrite them.` Use "1 ignore entry is a Mutineer 1.x id" for one. An id that is not an old id keeps its own line (#377). `summary.unmatched_ignores` does not change. Read the function as 20-D1 built it first.
  8. `lib/mutineer/migrate.rb` and `CLI.migrate`: comments only. "Old id" now means a 1.x id, and each maps to one mutant. Do not remove `Outcome#split` (limit L4).
  9. `AGENTS.md`, "Score-model discipline", the last sentence: "A new place where an operator declines a candidate calls `decline` (`Mutators::Base`) with the mutation it would emit. It is then counted in `summary.declined_by_operator`, and it keeps its occurrence number, so later ids do not move (#508)."
  10. `STABILITY.md`:
      - The contract table: `summary.id_format` `3`.
      - Replace the five lines from "When an operator starts or stops declining a swap" to "Issue #508 tracks the fix" by: "From 2.0, a declined swap keeps its number: when an operator starts or stops declining a swap, no other id changes. When an operator starts to mutate a new kind of code, or changes the order of its visit, the ids of later mutants of the same operator and code in that method can change. The CHANGELOG names each such change (issue of L1)."
      - The item "Old ids stop matching": add "Every 1.x id is an old id in 2.0 (see the next item)."
      - New item: "**Every mutant id changes (id format 3).** Documented only. The CHANGELOG entries of #460, #506 and #550 name the id shift that this ends. In 2.0 the id hash holds the format number, and a declined swap keeps its number (#508). A 1.x `ignore:` entry matches nothing: `mutineer run` warns for each one, and `mutineer migrate` rewrites it. A 1.x report used as `--baseline` exits 2: generate a new baseline. Built on `integration/v2.0`."
      - The paragraph "saved full-run `1.x` reports remain valid baseline inputs" (from 20-A) is now false. New text: "A saved 1.x report is not a valid baseline: its ids have format 2."
  11. `CHANGELOG.md`: "**Breaking: every mutant id changes (id format 3), and a declined swap keeps its number (#508).**" In the "Upgrade from 1.x" list of 20-D1, rewrite the two items about ids:
      - First: "On 2.0, run `mutineer migrate --dry-run` and then `mutineer migrate`, with the sources and `--operators` of a full run. It rewrites each 1.x id in `ignore:` to its 2.0 id. Until then each such entry ignores nothing, and `mutineer run` warns. `migrate` exits 1 and leaves an id that it cannot map: check the sources and `--operators`, and for an id written by a version older than 1.3.0, run `mutineer migrate` on the last 1.x release first. `migrate` keeps the match that the last 1.x release made. An entry saved before a 1.x release that changed a decline rule (the CHANGELOG entries of #460, #506 and #550) can name a later swap of the same name in that method: find the mutant of each rewritten id with `mutineer run <sources> --dry-run` and compare it with the entry's reason."
      - Then, and only after the first step: "Make a new baseline with 2.0, and commit it in the pull request that moves to 2.0. Run it with no baseline: leave out `--baseline`, take the `baseline:` key out of `.mutineer.yml`, or leave the Action's `baseline` input empty for that run. A run that names the 1.x baseline exits 2. A baseline made before `migrate` records the mutants that the ignore list must hide."
      - The two items keep this order in the list, and each says its place in the order.
  12. `docs/results.md`: the id table ("position among identical candidates in the method; a declined candidate keeps its position"), the row "Upgrade to a version where an operator starts or stops declining a swap" (new effect: "None from 2.0"), the paragraph after the table, and the section "Migrating from ids without the file path", which becomes "Migrating from 1.x ids": two sentences and a link to the "Upgrade from 1.x" list of the CHANGELOG, which is the one home of the steps. Remove the rows about several matches and about the hand split. `docs/json-schema.md`: the `id_format` row (`3`; a baseline of another format exits 2) and the "Schema `2.0`" notes. `README.md` and `docs/cli.md`: the `migrate` lines say "1.x ids". `.expectation-fit/decisions/json-schema-and-baseline.md`: update "Mutant ID formula documentation" (the format number, candidates) and "Baseline Report Compatibility" (only a report with `summary.id_format` 3). `.expectation-fit/decisions/mutators-and-equivalent-skips.md`: one line, "**A Decline Keeps Its Number.** A new skip of something the operator mutated before is a decline: build the mutation and pass it to `decline`. Never turn it into a plain `return`, which moves later ids (#508)."
- **Test scenarios:**
  - New `test/mutant_id_occurrence_test.rb`:
    - `test_an_id_does_not_depend_on_which_candidates_are_declined` (R22): for each `.rb` file under `lib/` and under `test/fixtures/`, each discovered subject and each operator of `MutatorRegistry::ALL`: `MutantId.for_subject(subject, source, live, path: "x.rb", candidates: all)` equals, for each live mutation, the id that `MutantId.for_subject(subject, source, all, path: "x.rb")` gives it. Assert that the corpus has more than 100 declined candidates, and at least one subject where the counted number differs from the 1.x number, so the test cannot pass on an empty input. P4 found 805 declined and 24 such mutants in `lib/` alone.
    - `test_a_new_decline_rule_keeps_the_id_of_a_later_swap` (AE7): the method of P1, with a subclass of `CollectionMethod` whose `equivalent_swap?` returns false. Assert the id of the line 4 swap under both, by line and token, and which mutant an `ignore:` of the subclass's line 3 id suppresses: none.
    - `test_no_current_id_equals_a_1_x_id`: for the same corpus, the set of current ids and the set of `legacy_for_subject` ids share no value.
    - `test_with_occurrences_raises_for_a_mutation_outside_its_candidates`.
  - `test/mutators/base_test.rb`: `candidates` holds the declined mutation at its place in the visit order, and `mutations_for` does not return it. One case for a heredoc that `drop_dangling_heredocs` declines.
  - `test/mutant_id_test.rb`: `test_legacy_for_reproduces_the_old_format` becomes `test_legacy_for_is_the_1_x_formula`: it pins one 1.x id as a literal. For the file of P1 and the operator of today, the 1.x id of the line 4 swap is `3e6f2df2f256`. Check the value with the gem of the last 1.x release before you write it. `test_subject_ordinal_zero_keeps_the_id`: adapt the expected parts.
  - `test/equivalent_mutant_test.rb`, `test/migrate_test.rb`, `test/cli_test.rb`, `test/daemon_backend_contract_test.rb`: convert each test of P3 that 20-D1 left. A test of two files that share one old id has no 2.0 form: an old id names one file. Remove it and list it in the pull request body. `test_id_map_maps_every_new_id_to_its_legacy_id` stays, with `legacy_for(..., path:)`.
  - `test/cli_test.rb`: AE8 as one test, `test_migrate_then_run_ignores_the_same_mutant_with_no_warning`. AE10 as `test_migrate_keeps_the_match_of_the_last_1_x_release`, with a comment that names limit L9. AE12 as `test_many_old_ignore_entries_print_one_line`.
  - `test/baseline_test.rb`: AE9. Every helper that builds a baseline document writes `"id_format" => Mutineer::MutantId::FORMAT`.
  - `test/json_reporter_test.rb`: `summary.id_format` is 3 in the report and in the dry-run document.
  - Run `bundle exec rake test:daemon`, and the Prism 2 suite of `AGENTS.md` (the operators changed).

### U5. Record the Fizzy sample for id format 3

- **Goal:** R25.
- **Commit:** `chore: record the Fizzy sample for id format 3 (#508)`.
- **Files:** `rake/fizzy_sample.json`.
- **Approach:**
  1. On the committed head of U4, run `bundle exec rake fizzy:sample`. The only failures must be `id_format: 2 -> 3`, `survivors new` with 16 ids and `survivors gone` with 16 ids. Each count of mutants must be equal.
  2. Prove that the 16 are the same mutants: run `mutineer migrate` in the Fizzy clone on a copy of a config whose `ignore:` holds the 16 old ids, with the 8 sample files and no `--operators`. It must print 16 lines `old -> new`, and the 16 new ids must be the survivor ids of the report in `~/.cache/mutineer/fizzy-sample/report.json`. Write the result in the pull request body.
  3. `bundle exec rake fizzy:record`, then commit `rake/fizzy_sample.json`.
  4. If Fizzy cannot run on the build machine, stop: do not edit the ids by hand. Report it, and leave 20-E2 as a draft.

---

## Verification Contract

Set `LANG=en_US.UTF-8` and `LC_ALL=en_US.UTF-8` for every command. Run each check on the head commit, before each push.

| Check | Command | Proves | Pull request |
|---|---|---|---|
| Zero-dependency suite | `bundle exec rake test` | Every requirement, unit and CLI scenarios, the Action harness | both |
| Load smoke | `ruby -Ilib -e 'require "mutineer"'` | The gem loads | both |
| Docs coverage | `bundle exec rake yard:strict` | Each new method, parameter and constant has a comment | both |
| Daemon tests | `bundle exec rake test:daemon` | The daemon narrows and uses the `since` folder (U3). Ids pass the daemon (U4). | both |
| Prism 2 | The three commands of `AGENTS.md` | The operators behave the same on Prism 2 | 20-E2 |
| Generated docs | `bundle exec rake docs:check` | The contract copies are not stale | both |
| Website checks | The commands in `AGENTS.md`, "Website checks" | `docs/ci.md`, `docs/cli.md`, `docs/results.md` and `docs/json-schema.md` build | both |
| No old notice | `git grep -n "Mutineer 2.0 exits" -- lib` prints nothing | R4 | 20-E1 |
| One id format | `git grep -n "id_format: 2" -- lib` prints nothing | R19 | 20-E2 |
| Fizzy sample | `bundle exec rake fizzy:sample` after U5 | R25, R26 on a real app | 20-E2 |
| Only planned files | `git diff origin/integration/v2.0...HEAD --stat` | The diff holds only the files this plan names, and the plan copy | both |
| No version change | `git diff origin/integration/v2.0...HEAD -- lib/mutineer/version.rb` prints nothing | R28 | both |

Not needed: the Minitest 6 run. No Minitest integration code changes.

Then the pre-PR gate of `RULES.md`, rule 6: the author self-check skill, `/ce-code-review`, `/fit-review`, and `/cubic-loop` in local mode against `integration/v2.0`.

## Definition of Done

- 20-E1 has U1, U2 and U3 as three commits, or fewer when the drop rule was used, and the body says which one was dropped and why.
- 20-E2 has U4 and U5 as two commits.
- AE1 to AE9 hold, and each one has its test.
- Each body is in What, Why, How form, has "Decisions for David" with the rows of this plan that belong to it (20-E1: D1, D6 to D11, D13. 20-E2: D1 to D5, D12, D14), has its `Closes` lines, names the issues of "Limits left open", has "Planned by" and "Built by", and ends with the attribution line.
- Each pull request has its labels. #508 has `breaking change` and no `backlog`.
- The follow-up issues of L1 to L6 and L8 to L11 exist, each with its labels (L5, L6, L8, L10 and L11 before 20-E1 is ready; L1 to L4 and L9 before 20-E2 is ready). #552 has the comment of U3, step 10.
- This plan is copied to `docs/plans/2026-11-29-581-406-553-508-feat-changed-defaults-and-id-format-3-plan.md` in 20-E1 (`RULES.md` rule 14).
- CI is green on each head commit. Each review thread has a reply that starts with `**Claude:**`.
- `reports/20-E.md` in the run folder has the details, and `runs.jsonl` has a builder line for each pull request.

## Risks

| Risk | What to do |
|---|---|
| 20-D1 is built in another shape than its plan (A1). | Find each function by name. Keep the rules R17 to R24. Write each difference in the pull request body. |
| A decline site builds its mutation in a way that raises for some syntax. | The corpus test of R22 runs every operator over every file of `lib/` and `test/fixtures/`, and `test/parse_error_metamorphic_test.rb` runs the operators on broken input. |
| A later group adds an operator or a decline with a plain `return`. | The decision line of U4, step 12 and the `AGENTS.md` sentence tell a reviewer. `decline` with no argument raises `ArgumentError`. |
| A user upgrades and every ignored mutant runs again. | One warning for each entry names `mutineer migrate`. The upgrade list has the step. `STABILITY.md` has the item. |
| The upgrade pull request of a user fails with exit 2 on the old baseline. | The message says what to do. D3 names the other option. |
| The sync of `main` changes `since_tests`, `validate_paths!` or the harness before 20-E1 starts. | The builder reads the functions on the new tree. The trial patches are a start, not a diff to apply blind. |
| The default narrows a run that a user reads as a full result. | The stderr line, `summary.tests_narrowed`, and the step summary line say so. A gated run does not narrow. |
| `<cache_dir>/since` collides with a folder the user made. | A user who followed the 1.x docs passed `--cache-dir .mutineer/since` for the narrowed runs. Those runs then use `.mutineer/since/since`, and capture their few tests one time. The docs say the flag is no longer needed. |
| The harness scenario of U2 passes on a runner where the tree has one matching level only. | The scenario makes files at three levels and compares the whole argument line. |

## Open Questions

- Q1. Is a loss of 9% of kills acceptable for an ungated `--since` run (D6)? The run takes yes, with the gate rule.
- Q2. Does David want a 1.x baseline read, not refused (D3)? The run takes "refused".
- Q3. The rate of P8 is from one app, 8 files and 63 mutants. #552 item 8 stays open for a wider measurement.
- Q4. Codex did not give a second opinion on this plan. The orchestrator can ask for one before the build.

## Limits left open

The builder files each issue with its labels before the pull request is marked ready, and writes the number in the code or doc line that names the limit.

| # | Limit | Follow-up issue to file (20-E1 filed L5 #644, L6 #645, L8 #646, L10 #647, L11 #648) |
|---|---|---|
| L1 | A mutant id can still change when an operator starts to mutate a new kind of code, counts a skip that it did not count before, or changes its visit order. U4 fixes the case of a counted decline only. | "Mutant ids can still shift when an operator gains a candidate kind or changes its visit order": `enhancement`, `priority: low`, `risk: medium`, `backlog`. 20-E2. |
| L2 | `mutineer triage` prints the ids of the report it reads. From a 1.x report it prints 1.x ids, which then get the old-id warning. | "`mutineer triage` does not check the id format of its report": `bug`, `priority: low`, `risk: low`, `backlog`. 20-E2. |
| L3 | The 2.0 `migrate` does not rewrite an id older than 1.3.0. `mutineer run` gives it the plain "matched no mutant" warning (D5). | "2.0 `migrate` does not rewrite ids older than 1.3.0": `enhancement`, `priority: low`, `risk: low`, `backlog`. 20-E2. |
| L4 | `Migrate::Outcome#split`, its warning in `CLI.migrate` and their tests cannot be reached from the command after U4. The same holds for the other one-to-many code: the list value of `old_to_new`, `Replacement#new_ids` as a list, and the several-lines case of `render_lines`. | "Remove the hand-split path of `mutineer migrate`": `enhancement`, `priority: low`, `risk: low`, `backlog`. 20-E2. |
| L5 | A glob in the Action's `sources` input is still expanded by bash, where `**` matches one directory level (P5: 1 source of 2). The CLI takes no glob for a source. A later fix changes what the Action runs, so it is a breaking change for the Action. | "Action: a glob in `sources` matches one directory level": `enhancement`, `github_actions`, `priority: low`, `risk: medium`, `backlog`. 20-E1. |
| L6 | A library caller of `Runner.execute` with `test_command` still skips an unusable `load_path` entry with no message, because only the CLI validates paths. | "A library call with `test_command` skips an unusable `load_path` entry with no message": `enhancement`, `priority: low`, `risk: low`, `backlog`. 20-E1. |
| L7 | The limits of `since_paired_tests` that U3 does not close: #552 items 1, 2, 3 (a written `true` with `--threshold`), 4 (human and HTML reports), 6, 7 and 8 (a wider measurement). | #552, open. The comment of U3, step 10. No new issue. |
| L8 | A gem older than 1.9.0 with a glob in the Action's `test` input exits 2 with `no such file`, which does not name the gem version (D10). | "Action: a `test` glob with a gem older than 1.9.0 fails with `no such file` and no version hint": `enhancement`, `github_actions`, `priority: low`, `risk: low`, `backlog`. 20-E1. |
| L9 | `mutineer migrate` maps a 1.x id to the mutant that the id names on the last 1.x release. An entry that an earlier 1.x release moved to another mutant (#460, #506, #550) keeps that wrong match, with no message (AE10, D12). | "`mutineer migrate` cannot tell an ignore entry that a 1.x decline change moved": `enhancement`, `priority: low`, `risk: medium`, `backlog`. The body names the option of D12. 20-E2. |
| L10 | A full-run cache folder that is itself named `since`, outside `.mutineer/` and not ignored by git, does not count the narrowed map as Mutineer's own, so a narrowed run makes the next full run capture every test. | "A cache folder named `since` loses the full-run coverage map after a narrowed run": `bug`, `priority: low`, `risk: low`, `backlog`. 20-E1. |
| L11 | An Action `test` pattern that matches a directory (`test/*`) ran the tests of that directory in 1.x and does not in 2.0. The run goes on with fewer tests, and only the stderr count shows it (AE11, D13). | "A `--test` glob that matches a directory selects no test in it": `enhancement`, `priority: low`, `risk: medium`, `backlog`. 20-E1. |

## Sources

- Issues #553, #406, #508 and #581 with all comments, and #552 with its two comments. Read on 2026-11-29.
- `RULES.md`, `WORKLIST.md` ("20-E Changed defaults") and `DECISIONS.md` (D6, D7) of the run folder. `plans/20-D-plan.md` (draft of 2026-11-29): the owner table of `STABILITY.md`, 20-D1 KTD3 and U4, U6, Decision D1 and limit L6. `plans/20-B-ran-at-load-plan.md` for the form.
- `AGENTS.md` (non-negotiables, "Releasing": an Action default change is a major bump, "Score-model discipline"), `.expectation-fit/ways-of-working.yaml`, and the decision files `cli-contract-and-exit-codes.md`, `coverage-and-test-selection.md`, `github-action-and-ci.md`, `json-schema-and-baseline.md`, `mutators-and-equivalent-skips.md`.
- Code read on `origin/integration/v2.0` at `1bec6cdb`: `lib/mutineer/mutant_id.rb`, `lib/mutineer/mutators/base.rb` and the ten operators with a decline or their own `mutations_for`, `lib/mutineer/job_plan.rb` (`collect_jobs`), `lib/mutineer/baseline.rb`, `lib/mutineer/migrate.rb` (`id_maps`, `mapped_ids`, `mapping_id`), `lib/mutineer/cli.rb` (`execute`, `unmatched_ignore_ids`, `warn_unmatched_ignores`, `migrate`), `lib/mutineer/triage.rb`, `action.yml`, `test/fixtures/action_harness.sh`, `rake/fizzy_sample.rb`.
- Code read on `origin/main` at `f998b2b3`: `lib/mutineer/cli.rb` (`validate_paths!`, `warn_unused_since_paired_tests`), `lib/mutineer/external_backend.rb` (`split_load_dirs`), `lib/mutineer/job_plan.rb` (`since_tests`, `narrow_tests_for_since`, `since_narrowing_line`, `own_paths`), `lib/mutineer/config.rb`, `lib/mutineer/coverage_map/work_tree_check.rb` (`own_path?`, `own_rels`), `lib/mutineer/runner.rb` and `lib/mutineer/daemon_backend.rb` (where the narrowed config is used), `docs/cli.md`, `docs/ci.md`, `STABILITY.md`.
- Source freshness: every source is current (checked on 2026-11-29). The 20-D plan is a draft that was not validated when this plan was written.
- Probes P1 to P11: scratch copies made by the planner on 2026-11-29. The planner removed its worktree. The three trial patches are in `plans/`.

## Second opinion and plan validation

- **Codex:** not asked by this planner (Q4).
- **`/fit-validate-plan`:** four lenses (predictability, simplicity, convention, experience), on 2026-11-29. Report: `reports/20-E-fit-validate-plan.md` in the run folder. Verdict: "Ready to implement". No P0 and no P1. After the merge of one double it gave 17 findings: 9 P2 and 8 P3. 14 are applied in this text, 2 are applied in part and 1 is declined, each with its reason in the report's addendum. The most important ones: the folder-name constant must be in `CoverageMap`, because the daemon has no `JobPlan` (KTD5). `migrate` keeps a match that 1.x had already moved (L9, D12). A `test` pattern that matches a directory selects fewer files in 2.0 (L11, D13). A `baseline:` key in the config stops the run that makes the new baseline (D14). The old-id warning is one line, not one for each entry (R23).

## Verdict

**Go, as two pull requests.** 20-E1 (#581, #406, #553) can build as soon as `main` is merged forward. 20-E2 (#508) builds after 20-D1 (#244) and 20-E1 are merged.
Each defect is reproduced, each fix ran as a trial with the suite or the harness, and each choice has one option taken. The one item with real doubt is the rate of P8 for #553: the plan answers it with a default that never narrows a gated run.
