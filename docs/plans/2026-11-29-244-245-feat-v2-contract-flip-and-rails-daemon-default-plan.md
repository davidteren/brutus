---
title: The 2.0 contract flip (exit 3, strict config, old ids) and Minitest --rails on the daemon by default - Plan
type: feat
date: 2026-11-29
issues: [284]
pull_requests: [244, 245]
group: 20-D
artifact_contract: ce-unified-plan/v1
product_contract_source: ce-plan-bootstrap
execution: code
---

# The 2.0 contract flip (exit 3, strict config, old ids) and Minitest --rails on the daemon by default - Plan

Planned by: Fable 5.2, effort high, 2026-11-29

Built by (20-D1, #244): Opus 5.5, effort high, 2026-12-02. 20-D2 (#245) is built later.

Suggested model and effort for the build: 20-D1 (#244) on Opus 5.5, `high`. 20-D2 (#245) on Opus 5.5, `medium`.
20-D1 changes the exit code of every run, and a wrong line gives a wrong exit code with no error. That is the "risky code" case for `high`.
20-D2 has one risky part, the lock signal. This plan gives its text, so `medium` is enough.

**Verdict: go for #244. Go for #245, after the by-id parity check in 20-D2 U5 shows 0 differences.**

## Goal Capsule

- **Group:** 20-D "The 2.0 contract flip" of the mutineer 2.0 run. Two pull requests, built one after the other: 20-D1 is #244, 20-D2 is #245.
- **Objective of 20-D1:** an untrustworthy run exits 3, a config mistake exits 2, an empty run fails, and an old-format mutant id matches nothing.
- **Objective of 20-D2:** a Minitest `--rails` run uses the daemon, the `reload` strategy and one worker per processor, with no flag. A run that cannot use the daemon stays in-process and says why.
- **Means:** each pull request starts from the `integration/v2.0` tree and applies its behaviours again as new commits (20-M Decision 3). No old hunk is resolved in place.
- **Authority:** this plan, then `AGENTS.md`, then `plans/20-M-merge-order-plan.md`, then the pull request bodies. Where this plan differs from 20-M or from a pull request, this plan wins. Each difference is in "Corrections to the earlier plans" and under "Decisions for David".
- **Depends on:** group 20-C (#335) merged into `integration/v2.0`, and `main` merged forward (merge rule 5). On 2026-11-29 `integration/v2.0` is at `1bec6cdb` and `main` is 4 commits ahead (#586, #592, #601, #605). If 20-C is not merged, do not build. Set 20-D to `waiting`.
- **Order inside the group:** #244 merges first. #245 starts from the `origin/integration/v2.0` that holds #244.
- **Drop rule:** 20-D1 ships whole. If the parity check of 20-D2 shows a difference, #245 stays open and is not merged. #244 is not held for it.
- **Who ships:** the builder updates each pull request. The orchestrator merges it into `integration/v2.0` (squash, title `feat!:`). No agent merges into `main`, tags, or releases. #244's body says not to tag `v2.0.0` before #245 merges. That stays true, and it is David's step.
- **Labels (both):** `enhancement`, `v2.0`, `breaking change`, `priority: high`, `risk: high`. All five labels exist.
- **Draft or ready:** `AGENTS.md` keeps a breaking change as a draft pull request for `main`. These two target `integration/v2.0`, so `RULES.md` builder rule 7 applies: keep the pull request, and mark it ready when the pre-PR gate passes on the head commit.
- **Size:** 20-D1 is large: about 300 changed lines in `lib/`, about 110 tests converted or added, 14 doc files. 20-D2 is medium: about 180 lines in `lib/`, about 45 tests, 12 doc files.

---

## Product Contract

### Summary

After 20-D1:

| Code | Meaning in 2.0 |
|---|---|
| `0` | The run is complete, and no gate failed. |
| `1` | The tests are too weak: the score is below `--threshold`, or `--baseline` found a regression. Also: `mutineer migrate` left an entry it could not map. |
| `2` | A usage error. New in 2.0: an unknown config key, an unknown operator in the file, a bad `ignore:` entry, a config file that is not a mapping, a baseline with no `summary.id_format`. |
| `3` | The run is not trustworthy: a red unmutated suite, a load or read failure, a daemon or worker database failure, another run that owns the files, an unexpected error, an empty run that is not expected, or an incomplete run under `--threshold` or `--baseline`. |

After 20-D2: `mutineer run app/models --rails` with Minitest tests runs on the daemon. `--no-daemon` gives the 1.x path.

### What changed since the pull requests were written

#244 and #245 branched on 2026-10-09 and were last pushed on 2026-10-17. Each claim of the 2026-10-08 plans (`docs/plans/2026-10-08-010-...`, `-011-...`, `-001-...`, `-005-...`, `-000-...`) was checked against `origin/integration/v2.0` at `1bec6cdb`.

| Claim in the older plan or pull request | Fact on 2026-11-29 |
|---|---|
| Plan 010 KTD3: the pull request sets `VERSION` to 2.0.0. | Not allowed (`RULES.md` rule 13, 20-M Decision 4). `lib/mutineer/version.rb` does not change. |
| Plan 010 KTD3: `release.yml` moves the floating major tag. | False now. The job prints the command, and a maintainer moves the tag (#350, #356). #244's edit of `release.yml` is not applied. |
| Plan 010 U3: write a new unmatched-ignore warning. | `main` has one: `CLI.unmatched_ignore_ids` and `CLI.warn_unmatched_ignores` (#377), with `summary.unmatched_ignores`. This plan changes it and does not add a second one. |
| #244: `mutineer migrate` must learn `ignore:` mappings. | `main` already rewrites them. Probe P1. #244's `lib/mutineer/migrate.rb` change is not applied. |
| #244: five error classes exit 3. | `CLI.run` now has six run rescues that exit 1, plus the last-resort rescue in `CLI.start` (#341), the output-filter failure, and `migrate`'s read failure: 9 `exit 1` statements in `lib/mutineer/cli.rb`. |
| #244: the constant `BECOMES_ERROR_IN_2_0` has 5 users. | It has 10: 7 in `lib/mutineer/config.rb`, 3 in `lib/mutineer/cli.rb`. `action.yml` has the same text once. |
| #244: an incomplete `--threshold` run exits 3. `--baseline` has no completeness rule. | #314 (20-A) added the rule to `--baseline` as exit 1. This plan makes it exit 3 (20-M Decision 6). |
| #244: an empty `--since` run always exits 0. | `CLI.warn_empty_run` now tells four cases apart (#381, #386). See KTD4. |
| Plan 011 R3 and #245: `--fail-fast` cannot run on the daemon. | False now. `--rails --daemon --fail-fast` runs with one worker and exits 0 (probe P5, and `test_fail_fast_jobs2_equals_fail_fast_jobs1`). See 20-D2 KTD2. |
| Plan 011 R4 and #245: an app with several databases falls back to the in-process path. | Replaced by 20-M Decision 7: one daemon worker. `DaemonBackend.worker_count_for` already does that, with `shared_databases` (1.8.0). |
| #245: `DaemonBackend.parallel_refused?` reads four phrases of error text. | Not applied. See 20-D2 KTD4 (a typed signal). |
| #245: the framework is detected again in one place (`CLI.autopair!`). | Two places now: `CLI.expand_tests!` (#380) and `CLI.autopair!`. |
| Plan 005: Rails `parallelize` is off in every mutant run. | True. `RailsRunEnv` sets `PARALLEL_WORKERS=1` for in-process, daemon and `--test-command` runs. |
| Plan 011 "Stop if": equal verdicts on three reference apps, one on PostgreSQL. | Not done. It is #284 (group 20-I). 20-M Decision 5 lets #245 merge into `integration/v2.0` after the by-id check of this plan. |

### Probes run for this plan

All probes ran on 2026-11-29 in a scratch worktree of `origin/integration/v2.0` at `1bec6cdb`. No file in the repository changed.

- **P1. `Migrate.rewrite` and the seven shapes of the #244 review threads.** A mapping with `reason` before `id` (block list, flow list, one flow item), an id of 16 hex digits, a flow mapping with `]` in a quoted reason, and `ignore:` written as one mapping. Each id that maps to one mutant is rewritten in place. Each mapping id that maps to two mutants is left and listed in `Outcome#split`. The 16-digit id is not changed. So threads T1, T2, T3, T10, T11, T26 and T27 of #244 are fixed on `integration/v2.0`.
- **P2. Parity of `--jobs 1` and `--jobs 4` on the fixture app.** 10 models of `test/fixtures/rails_app`, all 22 operators, `--rails --daemon`. 88 mutants, 0 differences by id. Commands in 20-D2 U5.
- **P3. In-process against the daemon on the same 88 mutants.** `--rails --no-daemon` (`redefine`) against `--rails --daemon --jobs 1` (`reload`): 4 differences. `OwnChainNote.before_save` is `ran_at_load` in-process and `survived` on the daemon. `StampedNote#stamp` is `no_coverage` in-process and `survived` on the daemon. Two mutants of `HelperChainNote.note_callbacks` are `ran_at_load` in-process and `unplaceable` on the daemon. The score is 68.4 in-process and 66.7 on the daemon. So the new default changes some verdicts. That is the `reload` strategy, which the `STABILITY.md` item names. It goes in the upgrade notes and on #284.
- **P4. Parity on the Fizzy sample.** The command of `rake fizzy:sample` with `--jobs 1` and with `--jobs 4`: 63 mutants, 0 differences by id.
- **P5. Flags.** `--rails --daemon --fail-fast` runs and exits 0. `--rails --test-command` exits 2. A plain `--rails --jobs 4` run prints the "forcing --jobs 1" warning and the "in Mutineer 2.0" notice.

Not run, read in the code only: thread T30 of #245 (an app with no ActiveRecord gets parallel workers and no isolation: `worker_count_for` returns the count when `databases` is nil), and thread T19 of #245 (the fixture's `test_helper.rb` loads `db/schema.rb` with `force: true`, so a role that does not own the tables cannot run the suite).

### The `STABILITY.md` "2.0 changes" list: who owns each item

| Item in the list | Owner |
|---|---|
| Strict operator names and config keys | 20-D1 U2 |
| Empty full scans fail | 20-D1 U3 |
| Exit code 3 | 20-D1 U1 |
| Old ids stop matching | 20-D1 U4 |
| JSON `schema_version` 2.0 | Done in 20-A (#314). 20-D1 U4 removes `summary.legacy_id_matches` inside the same 2.0. |
| `--baseline` fails an incomplete run | Done in 20-A. 20-D1 U1 changes its code from 1 to 3. |
| The `--baseline` score-drop check uses the exact counts | Done in 20-A. |
| The Action checks that a baseline run reports its completeness | Done in 20-A. |
| Parallel `--rails` by default, with the `reload` strategy | 20-D2 |
| Provisioning failure moves from exit 1 to exit 3 | 20-D1 U1 (daemon boot) and U5 (a worker database that fails in a mutant fork) |

Every item has an owner. No break in the list is without a group.
The list is short of items that other groups plan: #553, #406, #508 and #581 (20-E), #570 (20-J) and #335 (20-C). Each of those groups adds its own item. This plan adds the items for its own new breaks (20-D1 U6, 20-D2 U6).

### Scope Boundaries

Not built in this group:

- **`lib/mutineer/version.rb` and the release workflows.** No change (20-M Decisions 4 and 9).
- **RSpec on the daemon.** RSpec `--rails` stays in-process.
- **A verdict for the mutants that differ between `redefine` and `reload`** (probe P3). #284 owns strategy parity.
- **An exit code other than 0 for an ungated run with many no-verdict mutants.** 20-M Decision 14 keeps exit 0 with the stderr warning.
- **A probe that copies a SQLite worker file before the mutants run.** See 20-D2, "Limits left open".
- **The interim notice of #244** ("this release keeps `--rails` serial"). 20-D2 removes the 1.x notice. No release happens between the two merges.

### Corrections to the earlier plans

| Earlier text | This plan | Why |
|---|---|---|
| 20-M Decision 15: an old id in an `ignore:` mapping still suppresses, and a mapping that matches two mutants exits 2. | No old id matches, bare or in a mapping (20-D1 KTD3). | `STABILITY.md` says "old ids stop matching", with no exception. `mutineer migrate` rewrites mappings (probe P1). Two reviewers asked for it (threads T4 and T23 of #244). The code is smaller. |
| 20-M "20-D, part 2", Must keep 4: `--fail-fast` keeps the daemon off. | The default daemon stays on under `--fail-fast`, with one worker (20-D2 KTD2). | The daemon runs `--fail-fast` today. A flag that only stops the run early must not also change the strategy. |
| 20-M "20-D, part 1", Must keep 3: `migrate` exits 1 for a file it could not read. | A source that `migrate` cannot read or parse exits 3. An entry it cannot map stays exit 1. | Exit 1 from `migrate --dry-run` means "an entry is stale". A CI job must not read a broken source as that. |
| #244: a child exit status of 3 means "provisioning failed". | A marker on the cause line (20-D1 KTD5). | Code under test can call `exit!(3)`, and `literal_mutation` can make that call from `exit!(2)`. An exit status alone would end the run for one mutant. |
| #245: `ParallelUnavailable`, `remember_requested_strategy!`. | `WorkerDatabaseRefused`, raised by the daemon client and caught in the CLI. No strategy memory. | The error also covers a one-worker run, so "parallel" is the wrong word. A written `--strategy redefine` keeps the run in-process (20-D2 KTD2), so no strategy must be put back. |

---

## Planning Contract

### How each pull request branch is brought up to date

This is the recipe of 20-M ("How to bring a branch up to date", #244 and #245). It is the same for both parts. `<branch>` is `feat/v2-breaking-flip` for #244 and `feat/parallel-rails-default` for #245. `<old-base>` is `integration/010-v2-deps` for #244 and `integration/011-rails-deps` for #245.

1. Create a worktree at the latest `origin/integration/v2.0`, with a local branch named `<branch>`.
2. Save the old change outside the repository: `git diff origin/<old-base> origin/<branch> > <scratch>/<number>.patch`. It is the list of behaviours and tests, not text to apply. Check the size: 3,709 lines for #244 and 1,080 lines for #245.
3. Run `git merge -s ours origin/<branch> -m "chore: start #<number> again from integration/v2.0"`.
4. Check `git diff --quiet origin/integration/v2.0 HEAD`. It must exit 0: the tree equals `integration/v2.0`.
5. Try the push on a throwaway branch first: `git push origin HEAD:refs/heads/tmp/20-D-push-trial`, then delete that branch (the builder created it). 20-M did not run this step against GitHub.
6. Build the units as commits. Push with `git push origin HEAD:<branch>`. The old head is a parent of the merge commit, so the push is a fast-forward. Never force-push.
7. The pull request stays open. Its diff shows only the new commits.

### Rules for every unit

- Change a contract copy in the commit that makes it false. `rake docs:check` and `test/docs_contract_test.rb` fail a commit that forgets one.
- Each new method and constant has a YARD comment (`rake yard:strict`).
- Keep `Redaction.text` on every message that an exit path prints. No unit removes a call.
- Do not delete a test because it fails. Convert it to the 2.0 rule, or remove it when the behaviour it pins is gone, and list it in the pull request body.
- `CHANGELOG.md`: each entry goes under `## [Unreleased]`, in `### Changed`, and starts with `**Breaking:`. After a merge of `integration/v2.0`, check that no entry moved under a released heading.

---

# 20-D1: pull request #244, the contract flip

## Requirements (20-D1)

- R1. Each run failure in `CLI.run` exits 3: `SyntaxError`, `ParseError`, `SmokeCheckError`, `ConcurrentRunError`, `DaemonBootError`, `ProjectLoadError`. `CoverageFromError`, `ConfigError`, `ArgumentError` and `SystemCallError` stay exit 2.
- R2. The last-resort rescue in `CLI.start` and the output-filter failure exit 3.
- R3. `Reporter#exit_code` returns 3 for an incomplete run and 1 for a score below the threshold. It compares the exact score (`AggregateResult#meets_threshold?`, #306).
- R4. `--baseline`: an incomplete run exits 3. A regression exits 1. A run that is both exits 3.
- R5. The final code is the highest of the threshold code, the baseline code and the empty-run code.
- R6. An unknown key in `.mutineer.yml`, an unknown operator name in the file, a bad `ignore:` value or entry, and a config file that is not a YAML mapping exit 2. Each message names the bad name and, where one is close, the nearest known name.
- R7. A command-line `--operators` list still replaces the file's list. An unknown name in the replaced list warns and does not stop the run.
- R8. A run with zero mutants exits 3, unless `--allow-empty` is set, or the run is a `--since` run whose sources hold mutants and whose changes hold none.
- R9. No old-format id suppresses a mutant or matches a baseline survivor. `MutantId.legacy_for` stays, for `mutineer migrate` and for the warning of R10.
- R10. An `ignore:` entry that equals the old-format id of a mutant in the run, and matches no current id, prints one warning for each such entry. The warning names `mutineer migrate`. The entry is also in `summary.unmatched_ignores`. This holds under `--only` too: a hit on an old id is a fact about a mutant of the run, not a guess that the entry is stale.
- R11. A baseline with no `summary.id_format` exits 2 before the run starts.
- R12. `summary.legacy_id_matches` is gone from the JSON report. `Reporter::SCHEMA_VERSION` stays `"2.0"`. `summary.id_format` stays 2.
- R13. A worker database that fails in a mutant fork ends the run with exit 3, with or without a gate. An error inside a test body stays one `error` mutant.
- R14. The constant `BECOMES_ERROR_IN_2_0` and the phrase "becomes an error in Mutineer 2.0" are gone from `lib/` and `action.yml`.
- R15. Three guard tests stop a later sync from `main` from undoing the flip (U1, U4).
- R17. A stderr line that reports an incomplete run names exit 3. The `--help` text of `--threshold`, `--baseline`, `--allow-empty` and `migrate` names the 2.0 codes.
- R18. A dry run of a selection that a real run would fail as empty says so on stderr. Its own exit code does not change.
- R16. Every contract copy shows the table of "Summary": `README.md`, `STABILITY.md`, `docs/index.md`, `docs/json-schema.md`, `docs/agentic-coding.md`, `docs/agentic-coding.html`, `skills/mutineer/SKILL.md`, `docs/llms.txt`, `docs/ci.md`, `docs/cli.md`, `docs/results.md`, `action.yml`.

## Key Technical Decisions (20-D1)

- **KTD1. Change the exit statements in place. No table of error classes.** #244 added `RUN_EXIT`, `exit_for` and `fail_run`. `main` now has a different message for each class (`ProjectLoadError` prints a hint and, with `--verbose`, the backtrace). So each rescue keeps its own text and only its number changes. Guard test 2 replaces the table as the one place that proves the rule.
- **KTD2. One exit line.** In `CLI.execute`:

  ```ruby
  # Three checks. The highest code wins: 3 (the run is not trustworthy)
  # beats 1 (the tests are too weak). Usage (2) exits before this line.
  baseline_exit = if delta&.incomplete then 3
                  elsif delta&.regressed then 1
                  else 0
                  end
  empty_exit = aggregate.total.zero? && empty_run_fails?(config, extras, unpaired) ? 3 : 0
  exit [reporter.exit_code(threshold: config.threshold), baseline_exit, empty_exit].max
  ```

  And `Reporter#exit_code`:

  ```ruby
  return 0 if threshold.nil? || threshold <= 0
  return 3 if @agg.incomplete?

  score = @agg.mutation_score
  return 0 if score.nil? # pure no_coverage / ignored / empty: gate skipped

  @agg.meets_threshold?(threshold) ? 0 : 1
  ```

- **KTD3. No old id matches.** `JobPlan.collect_jobs` passes only the current id to `suppressed?` and `suppression_reason`. `Baseline#diff` matches on the current id only. `id_map` and `dropped_id_map` stay in the extras, because `Migrate.id_maps` and the warning of R10 read them. `legacy_ignore_matches` leaves the extras: the set of old ids is `id_map.values + dropped_id_map.values`.
- **KTD4. One function says why a run is empty.** `CLI.warn_empty_run` and the exit rule must not drift, so both read `CLI.empty_run_kind`:

  ```ruby
  # @return [Symbol] :unpaired, :unpaired_unknown, :since_no_changes or :no_mutants
  def self.empty_run_kind(config, extras, unpaired)
    return :unpaired if unpaired.each_value.sum { |count| count.is_a?(Integer) ? count : 0 }.positive?
    return :unpaired_unknown if unpaired.any? { |_file, count| count.nil? }
    return :since_no_changes if config.since && extras[:unscoped_mutants].to_i.positive?

    :no_mutants
  end

  def self.empty_run_fails?(config, extras, unpaired)
    !config.allow_empty && empty_run_kind(config, extras, unpaired) != :since_no_changes
  end
  ```

  `:unpaired` under `--since` counts only mutants on changed lines (`JobPlan.unpaired_counts`). So a pull request whose changed code has no paired test exits 3. That is 20-M Decision 16. 1.x did not warn about this case with the 2.0 phrase, so `STABILITY.md` and the upgrade notes name it.
- **KTD5. The worker database signal is a marker on the cause line.** `ChildCause` gets one constant, `WORKER_DB_FAILED = "worker database setup failed: "`. In `DaemonServer#run_mutant`, the child sets a local flag when `@worker_db&.after_fork` raises. The existing rescue then writes `ChildCause.write_text("#{ChildCause::WORKER_DB_FAILED}#{ChildCause.line(e)}")` in place of the plain cause, and still exits 2. The parent reads the cause as today. When the verdict is `error` and the cause starts with the marker, the reply's verdict is `worker_db_failed`. `DaemonClient#request` raises `DaemonBootError` with that cause. `wait_verdict` does not change. The marker line is the last line the child writes, and `ChildCause.read` returns the last line.
- **KTD6. A `disable-line` comment with an unknown operator still warns.** The mutant then runs, so the mistake shows as a survivor, never as a hidden mutant. `STABILITY.md` says so (thread T13).

## Implementation Units (20-D1)

Commit 0 is the merge commit of the recipe. Then one commit per unit, in this order.

### U1. Exit code 3

**Files:** `lib/mutineer/cli.rb`, `lib/mutineer/reporter.rb`, `lib/mutineer/external_backend.rb`, `lib/mutineer/daemon_client.rb`, `lib/mutineer/runner.rb`, `lib/mutineer/baseline.rb` (comments), `docs/fragments/contract.yml`, the files `rake docs:generate` writes, `rake/fizzy_sample.rb` (comment of `completed?`), `test/v2_contract_guard_test.rb` (new), `test/cli_test.rb`, `test/reporter_test.rb`, `test/baseline_test.rb`, `test/runner_external_test.rb`, `test/external_backend_test.rb`, `test/output_filter_test.rb`, `test/daemon_worker_db_test.rb`, `test/daemon_redaction_test.rb`, `test/daemon_backend_contract_test.rb`, `test/daemon_postgres_test.rb`, `test/daemon_mysql_test.rb`, `test/docs_contract_test.rb`, `test/fixtures/action_harness.sh`, `test/action_harness_test.rb`.

1. In `CLI.run`, change `exit 1` to `exit 3` in the six rescues of R1. In `CLI.start`, change it in the last-resort rescue and after `OutputFilter.install` returns `:failed`. In `CLI.migrate`, change it in `rescue Mutineer::ParseError` (D3).
2. Rewrite the "Exit codes" comment at the top of `class CLI` to the table of "Summary". Fix each comment that says "exit 1" for a run failure: `SmokeCheckError`, `DaemonBootError`, `ProjectLoadError`, and `Runner.execute` ("a boot failure (exit 1)").
3. Apply KTD2 in `CLI.execute` and `Reporter#exit_code`. `empty_exit` arrives in U3: in this commit the line is `exit [reporter.exit_code(threshold: config.threshold), baseline_exit].max`.
4. In `BANNER`: `--threshold FLOAT    Fail (exit 1) when score < FLOAT (default: 0 = off); an incomplete run exits 3`. For `--baseline`: keep "Fail (exit 1) on NEW survivors or a score drop", and change the end to "an incomplete run exits 3". For `migrate`: "exits 1 for a miss, and 3 for a source it cannot read". Keep the sentence about `run` ("run warns and still exits 0"): it stays true for a stale entry.
5. In `Reporter#report`, the two stderr lines for an incomplete run name the code. The local `fails` becomes `"the #{gates.first} gate fails (exit 3)"`, and for two gates `"the #{gates.join(' and ')} gates fail (exit 3)"`. Fix the two comments "a run that exits 1" (in `#report` and `#verdict`). The `FAILED:` lines of the human report do not change.
6. Edit `docs/fragments/contract.yml`: `exit_codes` gets the four rows of "Summary". Row 3 lists each cause, says "under `--threshold` or `--baseline`" for the two completeness cases, and names `--allow-empty` (threads T7, T17). Row 2 names unknown operators and config keys (T20). Row 1 names the `migrate` case (T12). `threshold_readme` and `threshold_action` say: exit 1 below the value, exit 3 for an incomplete run (T6, T9). `exit_code_action` lists 0, 1, 2 and 3. Run `bundle exec rake docs:generate`.
7. `rake/fizzy_sample.rb`, `completed?`: keep `[0, 1]`. Change the comment to "Exit 2 is a usage or config error, and exit 3 is a run that is not trustworthy."
8. Guard tests, in `test/v2_contract_guard_test.rb`. A comment at the top says: "Temporary. Group 20-I (#284) removes this file when `integration/v2.0` goes to `main`."
   - `test_cli_has_no_bare_exit_one_statement`: no line of `lib/mutineer/cli.rb` matches `/^\s*exit\(?\s*1\)?\s*(?:#.*)?$/`. After this unit, the only way to exit 1 is the gate line and `migrate`'s `exit(... ? 0 : 1)`. The test finds a 1.x rescue that a sync brings back (each of them is a bare `exit 1`). It does not find `exit 1 if ...` or `exit(code)`: say so in its comment.
   - `test_schema_version_is_major_two`: `Reporter::SCHEMA_VERSION` matches `/\A2\./`.
9. Tests. Convert each test that expects exit 1 for a run failure to exit 3, and rename it. Known ones: `test_failing_clean_suite_exits_one_not_perfect_score`, `test_unexpected_error_is_redacted_and_exits_1`, `test_unexpected_script_error_is_redacted_and_exits_1`, `test_syntax_error_source_is_handled_cleanly`, `test_baseline_exits_one_when_every_baseline_survivor_errors` (all in `test/cli_test.rb`), `test_a_role_without_createdb_stops_and_names_the_permission` and the lock tests in `test/daemon_postgres_test.rb` and `test/daemon_mysql_test.rb`. Find the rest with `grep -n "assert_equal 1," test/*.rb` (about 120 lines in 14 files; most are test-command child codes or release workflow steps and do not change). Rule: a score below the threshold and a baseline regression stay 1. Every other run result that was 1 is 3.
10. New tests:
    - `test_incomplete_and_regressed_baseline_run_exits_three` (`test/cli_test.rb`).
    - `test_the_gate_compares_the_unrounded_score` stays green with no edit (20-M Must add 4).
    - `test_exit_code_is_three_for_an_incomplete_run_and_one_below_the_threshold` (`test/reporter_test.rb`): both branches of KTD2 on hand-built aggregates. The incomplete case also asserts "(exit 3)" in the stderr line (R17).
    - `test_help_names_the_2_0_exit_codes` (`test/cli_test.rb`): the four help lines of R17. The `--allow-empty` line arrives in U3, so that assertion is added there.
    - `test_migrate_exits_three_when_a_source_cannot_be_parsed` (`test/cli_test.rb`).
    - `test/fixtures/action_harness.sh`: one new case with `STUB_EXIT=3`. It checks `exit-code=3` in the output file and that the step exits 3.

### U2. Strict config

**Files:** `lib/mutineer/config.rb`, `test/config_test.rb`, `test/cli_test.rb`.

1. `Config.from_file`: an unknown key raises `ConfigError`: `"#{name}: unknown config key #{ks.inspect}#{Mutineer.did_you_mean(ks, KNOWN_KEYS)} (known: #{KNOWN_KEYS.join(', ')})"`.
2. `Config.from_file`: a file that is not a YAML mapping raises `ConfigError`: `"#{name}: expected a YAML mapping of keys to values"` (D5). An empty file still gives `{}`.
3. `Config.filter_operators(names, file_name, strict:)`. `from_file` passes `strict: !defer_operators`. With `strict`, an unknown name raises `ConfigError`: `"#{file_name}: unknown operator #{n.inspect}#{Mutineer.did_you_mean(n, known)} (known: #{known.join(', ')})"`. Without it, the name is dropped with the 1.x warning, and the end of the text changes from "ignored, and this becomes an error in Mutineer 2.0" to "not used: --operators replaces this list".
4. `Config.parse_ignore_list` and `Config.ignore_mapping`: each of the five `warn` sites raises `ConfigError` with the same text up to the semicolon: "ignore in X must be a list", "ignore entry N in X is not an id or a mapping", "... has unknown key K" (add the `did_you_mean` hint for `id` and `reason`), "... has no id", "... reason must be text". `ignore_mapping` then always returns an id. Fix its `@return` and add `@raise`.
5. Do not add `ignore_mapped_ids` (KTD3).
6. `CLI.start` already maps `ConfigError` from `Config.from_file` to exit 2. No CLI change. The Action calls `mutineer config` with stderr closed and reads a failure as "older CLI" (`action.yml`, the cache folder step). A strict config error takes that branch. Check that the run step then still exits 2 with the CLI message, and write the result in the pull request body. Do not change that Bash ("Shell passes values").
7. Tests: the 5 config tests that #244 converts, plus `test_from_file_rejects_a_file_that_is_not_a_mapping`, `test_ignore_that_is_not_a_list_is_an_error`, `test_ignore_entry_that_is_not_an_id_or_a_mapping_is_an_error`, `test_ignore_mapping_reason_that_is_not_text_is_an_error` (one per raise site: "Cover the siblings"). In `test/cli_test.rb`: `test_unknown_config_key_exits_two`, `test_unknown_operator_in_the_config_file_exits_two`, `test_unknown_ignore_mapping_key_exits_two`, and `test_operators_flag_replaces_a_file_list_with_an_unknown_name` (exit 0, one warning).

### U3. Empty runs

**Files:** `lib/mutineer/cli.rb`, `test/cli_test.rb`.

1. Add `CLI.empty_run_kind` and `CLI.empty_run_fails?` (KTD4). Add `empty_exit` to the exit line (KTD2).
2. `CLI.warn_empty_run` branches on `empty_run_kind`. Texts:
   - `:no_mutants`, when the run fails: `"mutineer: no mutants were generated. #{cause} The run exits 3. Pass --allow-empty (or allow_empty: true) if an empty run is expected."` With `--allow-empty` it prints nothing, as today.
   - `:unpaired` and `:unpaired_unknown`: the text of today. When the run fails, add `" The run exits 3. Pass --allow-empty (or allow_empty: true) if that is expected."`
   - `:since_no_changes`: `"mutineer: nothing to test in the changes since #{config.since}"`, as today.
3. Fix the method comment: remove "which 2.0 fails". In `BANNER`, `--allow-empty` becomes "A run with no mutants is expected; do not fail (exit 3) or warn".
4. `CLI.dry_run` keeps its exit code (R18). It prints one stderr line when the real run of the same selection would fail as empty, by the rule of the real run. For that: keep the third value of `JobPlan.scope_since` in `extras[:unscoped_mutants]`, as the two backends do. Then take the jobs and the ignored results that are not in an unpaired source. `dry_run_unpaired_clause` already finds those sources with `convention_pairs` when no `--test` is given: share that lookup. When that set is empty, build the `unpaired` hash (file => count of jobs in it) and call `empty_run_fails?(config, extras, unpaired)`. When it is true, print `"mutineer: a run of this selection generates no mutants and exits 3. Pass --allow-empty (or allow_empty: true) if an empty run is expected."`, or for the kind `:unpaired` the `:unpaired` text of step 2. A selection whose mutants are all ignored is not empty in a real run (`AggregateResult#total` counts them), so it prints nothing.
5. Tests, all in `test/cli_test.rb`: `test_empty_full_scan_exits_three_unless_allow_empty` (replaces `test_empty_full_scan_warns_unless_allow_empty`), `test_since_run_whose_sources_hold_no_mutants_exits_three` (replaces `test_since_run_with_no_candidates_before_scoping_still_warns`; threads T5, T28), `test_empty_since_run_says_nothing_changed_and_does_not_warn` stays and asserts exit 0, `test_empty_run_with_only_unpaired_mutants_exits_three_unless_allow_empty` (full scan and `--since`), `test_only_that_matches_no_method_exits_three`, `test_dry_run_of_an_empty_selection_says_the_run_exits_three` ("Cover the siblings"): three cases, each with a dry run and a real run of the same selection. No mutants at all: the dry run prints the line and the real run exits 3. Each mutant in `ignore:`: no line, and the real run exits 0. Each candidate in a source with no paired test: the `:unpaired` line, and the real run exits 3. The dry run exits as before in each case. Each test asserts the stderr text and the code ("Assert the mechanism").

### U4. Old ids stop matching

**Files:** `lib/mutineer/job_plan.rb`, `lib/mutineer/cli.rb`, `lib/mutineer/reporter.rb`, `lib/mutineer/baseline.rb`, `lib/mutineer/runner.rb` (comment), `lib/mutineer/mutant_id.rb` (comment), `lib/mutineer/config.rb` (the constant), `action.yml`, `rake/fizzy_sample.rb`, `rake/fizzy_sample.json`, `docs/json-schema.md`, `docs/results.md`, `test/v2_contract_guard_test.rb`, `test/baseline_test.rb`, `test/cli_test.rb`, `test/equivalent_mutant_test.rb`, `test/json_reporter_test.rb`, `test/daemon_backend_contract_test.rb`, `test/runner_test.rb`, `test/fizzy_sample_test.rb`, `test/fixtures/action_harness.sh`, `test/action_harness_test.rb`.

1. `JobPlan.collect_jobs`: `suppressed?(mutation.operator, lines[i], id, disabled, ignore_set)` and the same for `suppression_reason`. Remove `legacy_ignore_matches` from the method, from its return value and from its comment. Keep every other extra (20-M Must add 8).
2. `JobPlan.unpaired_counts`: remove `legacy_ignore_matches` from the third element.
3. `CLI.unmatched_ignore_ids`: `known` holds the new ids only (the keys of `id_map` and `dropped_id_map`). So an old id is now unmatched. Under `--only` the method returns today `[]`. Change that: it returns the entries that are in `old_ids` (step 4) and in no new id. A stale-entry claim stays off under `--only`. Each copy of the old rule ("empty under `--only`") changes to: under `--only` the list holds only old-format ids that hit a mutant of the run. The copies: the `summary.unmatched_ignores` row and the dry-run paragraph of `docs/json-schema.md`, two places in `docs/results.md` (the paragraph before the table, and the table row), the comments of `CLI.execute`, `CLI.unmatched_ignore_ids` and `CLI.warn_unmatched_ignores`, and the two comments of `Reporter#report` and `Reporter#json_report`. Find them with `grep -rn -i "under .--only\|--only. leaves" docs lib`.
4. `CLI.warn_unmatched_ignores(ids, old_ids)`. `old_ids` is the set of values of the same two maps. One warning for each id, as today. For an id in `old_ids`: `"[mutineer] ignore entry #{id} is an old-format id. Mutineer 2.0 does not match old ids, so the mutants it ignored now run. Run `mutineer migrate` with the sources and --operators of this run to rewrite it."` For any other id: the #377 text of today. `CLI.execute` and `CLI.dry_run` pass the set.
5. Delete `CLI.merged_legacy_matches`, `CLI.warn_legacy_ignore_matches`, `CLI.warn_legacy_baseline` and their callers. Delete the `legacy_id_matches` argument of `Reporter#report` and `Reporter#json_report`, and the key in the summary.
6. `Baseline.load`: after the `scoped` check, `raise ConfigError, "#{path} has no summary.id_format, so it stores old-format ids, which Mutineer 2.0 does not match. Generate a new baseline with --format json."` unless `doc.dig("summary", "id_format")`. `CLI.preflight_baseline!` already maps it to exit 2 before the run.
7. `Baseline#diff`: remove the `id_map:` argument, `@id_format`, `legacy`, `baseline_pairs`, `foreign`, `foreign_ids`, `legacy_pair`, `legacy_matches`, and `Delta#legacy_matches`. `match_index` keeps the `:id` index only, and `stored_match` reads it. Keep `partial:`, `sources:`, `operators:`, `project_root:`, `absent_status` and the `foreign_path` label (#343): they do not use old ids. Delete `foreign_file?` if nothing calls it. Group 20-J changes `Baseline#diff` after this unit: it starts from this signature.
8. Delete `Mutineer::BECOMES_ERROR_IN_2_0` in `lib/mutineer/config.rb`. U2, U3 and this unit removed its 10 users.
9. `action.yml`: delete the "Old-format ids" `jq` block and its fallback line, and remove "and the old-format mutant id annotation" from the `jq not found` notice. This is a deletion, so the "Shell passes values" rule holds.
10. `rake/fizzy_sample.rb`: `NESTED = %w[declined_by_operator].freeze`. Run `bundle exec rake fizzy:sample` on the committed head. The only failures must be `legacy_id_matches.ignore: missing from the report` and `legacy_id_matches.baseline: missing from the report`. Then run `bundle exec rake fizzy:record` and commit `rake/fizzy_sample.json`. If Fizzy cannot run on the build machine, delete those two lines from the JSON file by hand and say so in the pull request body.
11. `docs/json-schema.md`: remove the `legacy_id_matches` row. In the "Schema `2.0`" notes add: "`summary.legacy_id_matches` is removed. A baseline with no `summary.id_format` exits 2." `docs/results.md`: change "Old ids work until 2.0, with warnings" to the 2.0 rule, and change "`run` warns about the same kind of entry and still exits 0" only if it is false after this unit (it stays true).
12. Guard test 1, `test_the_2_0_phrase_is_gone`: no file under `lib/` and not `action.yml` matches `/becomes an error in mutineer 2\.0/i` or `/BECOMES_ERROR_IN_2_0/`.
13. Tests: see "The 51 tests of #244". New: `test_only_run_still_warns_about_an_old_ignore_id` (`test/cli_test.rb`, R10). Also convert the tests `main` added that use old-format baselines or old ignore ids: `test_partial_run_matches_verified_fixes_in_an_old_format_baseline`, `test_old_format_baseline_errored_survivor_is_unverified` (`test/baseline_test.rb`), `test_collect_jobs_reports_an_old_format_entry_for_a_dropped_copy` (`test/runner_test.rb`: the entry now gets the old-id warning and suppresses nothing), `test_dry_run_with_since_prints_the_same_legacy_warnings` (becomes: a dry run and a real run print the same old-id warning). Keep `test_id_map_maps_every_new_id_to_its_legacy_id` and `test_legacy_for_reproduces_the_old_format`: `migrate` needs both.

### U5. A worker database failure ends the run

**Files:** `lib/mutineer/child_cause.rb`, `lib/mutineer/daemon_server.rb`, `lib/mutineer/daemon_client.rb`, `lib/mutineer/rails_worker_db.rb` (comments), `test/child_cause_test.rb`, `test/daemon_provision_test.rb` (new), `test/daemon_worker_db_test.rb`.

1. `ChildCause::WORKER_DB_FAILED` (KTD5), with a comment that names its one writer and its one reader.
2. `DaemonServer#run_mutant`: wrap only the `@worker_db&.after_fork(...)` call in `begin ... rescue Exception; setup_failed = true; raise; end`. In the existing rescue, write the marker line when `setup_failed`, else the cause of today. The exit code stays 2.
3. In the parent: read the cause as today. `reply["verdict"] = "worker_db_failed"` when the verdict is `error` and the cause starts with the marker. The cause goes in `reply["details"]`.
4. `DaemonClient#request`: when the reply's verdict is `worker_db_failed`, `raise DaemonBootError, reply["details"]`. Add `@raise` to the comment. `DaemonBackend.run_serial` and `run_parallel` already end the run on that error, and `CLI.run` exits 3 (U1).
5. Fix the protocol comment at the top of `DaemonServer` (the verdict list) and the comments in `RailsWorkerDb` that say a routing failure "is scored `error`". Scope them to mutant forks: a coverage capture fork also calls `after_fork`, and its failure is a failed capture, not this signal (thread T22).
6. Tests:
   - `test_a_worker_db_failed_reply_ends_the_run` (`test/daemon_provision_test.rb`, zero-dependency suite): a `DaemonClient` with a stubbed `read_line`, as #244 wrote it. It asserts `DaemonBootError` and the message.
   - `test_marker_line_round_trips` (`test/child_cause_test.rb`): `write_text` with the marker, then `read`.
   - `test_a_worker_database_that_fails_in_a_mutant_fork_ends_the_run` (`test/daemon_worker_db_test.rb`, runs under `rake test:daemon`). Use two workers and make slot 1 fail: create a directory at the path of the slot 1 worker file before the run. Assert that `Runner.execute` raises `DaemonBootError`, that the message starts with the marker and names the file, and that no result was returned. If SQLite opens that path with no error, use a `require_paths` file that makes `RailsWorkerDb.after_fork` raise for slot 1.
   - `test_in_test_database_error_is_error_not_killed` (`test/daemon_client_test.rb`, #296) stays green with no edit: an error inside a test body is still one `error` mutant.
   - `test_exit_status_three_from_code_under_test_is_one_errored_mutant` (`test/daemon_worker_db_test.rb`): a mutant whose test calls `exit!(3)` scores `error`, and the run goes on. This is the case KTD5 exists for.

### U6. Docs, decisions, the release test, the plan copy

**Files:** `README.md`, `STABILITY.md`, `CHANGELOG.md`, `docs/ci.md`, `docs/cli.md`, `docs/results.md`, `docs/json-schema.md`, `docs/rails-setup.md`, `docs/llms.txt`, `docs/agentic-coding.md`, `docs/agentic-coding.html`, `skills/mutineer/SKILL.md`, `action.yml` (descriptions), `.expectation-fit/decisions/cli-contract-and-exit-codes.md`, `.expectation-fit/decisions/json-schema-and-baseline.md`, `test/release_workflow_test.rb`, `test/docs_contract_test.rb`, `docs/plans/2026-11-29-244-245-feat-v2-contract-flip-and-rails-daemon-default-plan.md` (copy of this file).

0. Sweep first. `rake docs:generate` writes only the contract blocks. Find each hand-written copy: `grep -rn -i "exit 1\|exits 1\|exit code\|legacy_id_matches\|unmatched_ignores\|old-format\|old id" README.md STABILITY.md action.yml docs/*.md docs/*.html docs/llms.txt skills/`. Fix each sentence this part made false. Known copies: the `baseline` input text of `action.yml` ("or an incomplete run" is now exit 3), the `regressed` and `incomplete` rows and the sentence after the baseline table in `docs/json-schema.md`, the baseline paragraph of `skills/mutineer/SKILL.md`, the two `summary.legacy_id_matches` rows of `docs/results.md`, and the "Concurrent runs" row of `docs/rails-setup.md` if it names exit 1.
1. `STABILITY.md`. The exit-code block comes from `rake docs:generate`. Change "`0`, `1`, and `2`" to "`0`, `1`, `2`, and `3`" and remove "Exit code 3 does not exist in 1.x." In "2.0 changes", add to each item of this part one line: "Built on `integration/v2.0`." Then add the detail the list lacks:
   - Strict names: also a bad `ignore:` value or entry, and a config file that is not a mapping. An unknown operator in a `# mutineer:disable-line` comment still warns (T13).
   - Empty runs: the rule of KTD4, with the `--since` case of a changed source that has no paired test.
   - Exit code 3: the table of "Summary". An ungated run with many no-verdict mutants exits 0 and warns (20-M Decision 14).
   - Old ids: no old id matches, also in a mapping. A baseline with no `summary.id_format` exits 2.
   - `--baseline` fails an incomplete run: "In 2.0 it exits 3."
   - `mutineer migrate`: a source it cannot read exits 3. An entry it cannot map exits 1.
   - One line: "Issue #284 is the gate for the 2.0 release."
2. `CHANGELOG.md`, under `## [Unreleased]`, `### Changed`: one breaking entry for each of U1 to U5, in the style of the entries that are there (a bold first sentence that starts with "Breaking:", or "Breaking (Action):" for the Action, and the pull request number). The U2 entry names each rejected `ignore:` form (thread T16). Change the #283 entry of 20-A from "`--baseline` exits 1" to "exits 3". Add one ordered list, "Upgrade from 1.x", as the first block of `[Unreleased]`. It is the one home of the upgrade path: `STABILITY.md` and `docs/ci.md` link to it. Check `release-pr.yml` and its tests first: if the release notes step needs each line under a `###` heading, give the list the heading `### Upgrade from 1.x`. The list, in this order:
   1. On the last 1.x release, make each run free of the warnings that say "becomes an error in Mutineer 2.0": unknown config keys, unknown operators, bad `ignore:` entries, empty runs. One more warning has no such phrase and is an error in 2.0: "expected a YAML mapping of keys to values".
   2. Still on 1.x, or on 2.0: run `mutineer migrate` with the sources and `--operators` of a full run. It rewrites old-format `ignore:` ids. In 2.0 an old id ignores nothing.
   3. Make a new baseline with `--format json` if the old one has no `summary.id_format` (a report of Mutineer 1.3 or older).
   4. Where an empty run is expected, pass `--allow-empty`. Action users pass `extra-args: --allow-empty`. New, with no 1.x warning: a `--since` run whose changed code is only in sources with no paired test exits 3.
   5. In CI scripts, handle exit 3. It means the run is not trustworthy. Exit 1 now means only that the tests are too weak.
   6. A worker database that cannot be set up stops the run with exit 3. It no longer scores `error` mutants.
   7. Gone: `summary.legacy_id_matches` in the JSON report, and the old-id annotation of the Action.
3. `docs/llms.txt`: "0 pass / 1 tests too weak or baseline regression / 2 usage / 3 untrustworthy run" (T18). `skills/mutineer/SKILL.md` and `docs/agentic-coding.md`: the empty-run paragraph says exit 3 unless `--allow-empty`, and keeps "did you mean" in the list of stderr hints (T21). `docs/ci.md` line "exit 1 on NEW survivors, a score drop, or an incomplete run": the incomplete run is exit 3. `docs/ci.md`, the Action section: one sentence that a pull request run uses `--since`, that the rule of KTD4 applies to it, and that `extra-args: --allow-empty` turns the empty-run failure off.
4. `.expectation-fit/decisions/`: rewrite "Project Load Exit Codes" (a load failure exits 3), "Old-ID Warning Match Condition" (an old id warns when it equals the old-format id of a mutant in the run, and it matches nothing), "Baseline Report Compatibility" (a saved full-run report with `summary.id_format` stays valid; one without it exits 2). Delete "Same-File Legacy Baseline Matching". Add two lines: "Exit 3 Means Untrustworthy" (the rule of U1 step 9) and "Worker Database Marker" (KTD5: the signal is the marker, never an exit status). Read every other line in that folder that names an exit code and fix the ones this part made false.
5. `test/release_workflow_test.rb`: `test_floating_tag_command_for_the_first_v2_release`: `run_floating_tag("v2.0.0", tags: %w[v1.11.0 v2.0.0])` prints the command that moves `v2`, and does not name `v1`. No workflow file changes. If the printed text is wrong, that is a defect of `release.yml`: file an issue (`bug`, `github_actions`, `priority: high`, `risk: medium`, `v2.0`) and leave the test out.
6. `test/docs_contract_test.rb`: `test_stability_lists_every_readme_exit_code` must see four codes. Adapt it if it counts three.
7. Copy this plan into `docs/plans/` (`RULES.md` rule 14).

## The 51 tests of #244

"Port" means: write the test again on the `integration/v2.0` helpers, with the same assertion. The pull request body carries this table with the final names.

| File | Test of #244 | Result |
|---|---|---|
| `baseline_test.rb` | `test_load_rejects_a_baseline_with_no_id_format` | Port (U4) |
| `cli_test.rb` | `test_baseline_without_id_format_exits_two` | Port (U4) |
| | `test_empty_full_scan_exits_three_unless_allow_empty` | Port (U3) |
| | `test_unknown_config_key_exits_two`, `test_unknown_ignore_mapping_key_exits_two`, `test_unknown_operator_in_the_config_file_exits_two` | Port (U2) |
| | `test_old_format_ignore_entry_does_not_suppress_and_warns`, `test_unmatched_ignore_warning_still_names_a_bare_old_id`, `test_fail_fast_still_warns_about_a_bare_old_ignore_id` | Port with the text of U4 step 4 |
| | `test_fail_fast_does_not_warn_about_an_ignore_id_it_did_not_run` | Port. `main` matches before the run, so it passes with no code. |
| | `test_migrate_then_run_ignores_the_mutant_the_old_id_did_not`, `test_migrate_rewrites_an_ignore_mapping_and_the_run_still_ignores_it` | Port (U4) |
| | `test_an_old_ignore_mapping_suppresses_and_does_not_warn` | Replaced by `test_an_old_ignore_mapping_suppresses_nothing_and_warns` (KTD3) |
| | `test_unmatched_ignore_warning_skips_a_mapping_that_matches_an_old_id` | Dropped (KTD3). The test above covers the mapping. |
| | `test_unmatched_ignore_warning_names_the_id_and_migrate` | Replaced: an id that is no old id keeps the #377 text and does not name `migrate` |
| | `test_since_run_does_not_warn_about_an_unmatched_ignore_id`, `test_unmatched_ignore_warning_skips_a_since_run` | Dropped. `main` matches before `--since` narrows (#377), and its own tests cover that. |
| | `test_since_run_with_no_candidates_before_scoping_stays_a_success` | Replaced by `test_since_run_whose_sources_hold_no_mutants_exits_three` (U3) |
| | `test_help_keeps_rails_serial_unless_daemon` | Dropped. 20-D2 writes the help text. |
| `config_test.rb` | `test_deferred_operators_drop_unknown_names`, `test_from_file_rejects_an_unknown_key`, `test_from_file_rejects_an_unknown_operator_among_known_ones`, `test_ignore_mapping_unknown_key_is_an_error`, `test_ignore_mapping_without_an_id_is_an_error`, `test_unknown_key_error_suggests_a_close_key`, `test_unknown_operator_error_suggests_a_close_name` | Port (U2) |
| | `test_minitest_rails_without_daemon_prints_the_serial_notice_once`, `test_no_rails_notice_when_the_user_chose_or_cannot_use_the_daemon`, `test_rails_notice_fires_whatever_jobs_the_user_wrote` | Dropped. The three `2_0_notice` tests stay until 20-D2 removes them. |
| `daemon_backend_contract_test.rb` | `test_backends_carry_the_collect_jobs_ids_and_id_map` | Port (U4) |
| `daemon_provision_test.rb` | `test_a_provision_failed_reply_ends_the_run` | Port as `test_a_worker_db_failed_reply_ends_the_run` (U5) |
| | `test_a_worker_database_failure_exits_3_when_the_threshold_is_off` | Replaced by the `rake test:daemon` test of U5. Its fake `ActiveRecord::Base` boot file now fails at boot, before a mutant runs. |
| `docs_contract_test.rb` | `test_run_errors_exit_three` | Replaced by guard test `test_cli_has_no_bare_exit_one_statement` and the converted CLI tests |
| `equivalent_mutant_test.rb` | `test_entry_matching_nothing_suppresses_nothing`, `test_new_format_entry_suppresses_one_mutant`, `test_old_format_entry_suppresses_nothing`, `test_old_id_does_not_ignore_either_colliding_declaration`, `test_a_mapping_id_that_is_already_current_does_not_suppress_the_other_file` | Port (U4) |
| | `test_an_old_mapping_id_suppresses_both_colliding_mutants` | Replaced by `test_an_old_mapping_id_suppresses_neither_colliding_mutant` (KTD3) |
| `json_reporter_test.rb` | `test_summary_records_the_id_format_and_omits_legacy_matches` | Port (U4) |
| `migrate_test.rb` | 10 mapping tests | Dropped: `main` has its own code and tests. Port one only where `test/migrate_test.rb` has no test for that shape. Probe P1 shows the 7 shapes work. |
| `release_workflow_test.rb` | `test_v2_tag_moves_v2_and_leaves_v1` | Replaced by `test_floating_tag_command_for_the_first_v2_release` (U6) |

Of the 38 tests #244 removes, 37 still exist on `integration/v2.0` (`test_hash_entry_is_left_untouched` is gone). 20-D1 converts or removes 34. The 3 `rails_2_0_notice` tests in `test/config_test.rb` stay for 20-D2.

## The 28 open review threads of #244

Read them in the order of `gh api graphql` (`reviewThreads(first:100)`, `isResolved: false`). Each thread gets a reply that starts with `**Claude:**` and names the commit, before the merge.

| # | Place, reviewer | Finding | Class | Action |
|---|---|---|---|---|
| T1 | `migrate.rb:204`, cubic | A flow-list fallback rewrites every hex token in a mapping. | Fixed on `integration/v2.0` | Reply: #244's `migrate.rb` change is not applied. `main`'s `Migrate.rewrite` handles it (probe P1). |
| T2 | `migrate.rb:253`, cubic | A one-line mapping with `reason` first is not rewritten. | Fixed | Same reply |
| T3 | `migrate.rb:83`, cubic | The regex matches the first 12 digits of a longer id. | Fixed | Same reply |
| T4 | `config.rb:431`, cubic | A mapping still matches an old id. | Valid | KTD3, U4 |
| T5 | `cli.rb:680`, cubic | A `--since` run passes when the sources hold no mutant at all. | Valid | KTD4, U3 |
| T6 | `action.yml:38`, cubic | The `threshold` text names only one exit 3 case. | Valid | U1 step 6 |
| T7 | `agentic-coding.md:155`, cubic | The exit 3 row lacks "with a threshold" and one case. | Valid | U1 step 6 |
| T8 | `README.md:93`, cubic | A follow-up step in an example never runs. | Obsolete | The example is not written. The Action already fails the job on any code that is not 0. |
| T9 | `docs/index.md:80`, cubic | The `--threshold` row says an incomplete run exits 1. | Valid | U1 step 6 |
| T10 | `migrate.rb:201`, cubic | A `]` in a quoted reason breaks a flow mapping. | Fixed | As T1 |
| T11 | `migrate.rb:286`, cubic | `ignore:` written as one mapping is not rewritten. | Fixed | As T1 |
| T12 | `STABILITY.md:29`, cubic | The exit 1 row leaves out `migrate`. | Valid | U1 step 6, U6 |
| T13 | `STABILITY.md:62`, cubic | An unknown operator in a `disable-line` comment only warns. | Valid | KTD6: the docs say so |
| T14 | `cli.rb:625`, cubic | A narrowed run warns for each entry outside it. | Obsolete | `main`'s #377 code replaced that method. The `migrate` hint prints only for a real old id (U4 step 4). |
| T15 | `cli.rb:26`, cubic | `migrate` exits 1 on a `ParseError`. | Valid | U1 step 1 (D3) |
| T16 | `config.rb:415`, cubic | The changelog does not name the rejected `ignore:` forms. | Valid | U6 step 2 |
| T17 | `json-schema.md:199`, cubic | The exit 3 row lacks `--allow-empty` and the `--since` case. | Valid | U1 step 6 |
| T18 | `llms.txt:18`, cubic | Exit 1 also covers a baseline regression. | Valid | U6 step 3 |
| T19 | `CHANGELOG.md:65`, cubic | The `2.0.0` heading is too early. | Obsolete | Each entry is under `[Unreleased]`. |
| T20 | `SKILL.md:66`, cubic | The exit 2 row leaves out unknown operators. | Valid | U1 step 6 |
| T21 | `SKILL.md:57`, cubic | "did you mean" hints left the list. | Valid | U6 step 3 |
| T22 | `rails_worker_db.rb:24`, cubic | The comment overstates `after_fork`: capture forks call it too. | Valid | U5 step 5, and limit L2 |
| T23 | `job_plan.rb:87`, OpenCodeReview | As T4. | Valid | KTD3, U4 |
| T24 | `cli.rb:306`, OpenCodeReview | An unexpected error still exits 1. | Valid | U1 step 1 (the last-resort rescue) |
| T25 | `cli.rb:695`, OpenCodeReview | As T14. | Obsolete | As T14 |
| T26 | `migrate.rb:198`, OpenCodeReview | As T2. | Fixed | As T1 |
| T27 | `migrate.rb:83`, OpenCodeReview | As T3. | Fixed | As T1 |
| T28 | `cli.rb:662`, OpenCodeReview | As T5. | Valid | KTD4, U3 |

17 valid, 4 obsolete, 7 fixed on `integration/v2.0`.

## Decisions for David (20-D1)

The run takes each recommendation. David can change any of them before `integration/v2.0` goes to `main`.

| # | Choice | Recommendation | Other option | Why |
|---|---|---|---|---|
| D1 | An old id in an `ignore:` mapping. This replaces 20-M Decision 15. | It matches nothing, as a bare old id does. The run warns and names `mutineer migrate`. | #244 as written: a mapping's old id still suppresses, and a mapping that matches two mutants exits 2. | `STABILITY.md` promises no exception, `migrate` rewrites mappings, and no mutant leaves the score through an id that cannot name its file. |
| D2 | An empty `--since` run (20-M Decision 16, confirmed). | Exit 0 only when the sources hold mutants and the changes hold none. Exit 3 when the sources hold none, or when the changed mutants are all in sources with no paired test, unless `--allow-empty` is set. | #244 as written: each empty `--since` run exits 0. | A pull request whose changed code was never tested must not pass as "nothing to test". 1.x did not print the 2.0 phrase for the unpaired case. D3 and D5 are the two other breaks with no such 1.x warning. |
| D3 | `mutineer migrate` and a source it cannot read or parse. | Exit 3. | Exit 1, as in 1.x and in 20-M. | Exit 1 from `migrate --dry-run` means "an entry is stale". The docs tell CI jobs to use that code. |
| D4 | The signal for a worker database that fails in a mutant fork. | A marker on the cause line (KTD5). | #244 as written: child exit status 3. | `exit!(3)` in code under test would end the whole run. |
| D5 | A `.mutineer.yml` that is not a YAML mapping. 1.x warns and ignores the file. | Exit 2. | Keep the warning. | It is the same mistake class as an unknown key: the run uses none of the file. 2.0 is the only release that can change it. It has its own test and can be taken out alone. |
| D6 | An unknown operator in a `# mutineer:disable-line` comment. | Keep the warning. | Exit 2. | The mutant then runs, so the result is stricter, not weaker. A comment in a source file must not stop a run of other files. |
| D7 | An incomplete `--baseline` run (20-M Decision 6, confirmed). | Exit 3. | Exit 1, as #314 ships it. | One meaning for each code. |
| D8 | An ungated run with many no-verdict mutants (20-M Decision 14, confirmed). | Exit 0 and the stderr warning. | Exit 3. | No break beyond the list in `STABILITY.md`. |
| D9 | The old-id annotation of the Action. | Delete it. | Keep it for a 1.x gem that the `version` input selects. | A 2.0 report never has the counts. A 1.x gem still prints its own warning in the log. |

## Limits left open (20-D1)

The builder files each issue with its four labels before the pull request is marked ready.

| # | Limit | Follow-up issue to file |
|---|---|---|
| L1 | A `SystemCallError` or an `ArgumentError` raised in the middle of a run exits 2, the usage code. Both rescues in `CLI.run` are older than this pull request. | "A system or argument error in the middle of a run exits 2, not 3": `bug`, `priority: low`, `risk: medium`, `backlog` |
| L2 | A worker database that fails in a coverage capture fork is reported as a failed capture or a red clean check. The run stops or scores `uncapturable`, but the message names the wrong cause. | "A worker database failure in a capture fork names the wrong cause": `bug`, `priority: low`, `risk: low`, `backlog` |
| L3 | The `v1` Action installs the newest gem when `version` is blank. After 2.0.0 is on RubyGems, `@v1` users get the 2.0 defaults (20-M, found by Codex). | "The v1 Action must not install a 2.x gem": `bug`, `github_actions`, `priority: high`, `risk: high`, `v2.0` |
| L4 | `release-pr.yml` computes only minor and patch versions. Someone must set 2.0.0 by hand. | A comment on #284 that adds the item to the checklist. No new issue. |
| L5 | The three guard tests are temporary. | A comment on #284: "remove `test/v2_contract_guard_test.rb` when `integration/v2.0` goes to `main`". |
| L6 | #508 (group 20-E) changes ids again. This part removes the code that matched two id formats in one run. | #508, open. The 20-E plan reads `CLI.warn_unmatched_ignores` and `Migrate` first. |

## Verdict (20-D1)

**Go.** Each behaviour of #244 has a place on the current code, each of the 28 threads has an answer, and the three guard tests keep a later sync from undoing the flip.

---

# 20-D2: pull request #245, Minitest `--rails` on the daemon by default

> Changed in the build: R8, KTD4 step 6, KTD5 to KTD7, U3 steps 1 and 7, and L5 describe an in-process fallback through `CLI.collect_run`. The build replaced it with one daemon worker on the test database itself (`DaemonBackend.use_base_database`), and #637 (L5) is closed. See "Build notes (20-D2)" at the end.

Start only after #244 is in `origin/integration/v2.0`.

## Requirements (20-D2)

- R1. A `--rails` run with Minitest tests and no written `daemon` value uses the daemon and the `reload` strategy. The worker count is `--jobs`, or the processor count.
- R2. `--jobs 1` gives a serial daemon run. A written `--jobs N` is kept.
- R3. `--no-daemon` and `daemon: false` stay in-process, use `redefine` unless a strategy is written, and run one worker.
- R4. The default daemon is off, and the run is in-process, when: the tests are RSpec, or `--matrix`, `--coverage-from` or `--dry-run` is set, or the user wrote `--strategy redefine`. No warning names a setting the user did not write. (`--rails --test-command` exits 2 before this rule, as today.)
- R5. `daemon: true` in the file is a written choice. It is not "the default".
- R6. A written `--jobs N` above 1 on a `--rails` run that stays in-process prints one warning. It names the setting that keeps the run in-process, as the user wrote it (flag or file key).
- R7. Signal A, "one daemon worker": `DaemonBackend.worker_count_for` returns 1. The run stays on the daemon. This covers an app with a database the workers cannot copy, for the default daemon and for a written `--daemon` alike.
- R8. Signal B, "the in-process fallback": the first daemon booted, and its `provision` reply has `"kind" => "refused"`. The daemon gives that kind only for an error that `RailsWorkerDb` raises on purpose. When the daemon is the default, the run prints one warning and runs again in-process with one worker. When the user wrote `--daemon`, the run exits 3.
- R9. Signal C, "stop": another Mutineer run holds the lock. The run exits 3 in both cases. It never falls back, and its message never names `--no-daemon`.
- R10. Any other provisioning error (kind `error`, or no reply) exits 3 in both cases.
- R11. `RailsWorkerDb.provision` refuses an in-memory or unnamed SQLite database before coverage runs.
- R12. With the default daemon, an app with no worker-database adapter (no ActiveRecord) runs one worker and says why.
- R13. An exit 3 from a default-daemon run names `--no-daemon`, except for a held lock.
- R14. The 1.x notice `Config.warn_rails_default_change` is gone. Nothing in `lib/` says "2.0 will" or "in Mutineer 2.0".
- R15. Each report says which path made its verdicts: `summary.backend` (`daemon`, `in_process` or `test_command`) and `summary.strategy` (`reload` or `redefine`) in the JSON report, and one row in the human and HTML reports.
- R16. The by-id parity check of U5 shows 0 differences before the merge.
- R17. A `--baseline` run whose baseline was recorded with the other strategy says so on stderr. Its exit code does not change.

## Key Technical Decisions (20-D2)

- **KTD1. "Default daemon" is a mark on the config, set in one place.** `Config#daemon_by_default?` reads an instance variable that only `Config.apply_rails_defaults!` sets, through `Config#use_default_daemon!`. A programmatic `Config.new(daemon: true)` writes no explicit keys, so a rule built on `!explicit?(:daemon)` would call each test config "default" (28 lines in 14 test files build such a config). `Config#dup` copies the mark, so the narrowed copy of `JobPlan.narrow_tests_for_since` keeps it. Two comments in `lib/mutineer/config.rb` say that nothing tracks provenance by hand. Change them: this mark is the one exception, and say why.
- **KTD2. One function gives the setting that keeps a `--rails` run in-process.** `Config.rails_in_process_field(config)` returns nil when the default daemon applies, else the field:

  | Condition, in this order | Field | Word in the warning of R6 |
  |---|---|---|
  | `explicit?(:daemon)` and `daemon` is false | `:daemon` | `--no-daemon`, or `daemon: false in .mutineer.yml` when the value came from the file |
  | `framework` is not `minitest` | `:framework` | `RSpec tests` |
  | `matrix` | `:matrix` | `config.origin(:matrix)` |
  | `coverage_from` | `:coverage_from` | `config.origin(:coverage_from)` |
  | `explicit?(:strategy)` and `strategy == "redefine"` | `:strategy` | `--strategy redefine` |
  | `dry_run` | `:dry_run` | no warning: a dry run runs no tests |

  `--fail-fast` is not in the table: the daemon runs it with one worker (probe P5). `--coverage-from` is in it: the flag works only in-process, so a user who wrote it chose that path.
- **KTD3. `Config.apply_rails_defaults!(config)` runs two times, and the second call can change the result in both directions.** `Config.resolve` calls it. `CLI.validate!` calls it one more time, right after the `autopair!` line and before `validate_daemon!`, because `CLI.expand_tests!` and `CLI.autopair!` can change the framework.

  ```ruby
  def self.apply_rails_defaults!(config)
    return unless config.rails

    config.boot ||= "config/environment"
    return if config.explicit?(:daemon) && config.daemon # a written --daemon: nothing is derived

    rails_in_process_field(config) ? config.use_in_process! : config.use_default_daemon!
  end
  ```

  `Config#use_in_process!` clears the mark, sets `daemon = false`, sets `strategy = "redefine"` unless a strategy is written, keeps the jobs value (`@jobs_before_in_process ||= jobs`), then sets `jobs = 1`.
  `Config#use_default_daemon!` sets the mark and `daemon = true`, sets `strategy = "reload"` unless a strategy is written, and puts a kept jobs value back.
  `Config#jobs_before_in_process` reads the kept value. It is nil when the run was never set in-process.
  The method prints nothing. The warning of R6 is in the CLI (U2 step 3), after the second call, so it prints one time, with the final reason, and never for `mutineer config` or `mutineer migrate`.
- **KTD4. The signals are typed at each step. No code reads error text.**
  1. `RailsWorkerDb::RunLocked < RuntimeError`, raised by one helper: `def self.run_locked!(base) = raise(RunLocked, "another Mutineer run is using #{base}")`. Each lock site calls it (7 on `1bec6cdb`; 20-C can add more). The message text does not change, so `provision_wrapped?` and the tests that read the text stay true. The line the user sees changes its class prefix, because `Redaction.describe` prints the class: `RuntimeError: another Mutineer run ...` becomes `Mutineer::RailsWorkerDb::RunLocked: another Mutineer run ...`.
  2. `DaemonServer` gets one private helper, `failure_kind(error)`. It returns `"locked"` for `RunLocked`. It returns `"error"` when `error.cause` is a `NameError` (so also a `NoMethodError`), a `TypeError`, an `ArgumentError` or a `ScriptError`. It returns `"refused"` for `NotImplementedError` and for an error whose class is exactly `RuntimeError` (`error.instance_of?(RuntimeError)`). Any other error is `"error"`. The cause check is needed: on PostgreSQL and MySQL the copy code (`provision_postgres`, `provision_mysql`, `recreate_from_template`, `load_mysql_schema`, the two `open_*_connection` methods) rescues each `StandardError` and raises a plain `RuntimeError` with the "could not provision" text, so without it a defect in that code would be `refused` (seen with the real methods and fake connections in the plan validation). What `refused` covers, then: an unsupported adapter, an in-memory or unnamed database, a missing client library, a bad database URL, a missing permission, a lost connection, and a template database that another session uses. An error raised outside the wrapping code (a `SystemCallError` on the lock file, an error of `current_config_hash`) keeps its class and is `"error"`.
  3. `DaemonServer#provision_slots` adds `"kind" => failure_kind(e)` to its failure reply. The boot failure reply (`"ready" => false`) gets only two kinds: `"locked"` for `RunLocked`, else `"error"`. An error of the app's own boot file must not read as a refusal. Say in the protocol comment of `DaemonServer` that `refused` exists only on the `provision` reply.
  4. `lib/mutineer/daemon_client.rb` gets two subclasses of `DaemonBootError`: `RunLockHeld` and `WorkerDatabaseRefused`. `DaemonClient#provision` raises `WorkerDatabaseRefused` for kind `refused`, `RunLockHeld` for kind `locked`, and plain `DaemonBootError` for kind `error`, for a reply with no `kind`, and for no reply. The boot handshake raises `RunLockHeld` for kind `locked`. So a lost signal stops the run. It never starts the fallback.
  5. `DaemonBackend.prepare_run` does not change for this: its `rescue Exception` already quits the client and raises the error again.
  6. `CLI.collect_run(config)`:

     ```ruby
     def self.collect_run(config)
       Runner.execute(config)
     rescue WorkerDatabaseRefused => e
       raise unless config.daemon_by_default?

       warn "[mutineer] the daemon could not set up worker databases (#{e.message}). " \
            "This run uses the in-process fallback: one worker, in this process. " \
            "Pass --no-daemon to choose that path, or --daemon to stop the run on this failure."
       config.use_in_process!
       Runner.execute(config)
     end
     ```

     The app boots two times in that case. A written `--daemon` raises the error again, and `CLI.run` exits 3.
  Before the build, check two facts on the merged tree, because 20-C changes these functions: `grep -rn "\.provision(" lib` shows one client call site (in `prepare_run`), and no `rescue` of `DaemonBootError` sits between that call and `CLI.run`.
- **KTD5. The fallback takes no lock, so a held lock must stop the run.** An in-process `--rails` run uses the app's own test database. `docs/rails-setup.md` ("Runs without `--daemon`") says such a run beside a daemon run can change the other run's verdicts. That is why Signal C never falls back and never names `--no-daemon`.
- **KTD6. Several databases give one daemon worker (20-M Decision 7).** No code: `worker_count_for` already returns 1 and warns. #245's `raise ParallelUnavailable` for `count > 1` is not applied.
- **KTD7. One name for the new path: "the in-process fallback".** `docs/rails-setup.md` and the tests already use "fallback run" for another thing: a daemon run whose first daemon did not boot. Do not reuse that name. In code, tests, messages and docs, the new path is "the in-process fallback", and the old one keeps its name.

## Implementation Units (20-D2)

Commit 0 is the merge commit of the recipe. Then one commit per unit.

### U1. The lock error class, the reply kind, and the in-memory refusal

**Files:** `lib/mutineer/rails_worker_db.rb`, `lib/mutineer/daemon_server.rb`, `lib/mutineer/daemon_client.rb`, `docs/rails-setup.md` (the "Concurrent runs" row, if it shows the class prefix), `test/rails_worker_db_test.rb`, `test/daemon_provision_test.rb`, `test/daemon_worker_db_test.rb`, `test/v2_contract_guard_test.rb`.

1. KTD4 steps 1 to 4.
2. `RailsWorkerDb.provision`, SQLite branch: call `per_worker_config(current_config_hash, 0)` before the lock. It raises `NotImplementedError` ("worker-DB isolation needs a file or named database") for `:memory:` and for an empty name. Keep the order that 20-C leaves: its pool check, this check, then `provision_sqlite`. A `file:` URI with `mode=memory` passes `per_worker_config`: 20-C's pool check owns that case. Check it on the merged tree, and add it to this step if 20-C does not refuse it.
3. Tests:
   - `test_the_lock_message_has_one_source` (`test/v2_contract_guard_test.rb`): the text "another Mutineer run is using" is in `lib/mutineer/rails_worker_db.rb` one time, in `run_locked!`. A new lock site that forgets the class fails this test.
   - `test_provision_refuses_an_in_memory_sqlite_database`, `test_provision_accepts_a_sqlite_file_database` (from #245, `test/rails_worker_db_test.rb`).
   - `test_failure_kind_is_refused_only_for_an_error_raised_on_purpose` (`test/daemon_provision_test.rb`): `provision_slots` with a stubbed `provision` that raises `RunLocked` gives `locked`. `NotImplementedError` and `RuntimeError` give `refused`. `NoMethodError`, `Errno::EACCES` and a subclass of `RuntimeError` that is not `RunLocked` give `error`.
   - `test_a_defect_inside_the_copy_code_is_not_a_refusal` (`test/rails_worker_db_test.rb`, zero-dependency suite). Write it first: it fails with a rule that has no cause check. Call the real `RailsWorkerDb.recreate_from_template` with a fake connection whose `exec` raises `NoMethodError`, pass the error it raises to `failure_kind`, and assert `error`. A second case raises a `StandardError` with the text "permission denied to create database" and asserts `refused`. A stubbed `provision` does not pass through the wrapping code, so the test above cannot show this.
   - `test_a_boot_file_error_has_kind_error` (`test/daemon_provision_test.rb`): a boot failure with a plain `RuntimeError` gives a ready reply with kind `error`.
   - `test_provision_raises_the_class_of_the_reply_kind` (`test/daemon_provision_test.rb`): `DaemonClient#provision` with five stubbed replies (ok, `refused`, `locked`, `error`, no reply).
   - `test_a_lock_met_at_worker_boot_raises_run_lock_held` (`test/daemon_worker_db_test.rb`, under `rake test:daemon`). Write this test first: it shows how a lock that a worker daemon meets at boot reaches `Runner.execute`. If the error does not arrive as `RunLockHeld`, find where its class is lost and fix that place.

### U2. The default

**Files:** `lib/mutineer/config.rb`, `lib/mutineer/cli.rb`, `lib/mutineer/init.rb`, `test/config_test.rb`, `test/cli_test.rb`, `test/init_test.rb`, `test/v2_contract_guard_test.rb`.

1. KTD1, KTD2, KTD3. Remove the `--rails` block from `Config.resolve` and call `apply_rails_defaults!` after the framework line.
2. Delete `Config.warn_rails_default_change` and its call in `CLI.run`.
3. `CLI.validate!`: after the `autopair!` line, call `Config.apply_rails_defaults!(config)`, then `warn_in_process_rails_jobs(config)`. That new method prints, for a `--rails` run with `daemon` false, a written jobs value (`config.explicit?(:jobs)`) and `config.jobs_before_in_process.to_i > 1`, unless the field of KTD2 is `:dry_run`: `"[mutineer] #{config.origin(:jobs)} has no effect: this --rails run is in-process (#{word}) and runs one worker."` The word is in the table of KTD2.
4. `CLI.validate_daemon!`: pass `config.daemon_by_default? ? "the default daemon" : "--daemon"` as the backend name to `warn_unused_settings`, so a written `timeout:` does not get a warning that names a flag nobody wrote.
5. `BANNER`: `--jobs` ("--test-command, --fail-fast, or an in-process --rails run forces 1"), `--rails` ("Boot config/environment. With Minitest tests: the daemon, reload, and one worker per processor. --no-daemon, RSpec tests, --matrix and --coverage-from stay in-process: redefine by default, one worker"), `--daemon` (remove the "2.0 will default" sentence; add "Minitest --rails turns it on"), `--timeout` (keep "not with --daemon", and add "the daemon limit is 60 seconds"). Fix the comment at the `--[no-]daemon` option.
6. `lib/mutineer/init.rb`: the `--rails` template has `# daemon: false`, with the comment "Minitest --rails uses the daemon. Remove the # to run in-process, one mutant at a time."
7. Extend guard test 1 with `/2\.0 will/i` and `/in Mutineer 2\.0/i` for `lib/`.
8. Tests (`test/config_test.rb`): the 11 tests of #245, with these changes. `test_matrix_fail_fast_and_test_command_keep_the_daemon_off` becomes `test_matrix_coverage_from_and_dry_run_keep_the_daemon_off` and `test_fail_fast_keeps_the_default_daemon`. `test_serial_fallback_restores_a_strategy_the_user_asked_for` becomes `test_a_written_redefine_keeps_the_run_in_process_with_no_daemon_warning` (thread T27). The two other `test_serial_fallback_*` tests are named `test_in_process_fallback_*` (KTD7). New: `test_apply_rails_defaults_two_times_gives_the_same_config`, `test_a_framework_change_to_rspec_turns_the_default_daemon_off`, `test_a_framework_change_to_minitest_turns_the_default_daemon_on_with_the_written_jobs` (resolve with `tests: %w[a_spec.rb b_spec.rb test]`, then set the tests to a list where `_test.rb` files are the majority and the framework to `minitest`, as `CLI.expand_tests!` does, and call the method again: `daemon` is true and `jobs` is the written value), `test_a_programmatic_daemon_config_is_not_the_default`. Remove the three `rails_2_0_notice` tests and the constant `RAILS_2_0_NOTICE`.
9. Tests (`test/cli_test.rb`): `test_help_names_the_rails_default`, `test_a_directory_of_specs_given_with_test_stays_in_process` (the `expand_tests!` path), `test_a_written_jobs_value_on_an_in_process_rails_run_warns_one_time` (one case for each word of KTD2, one of them with `daemon: false` and `jobs: 4` in the file, and one `--dry-run` case with no warning), `test_config_and_migrate_do_not_print_the_jobs_warning`. Convert the 1.x tests that expect "--rails without --daemon runs serially" from `Config.resolve`.

### U3. The in-process fallback, its limits, and the record in the report

**Files:** `lib/mutineer/daemon_backend.rb`, `lib/mutineer/cli.rb`, `lib/mutineer/reporter.rb`, `lib/mutineer/baseline.rb`, `lib/mutineer/runner.rb` (comment), `docs/json-schema.md`, `test/daemon_backend_contract_test.rb`, `test/cli_test.rb`, `test/config_test.rb`, `test/json_reporter_test.rb`, `test/reporter_test.rb`, `test/baseline_test.rb`, `test/rails_dogfood_daemon_test.rb`, `test/daemon_worker_db_test.rb`, `test/daemon_postgres_test.rb`.

1. KTD4 step 6. `CLI.execute` calls `collect_run(config)` where it calls `Runner.execute(config)` today.
2. R12, in `DaemonBackend.worker_count_for`: a new keyword `by_default: false`. When `databases` is nil, `by_default` is true and `worker_count > 1`: warn `"[mutineer] this app has no ActiveRecord database, so Mutineer cannot give each worker its own data. Mutineer runs one worker. Pass --daemon to run more workers only if the tests share no data store: Mutineer does not isolate one."` and return 1. Put the number of the L8 issue in the comment above it. `prepare_run` passes `by_default: config.daemon_by_default?` at the call that follows `client.databases`. The call in the boot-failure rescue does not pass it: its `databases` value is a Hash with an `error` key, never nil. Check that on the merged tree.
3. R13, in `CLI.run`, `rescue Mutineer::DaemonBootError`: after the message, `warn "mutineer: the daemon is the default for a Minitest --rails run. Pass --no-daemon (or daemon: false) to run in-process." if config.daemon_by_default? && !e.is_a?(RunLockHeld)`. For `RunLockHeld` print nothing more: the message already says that another run uses the database.
4. R15. `Reporter#report` gets two keywords, `backend:` and `strategy:` (default nil, JSON `null`). `CLI.execute` passes them after `collect_run`: `backend` is `"test_command"` when `config.test_command`, `"daemon"` when `config.daemon`, else `"in_process"`; `strategy` is `config.strategy`. The JSON report writes `summary.backend` and `summary.strategy`. The human report prints one row, `Backend:` with for example `daemon (reload)`, and the HTML report shows the same text in its summary. No row when both are nil. The dry-run JSON does not get the keys: it runs nothing. `docs/json-schema.md` lists both keys as new in schema `2.0`. `Reporter::SCHEMA_VERSION` does not change (20-M Decision 8).
5. A baseline from the other path. `Baseline` reads `summary.strategy` of the stored report and gives it as `Baseline#strategy` (nil for a report with no such key, so for each 1.x baseline). In `CLI.execute`, when it is not nil and differs from `config.strategy`: `warn "[mutineer] the baseline was recorded with #{baseline.strategy} and this run uses #{config.strategy}, so a new survivor can come from the path, not from the code."` The exit code does not change. Check the size of the effect first, on the fixture app: record a baseline with `--rails --no-daemon --format json` on the 10 models of U5 step 1, then run plain `--rails --baseline <file>` with no code change. Probe P3 predicts exit 1 with two new survivors. Write the result in the pull request body.
6. Comments: `DaemonBackend.prepare_run` names `WorkerDatabaseRefused` and `RunLockHeld` (thread T24). `Runner.execute` gets `@raise [Mutineer::WorkerDatabaseRefused]`.
7. Tests:
   - `test_an_in_memory_database_stops_the_daemon_before_coverage` (`test/daemon_backend_contract_test.rb`): the two tests of #245 as one. A stub client whose `provision` raises `WorkerDatabaseRefused` makes `prepare_run` raise that class, for a default config and for a written `--daemon`, and coverage does not run.
   - `test_collect_run_runs_one_more_time_in_process` (`test/cli_test.rb`): stub `Runner.execute` to raise `WorkerDatabaseRefused` on the first call. With a default-daemon config: two calls, one warning, `daemon` false, `jobs` 1, `strategy` `redefine`. With a written `--daemon`: one call, and the error is raised again.
   - `test_collect_run_does_not_fall_back_for_a_lock_or_an_unexpected_error` (`test/cli_test.rb`): `RunLockHeld` and plain `DaemonBootError` are raised again with a default-daemon config.
   - `test_a_held_lock_never_falls_back` (`test/daemon_worker_db_test.rb`, built like `test_a_second_sqlite_run_stops_while_the_first_holds_the_lock`, with a config from `Config.resolve` so the daemon is the default): the CLI exits 3, stderr has "another Mutineer run is using", has no "in-process fallback", and has no "--no-daemon".
   - `test_default_daemon_with_several_databases_uses_one_daemon_worker` (`test/rails_dogfood_daemon_test.rb`): #245's test, rewritten for KTD6. It asserts the "runs one worker" warning, `config.daemon` true, the `reload` strategy, the slot 0 file present and the slot 1 file absent.
   - `test_default_daemon_with_no_worker_database_adapter_runs_one_worker` (`test/daemon_backend_contract_test.rb`): `worker_count_for(nil, [], 4, by_default: true)` is 1 with the warning, and `by_default: false` is 4.
   - `test_a_role_without_createdb_uses_the_in_process_fallback_when_the_daemon_is_the_default` (`test/daemon_postgres_test.rb`, runs only in the CI job "rails daemon postgres 16"). Thread T19 is right: the fixture's `test_helper.rb` loads the schema with `force: true`, so the in-process run needs a role that owns the tables. In the setup, give each table and sequence of the `public` schema to the role (`ALTER TABLE ... OWNER TO mutineer_no_createdb`). In the `ensure`, run `REASSIGN OWNED BY mutineer_no_createdb TO CURRENT_USER` before `DROP OWNED BY` and `DROP ROLE`. Assert exit 0, one fallback warning with "permission denied" in it, and `summary.backend` equal to `in_process` in the JSON report. This test also proves that the real PostgreSQL error has kind `refused`. The builder cannot run it on the build machine (no PostgreSQL). If it fails in CI two times for a reason in its own setup, replace it with a test that asserts `WorkerDatabaseRefused` from `Runner.execute` for that role, with no second run, and say so in the pull request body.
   - `test_a_default_daemon_boot_failure_names_no_daemon` (`test/cli_test.rb`): R13, and a `RunLockHeld` case with no hint.
   - `test_a_baseline_from_another_strategy_warns` (`test/cli_test.rb` or `test/baseline_test.rb` for the reader): a stored `reload` and a `redefine` run warn; equal values and a baseline with no key print nothing.
   - `test_summary_names_the_backend_and_the_strategy` (`test/json_reporter_test.rb`) and `test_human_report_has_a_backend_row` (`test/reporter_test.rb`): the three backend values, and no row when the values are nil.

### U4. The suite and the dogfood script on the new default

**Files:** `test/fixtures/rails_app/bin/dogfood`, each test that runs `--rails` with no `daemon` value through `Config.resolve` or the CLI.

1. Run `bundle exec rake test` and `bundle exec rake test:daemon`. Each failure is a test that changed path. Rule: a test that pins an in-process contract (`redefine`, `ran_at_load` on a line that ran at boot, `--timeout`) gets `--no-daemon` or `daemon: false`, with a comment that says why. A test of a gate or of a report runs on the new default.
2. `test/fixtures/rails_app/bin/dogfood`: the five gate lines (strong, weak, baseline record, weak against baseline, strong against baseline) stay plain `--rails`. They now prove the default path in the "rails dogfood" CI job. The `price_list` check (#187) and each other line that pins an in-process verdict gets `--no-daemon`. Probe P3 shows which verdict classes differ.
3. List each test changed in this unit in the pull request body.

### U5. The parity check (20-M Decision 5)

No commit, unless the check finds a defect. Save the two scripts below outside the repository.

`parity.rb`:

```ruby
# Compares two --format json reports by mutant id. Exit 0 when each id has
# the same status in both. Exit 1 for a difference (one line each), for two
# different totals, or when a report lists fewer mutants than it counts.
# A mutant skipped as invalid is counted and not listed.
require "json"
LISTS = %w[survivors killed no_coverage uncapturable no_verdict ran_at_load unplaceable ignored].freeze
def statuses(path)
  doc = JSON.parse(File.read(path))
  out = {}
  LISTS.each do |list|
    Array(doc[list]).each do |row|
      out[row.fetch("id")] = list == "no_verdict" ? "no_verdict:#{row["status"]}" : list
    end
  end
  [out, doc.fetch("summary")]
end
a, sa = statuses(ARGV.fetch(0))
b, sb = statuses(ARGV.fetch(1))
diffs = (a.keys | b.keys).sort.reject { |id| a[id] == b[id] }
diffs.each { |id| puts "#{id}: #{a[id].inspect} vs #{b[id].inspect}" }
skipped = [sa, sb].map { |s| s["skipped_invalid"].to_i }
listed = a.size + skipped[0] == sa["total"] && b.size + skipped[1] == sb["total"]
puts "ids: #{a.size} vs #{b.size}; total: #{sa["total"]} vs #{sb["total"]}; " \
     "skipped (invalid): #{skipped[0]} vs #{skipped[1]}; every mutant listed: #{listed}; differences: #{diffs.size}"
exit(diffs.empty? && listed && sa["total"] == sb["total"] && skipped[0] == skipped[1] ? 0 : 1)
```

`fizzy_jobs.rb`:

```ruby
# Runs the command of `rake fizzy:sample` with another --jobs value.
# Usage: bundle exec ruby fizzy_jobs.rb <mutineer checkout> <jobs> <report path>
root, jobs, report = ARGV
require File.join(root, "rake", "fizzy_sample")
m = FizzySample
cache = m.cache_dir
clone = File.join(cache, "fizzy")
cmd = m.run_command(JSON.parse(File.read(m::DATA)).fetch("files"), report)
cmd[cmd.index("--jobs") + 1] = jobs
m.with_lock(cache) do
  env = m.child_env(m.send(:ruby_version, clone))
  pid = Process.spawn(env, *cmd, chdir: clone, unsetenv_others: true, %i[out err] => ["#{report}.log", "w"])
  exit Process.wait2(pid).last.exitstatus
end
```

Steps, on the head commit of #245:

1. **Fixture app, the default daemon.** In `test/fixtures/rails_app`, with `RAILS_ENV=test`:

   ```sh
   OPS=$(bundle exec mutineer --list-operators | awk '{print $1}' | paste -sd, -)
   SRCS="app/models/order.rb app/models/parcel.rb app/models/shipment.rb app/models/postage.rb app/models/price_list.rb app/models/ledger_row.rb app/models/inclusion_value.rb app/models/stamped_note.rb app/models/own_chain_note.rb app/models/helper_chain_note.rb"
   bundle exec mutineer run $SRCS --rails --jobs 1 --operators "$OPS" --format json --output /tmp/par-j1.json
   bundle exec mutineer run $SRCS --rails --jobs 4 --operators "$OPS" --format json --output /tmp/par-j4.json
   ruby parity.rb /tmp/par-j1.json /tmp/par-j4.json
   ```

   Use bash, or an array in zsh: zsh does not split `$SRCS`. No `--daemon` flag: this run proves the default. Check that neither stderr has the fallback warning. Expected on `1bec6cdb` with `--daemon`: 88 ids, 0 differences. The count can change with later groups. A run of the whole `app/models` folder does not work: `test/models/tax_table_test.rb` fails alone.
2. **Fizzy sample.** `bundle exec rake fizzy:sample` first (it prepares the cache), then `bundle exec ruby fizzy_jobs.rb "$PWD" 1 /tmp/fizzy-j1.json`, the same with `4`, then `ruby parity.rb`. Expected on `1bec6cdb`: 63 ids, 0 differences. Each run takes about 1 minute.
3. **PostgreSQL and MySQL.** `test_jobs_8_matches_jobs_1` in `test/daemon_postgres_test.rb` and `test/daemon_mysql_test.rb` compares the status of each mutant by id. It must be green in the CI jobs "rails daemon postgres 16" and "rails daemon mysql 8" on the head commit.
4. **The permanent test.** In `test/runner_daemon_parallel_test.rb`, change `identity` to `aggregate.results.map { |r| [r.id, r.status] }.sort`, as the PostgreSQL test has it. This is the one commit of U5 (`test:`), and it goes in before the check.
5. **For the record, not a gate:** run step 1 with `--no-daemon` and compare with the `--jobs 1` report. Write each difference (id, subject, both statuses) in the pull request body and in a comment on #284. Probe P3 found 4.
6. **Result.** Exit 1 with "differences: 0" and "every mutant listed: false" is a fault of the script (a report list it does not read), not a parity difference: fix the script and run it again. 0 differences in steps 1 to 3: write the three results in the pull request body and in `reports/20-D.md`. Any difference: do not merge. File an issue (`bug`, `priority: high`, `risk: high`, `v2.0`) with the ids, set 20-D2 to `blocked` in `WORKLIST.md`, and leave #245 open.

### U6. Docs, the Action, decisions, the plan copy

**Files:** `README.md`, `STABILITY.md`, `CHANGELOG.md`, `action.yml`, `docs/cli.md`, `docs/index.md`, `docs/llms.txt`, `docs/rails-setup.md`, `docs/getting-started.md`, `docs/ci.md`, `docs/comparison.md`, `docs/agentic-coding.md`, `docs/agentic-coding.html`, `skills/mutineer/SKILL.md`, `.expectation-fit/decisions/daemon-and-worker-databases.md`, `test/docs_contract_test.rb`.

1. Find each sentence the default makes false: `grep -n -i "without .--daemon\|with .--daemon\|serial\|--no-daemon" README.md docs/*.md skills/mutineer/SKILL.md action.yml`. Each one states the rule of R1 to R4 for its case. Texts the review threads ask for:
   - `README.md` support matrix: the "Parallelism" column says "supported" where it says "supported with `--daemon`". The notes say: `--no-daemon` is serial on every row; `redefine` is the default strategy of an in-process run, and a written `--strategy` wins (T5); an app with more than one database runs one daemon worker, with the default daemon and with `--daemon` (T6, KTD6); RSpec, `--matrix` and `--coverage-from` runs are in-process (T11).
   - `--jobs` rows in `README.md`, `docs/cli.md`, `docs/index.md`, `docs/ci.md` and `action.yml`: "`--test-command`, `--fail-fast`, or an in-process `--rails` run forces 1" (T12, T21, T26).
   - `docs/index.md`, the `--rails` and `--daemon` rows (T4, T8, T9): `--daemon` needs `--rails` or `--boot` and does not work with `--test-command`; Minitest `--rails` turns it on; a default daemon that cannot set up worker databases falls back in-process with one warning; a written `--daemon` exits 3.
   - `docs/llms.txt` (T3) and the `rails` input of `action.yml` (T10): the default, then the fallback, then the in-process cases. Do not say that several databases cause the fallback.
   - PostgreSQL and MySQL (T2, T13): the docs say what is tested. `test_jobs_8_matches_jobs_1` compares each mutant by id on PostgreSQL 16 and MySQL 8 in CI. The proof on three reference apps is #284, before the release.
   - `docs/rails-setup.md`: the daemon section says it is the default for Minitest. The `:memory:` row says: the default daemon falls back, `--daemon` exits 3. The "Older MySQL fallback" row says the default daemon falls back by itself. The "Default strategy" row says `reload` for Minitest and `redefine` in-process. The MariaDB and MySQL 9 row says that the default daemon now runs those servers, with the "not tested" warning of today.
   - `docs/getting-started.md`: the template lines of U2 step 7, and the paragraph that tells the reader to add `--daemon`.
2. `STABILITY.md`, the item "Parallel `--rails` by default": "Built on `integration/v2.0`." Then: the in-process cases of R4; Signal A, B and C in one sentence each (T17), and for Signal B the list of what a refusal covers (KTD4 step 2), with the busy template named; "a written `--timeout` has no effect on the daemon, whose limit is 60 seconds for each mutant"; the two new JSON keys; "some verdicts differ between `redefine` and `reload`, so a score can change" (probe P3). The item "Provisioning failure moves from exit 1 to exit 3" says: a written `--daemon` exits 3; the default daemon takes the in-process fallback for a refusal of `RailsWorkerDb`, and exits 3 for a held lock, for an unexpected error, and for a failure in a mutant fork.
3. `CHANGELOG.md`, `[Unreleased]`, `### Changed`: one breaking entry, in the style of 20-D1 U6 step 2. `### Added`: `summary.backend` and `summary.strategy`. Add item 8 to the "Upgrade from 1.x" list: "A Minitest `--rails` run now uses the daemon. Pass `--no-daemon` (or `daemon: false`) to keep the 1.x path. A `timeout:` value does not apply to the daemon: its limit is 60 seconds for each mutant. The daemon uses `reload`, so some verdicts and the score can change. `summary.backend` in the JSON report says which path ran. If a job uses `--baseline`, record a new baseline with the 2.0 default, or pass `--no-daemon` to keep the old one: a baseline from the in-process path can show new survivors on the daemon with no code change."
4. `.expectation-fit/decisions/daemon-and-worker-databases.md`: rewrite "Scope Rails daemon guidance" (the daemon is the default for Minitest; RSpec stays in-process). Add "Default Daemon Fallback Signal": the in-process fallback starts only from `WorkerDatabaseRefused`, which the client raises only for reply kind `refused`; a held lock never starts it and never gets the `--no-daemon` hint; no code reads error text for it.
5. `test/docs_contract_test.rb`: `test_readme_rails_section_does_not_say_unsafe`, with `refute_match(/unsafe/i, section)` (T23).
6. Update the copy of this plan in `docs/plans/` if the build changed a decision.

## The 18 tests of #245

| File | Test of #245 | Result |
|---|---|---|
| `config_test.rb` | `test_daemon_from_the_file_is_not_the_default`, `test_no_daemon_keeps_redefine_and_one_job`, `test_rails_sugar_reloads_when_nobody_wrote_a_strategy`, `test_resolve_rails_defaults_to_the_daemon`, `test_resolve_rails_jobs_one_stays_a_serial_daemon`, `test_resolve_rails_keeps_an_explicit_job_count_on_the_default_daemon`, `test_rspec_rails_stays_in_process_with_no_warning` | Port (U2) |
| | `test_serial_fallback_keeps_reload_when_that_is_what_the_user_wrote`, `test_serial_fallback_uses_redefine_when_nobody_wrote_a_strategy` | Port as `test_in_process_fallback_*`, on `Config#use_in_process!` (U2 step 8, KTD7) |
| | `test_matrix_fail_fast_and_test_command_keep_the_daemon_off` | Replaced by two tests (U2 step 8, KTD2) |
| | `test_serial_fallback_restores_a_strategy_the_user_asked_for` | Replaced (U2 step 8, thread T27) |
| `daemon_backend_contract_test.rb` | `test_an_in_memory_database_stays_a_hard_failure_for_an_explicit_daemon`, `test_an_in_memory_database_stops_the_default_daemon_before_coverage` | Joined in one test on `WorkerDatabaseRefused`. The choice between the fallback and exit 3 is tested on `CLI.collect_run` (U3 step 7). |
| `daemon_postgres_test.rb` | `test_a_role_without_createdb_falls_back_when_the_daemon_is_the_default` | Port with the owner fix and the name of KTD7 (U3 step 7, thread T19) |
| `docs_contract_test.rb` | `test_readme_rails_section_does_not_say_unsafe` | Port, case-insensitive (U6) |
| `rails_dogfood_daemon_test.rb` | `test_default_daemon_with_several_databases_uses_one_in_process_worker` | Rewritten as `..._uses_one_daemon_worker` (U3, KTD6) |
| `rails_worker_db_test.rb` | `test_provision_accepts_a_sqlite_file_database`, `test_provision_refuses_an_in_memory_sqlite_database` | Port (U1) |

## The 30 open review threads of #245

| # | Place, reviewer | Finding | Class | Action |
|---|---|---|---|---|
| T1 | `action.yml:70`, cubic | The default changes and `VERSION` stays 2.0.0. | Obsolete | No pull request changes `VERSION`. 2.0.0 is not released. The change ships in the 2.0.0 major, and the labels and the changelog mark it breaking. |
| T2 | `llms.txt:19`, cubic | The text promises PostgreSQL parallel runs with no proof. | Valid | U6 step 1 |
| T3 | `llms.txt:19`, cubic | The bullet has no exceptions. | Valid | U6 step 1 |
| T4 | `docs/index.md:65`, cubic | The `--daemon` row lost its conditions. | Valid | U6 step 1 |
| T5 | `README.md:177`, cubic | `redefine` is not the result of each `--no-daemon` run. | Valid | U6 step 1 |
| T6 | `README.md:68`, cubic | The several-databases sentence is false for a written `--daemon`. | Obsolete | KTD6: both cases run one daemon worker. The docs say so. |
| T7 | `rails_worker_db.rb:147`, cubic | A SQLite copy failure shows only after mutants start, and does not fall back. | Valid, declined in part | Such a failure ends the run with exit 3 (20-D1 U5), and the message names `--no-daemon` (R13). No copy probe is built: limit L1. |
| T8 | `docs/index.md:64`, cubic | The `--rails` row lost `redefine` and "in-process". | Valid | U6 step 1 |
| T9 | `docs/index.md:65`, cubic | The row does not tell the fallback from exit 3. | Valid | U6 step 1 |
| T10 | `action.yml:70`, cubic | The `rails` text has no fallback. | Valid | U6 step 1 |
| T11 | `README.md:228`, cubic | RSpec and `--matrix` runs are also in-process. | Valid | U6 step 1 |
| T12 | `README.md:175`, cubic | The `--jobs` row is not complete. | Valid | U6 step 1 |
| T13 | `README.md:48`, cubic | As T2. | Valid | U6 step 1 |
| T14 | `README.md:117`, cubic | A note sits under a dated 2.0 section. | Obsolete | `integration/v2.0` has no dated 2.0.0 section. |
| T15 | `config.rb:297`, cubic | A written `--jobs N` becomes 1 with no message. | Valid | R6, U2 |
| T16 | `CHANGELOG.md:108`, cubic | An entry sits under `## [2.0.0]`. | Obsolete | Each entry is under `[Unreleased]`. |
| T17 | `STABILITY.md:87`, cubic | The fallback condition is wrong. | Valid | U6 step 2 |
| T18 | `STABILITY.md:59`, cubic | The header says each item is 2.0.0 behaviour. | Obsolete | The list keeps its "planned break" header. Each built item says "Built on `integration/v2.0`." |
| T19 | `daemon_postgres_test.rb:183`, cubic | The fallback test cannot pass: the role does not own the tables. | Valid | U3 step 7 |
| T20 | `daemon_backend.rb:145`, cubic | The guard ignores `worker_count`. | Obsolete | The guard is not applied (KTD6). |
| T21 | `action.yml:64`, cubic | The `jobs` text is too narrow. | Valid | U6 step 1 |
| T22 | `config.rb:313`, cubic | `--dry-run` turns the daemon on. | Valid | KTD2 |
| T23 | `docs_contract_test.rb:130`, cubic | The check is case-sensitive. | Valid | U6 step 5 |
| T24 | `daemon_backend.rb:156`, cubic | The `prepare_run` comment is wrong. | Valid | U3 step 6 |
| T25 | `daemon_backend.rb:214`, cubic | `parallel_refused?` reads error text. | Valid | KTD4 |
| T26 | `cli.rb:72`, cubic | The `--jobs` help is wrong. | Valid | U2 step 5 |
| T27 | `cli.rb:434`, OpenCodeReview | A user who never wrote `--daemon` sees "--daemon ... forcing reload". | Valid | KTD2: a written `redefine` stays in-process |
| T28 | `config.rb:297`, OpenCodeReview | As T15, asked as a question. | Valid | R6: yes, it warns |
| T29 | `daemon_backend.rb:145`, OpenCodeReview | Several databases with `--jobs 1` leave the daemon. | Obsolete | KTD6 |
| T30 | `daemon_backend.rb:145`, OpenCodeReview | An app with no ActiveRecord gets parallel workers on one shared store. | Valid | R12, U3 step 2. The same gap under a written `--daemon` is limit L8. |

23 valid, 7 obsolete.

## Decisions for David (20-D2)

| # | Choice | Recommendation | Other option | Why |
|---|---|---|---|---|
| D10 | `--fail-fast` on a Minitest `--rails` run. This replaces 20-M Must keep 4 for that flag. | The default daemon stays on, with one worker. | #245 as written: `--fail-fast` keeps the run in-process. | The daemon runs `--fail-fast` today. With the other option, a flag that only stops early also changes the strategy, and so some verdicts (probe P3). |
| D11 | A written `--strategy redefine` with no `daemon` value. | The run stays in-process, with no warning. | #245 as written: the default daemon forces `reload`, warns about `--daemon`, and a fallback puts `redefine` back. | A default must not overrule a written choice, and must not warn about a flag nobody wrote. |
| D12 | A written `--coverage-from` with no `daemon` value. | The run stays in-process. | The default daemon runs and warns that the flag has no effect. | The flag works only in-process. With the other option, each shard of a CI job captures coverage again. |
| D13 | A written `--jobs N` on a `--rails` run that stays in-process. | One warning with the reason. | #245 as written: no warning. | The user asked for N workers and gets 1. |
| D14 | An app with no ActiveRecord, default daemon. | One worker and a warning. A written `--daemon` keeps N workers, as in 1.x (limit L8). | N workers by default. | Mutineer cannot isolate a store it does not know. A default must not share one store between workers. This is the one case where `--rails` and `--rails --daemon` differ in worker count. |
| D15 | The signal for the in-process fallback. | Typed and narrow: the daemon reply has a `kind`, and only an error that `RailsWorkerDb` raises on purpose starts the fallback (`NotImplementedError`, or exactly `RuntimeError` whose cause is not a programming error). A lock and any other error stop the run (KTD4). On PostgreSQL and MySQL the rule also covers a lost connection and a template database that another session uses: the run then goes in-process, as it did in 1.x. | #245 as written: match four phrases of error text. Or a narrower rule: a new error class at each "could not provision" raise site, so that a busy template stops the run. | A reworded message must not change which runs fall back, and a defect in the provisioning code must not hide behind a run that still gives a score. The narrower rule needs about 15 changed raise sites in a file that 20-C also changes. |
| D16 | Several databases (20-M Decision 7, confirmed). | One daemon worker. | Fall back in-process. | `--rails` and `--rails --daemon` then do the same thing. |
| D17 | Merge #245 into `integration/v2.0` before #284 is done (20-M Decision 5, confirmed). | Yes, after U5 shows 0 differences. | Hold it until three reference apps are checked. | The later groups then build on the default that 2.0 ships. #284 stays the gate before `main`. |
| D18 | A written `timeout:` on a default-daemon run. | It has no effect: the daemon limit is 60 seconds for each mutant. The existing warning says so with the name "the default daemon", and the docs name the 60 seconds. | Keep such a run in-process, or use the written value on the daemon. | Many config files set `timeout`, so the first option would keep most of them off the new default. A value tuned for an in-process run (10 seconds by default) can be too short for a daemon fork that also copies a database, so the second option can turn mutants into timeouts. Limit L7 tracks a daemon setting. |
| D19 | A record of the path in the report (new, from the plan validation). | `summary.backend` and `summary.strategy` in the JSON report, and one row in the human and HTML reports. | No record: only the stderr warning says that a run fell back. | The same command can now run on two paths, and the path changes some verdicts (probe P3). A baseline from one path and a run on the other can show a false new survivor. The reader of a saved report must see the path. The run also warns when the baseline has another strategy (R17). It has its own tests and can be taken out alone. |

## Limits left open (20-D2)

| # | Limit | Follow-up issue to file |
|---|---|---|
| L1 | A SQLite worker file that cannot be copied is found in the first mutant fork, after coverage capture, and ends the run with exit 3. The default daemon does not fall back for it (thread T7). | "Check that a SQLite worker file can be written before the mutants run": `enhancement`, `priority: low`, `risk: low`, `backlog` |
| L2 | A default daemon that cannot boot at all exits 3 and names `--no-daemon`. It does not fall back. | "A default daemon that cannot boot could fall back in-process": `enhancement`, `priority: low`, `risk: medium`, `backlog` |
| L3 | `redefine` and `reload` give different verdict classes for some mutants (probe P3: 4 of 88 on the fixture). The new default moves each Minitest Rails user to `reload`. | #284 (strategy parity). The builder adds the ids of U5 step 5 in a comment. |
| L4 | No proof on three reference apps, one on PostgreSQL. | #284, group 20-I. |
| L5 | A run that takes the in-process fallback boots the app two times. Plan 011 KTD2 accepted it, and the warning says which path ran. | "The in-process fallback boots the app two times": `enhancement`, `priority: low`, `risk: low`, `backlog` |
| L6 | `--rails --fail-fast --jobs N` runs one daemon worker and prints nothing about `--jobs`. This is older than this pull request (`DaemonBackend.execute`, and the in-process runner does the same), but the new default sends more runs there. | "A written --jobs under --fail-fast is set to 1 with no message": `enhancement`, `priority: low`, `risk: low`, `backlog` |
| L7 | A written `timeout:` has no effect on the daemon, and no setting changes its 60 seconds (D18). | Search the open issues first. If none covers it: "A setting for the daemon's per-mutant time limit": `enhancement`, `priority: low`, `risk: medium`, `backlog` |
| L8 | A written `--daemon` on an app with no worker-database adapter still runs N workers on one shared store (thread T30). It is older than this pull request, and a warning names it nowhere. | "A written --daemon with no ActiveRecord runs parallel workers on one store": `bug`, `priority: medium`, `risk: medium`, `backlog` |

## Verdict (20-D2)

**Go, with one gate.** The design is settled and each of the 30 threads has an answer. The merge needs U5: 0 differences by id on the fixture app, on the Fizzy sample, and in the PostgreSQL and MySQL jobs. On `1bec6cdb` the first two already show 0 differences (probes P2 and P4).

---

## Verification Contract

For each pull request, on its head commit (`AGENTS.md`, "Before every commit", and `RULES.md` builder rules 5 and 6):

- `bundle exec rake test`
- `ruby -Ilib -e 'require "mutineer"'`
- `bundle exec rake yard:strict`
- `bundle exec rake test:daemon` (both parts change daemon code)
- `BUNDLE_GEMFILE=gemfiles/minitest6.gemfile bundle exec rake test`
- `bundle exec rake docs:check`
- The website checks (`bundle exec rake site:build`, `node --test test/site_test.js`, `npm test --prefix test/browser`): both parts change docs that the site builds.
- `test/fixtures/rails_app/bin/dogfood` (20-D2).
- `bundle exec rake fizzy:sample` (20-D1 U4, and before the 20-D2 parity check).
- Then the author self-check skill, `/ce-code-review`, `/fit-review`, and `/cubic-loop` in local mode.

PostgreSQL and MySQL tests run only in CI. Wait for the jobs "rails daemon postgres 16" and "rails daemon mysql 8" on the head commit.

## Definition of Done

- #244: R1 to R18 hold, the three guard tests pass, the 28 threads have replies, the six items of "Limits left open (20-D1)" are filed or commented, and the pull request is merged into `integration/v2.0`.
- #245: R1 to R17 hold, the 30 threads have replies, U5 is recorded with 0 differences, the limits are filed, and the pull request is merged into `integration/v2.0`.
- Each pull request body has What, Why, How, `Refs #284`, "Planned by" and "Built by", the test table, and "Decisions for David".
- `STABILITY.md` "2.0 changes" matches what was built, item by item.
- `WORKLIST.md`, `DECISIONS.md` ("Taken by the run") and `reports/20-D.md` are updated. One line per pull request is added to `runs.jsonl`.

## Risks

- **A wrong exit code with no error (20-D1).** Guard test `test_cli_has_no_bare_exit_one_statement` covers `lib/mutineer/cli.rb`. The converted tests cover each error class. The exit line and `Reporter#exit_code` are given as text in KTD2.
- **A later sync from `main` brings back a 1.x line.** New 1.x code can add `exit 1`, the 2.0 phrase, or a 1.x schema version. The three guard tests fail such a merge. Merge rule 6 of `RULES.md` applies to each sync.
- **An in-process fallback while another run holds the lock (20-D2).** KTD4 step 4 makes a lost signal stop the run. `test_the_lock_message_has_one_source`, `test_failure_kind_is_refused_only_for_an_error_raised_on_purpose`, `test_a_defect_inside_the_copy_code_is_not_a_refusal` and `test_a_held_lock_never_falls_back` pin it.
- **20-C changes the same functions.** `RailsWorkerDb.provision`, `DaemonBackend.worker_count_for` and the lock sites change in #335. This plan names functions, not lines. The builder reads the merged code first. If 20-C adds a lock site that does not use `run_locked!`, the U1 guard test fails, which is the wanted result.
- **Tests outside the listed files change path (20-D2 U4).** The rule in U4 step 1 decides each case.
- **The PostgreSQL fallback test cannot be run on the build machine.** U3 step 7 gives the second form. Until that test is green in CI, the claim "a real PostgreSQL permission error has kind `refused`" rests on a read of `RailsWorkerDb.provision_failure`, which returns a message for a plain `raise`.

## Open Questions

None blocks the build. Two points for David to read before the release:

1. D2: a `--since` run on a pull request whose changed source has no paired test exits 3. 1.x did not warn about it. Is exit 3 right for Action users, or must such a run pass with a warning?
2. D5 and D3 are small breaks that the `STABILITY.md` list did not name before this plan.
3. D19 adds two JSON keys that no issue asked for. They come from the plan validation.

## Sources

- Code: `origin/integration/v2.0` at `1bec6cdb` (fetched 2026-11-29), in a detached scratch worktree. Found with `mcp__auggie__codebase-retrieval` first, then exact search.
- Old changes: `git diff origin/integration/010-v2-deps origin/feat/v2-breaking-flip` (head `630a7a16`) and `git diff origin/integration/011-rails-deps origin/feat/parallel-rails-default` (head `b845c795`).
- Pull requests #244 and #245: `gh pr view`, and the GraphQL `reviewThreads` field (33 threads each, 28 and 30 not resolved).
- Plans: `plans/20-M-merge-order-plan.md`, and `docs/plans/2026-10-08-000`, `-001`, `-005`, `-010`, `-011` (not tracked, read in the main checkout).
- Issue #284 and its comments. `STABILITY.md`, `AGENTS.md`, `.expectation-fit/ways-of-working.yaml` and `.expectation-fit/decisions/` on `integration/v2.0`.
- Source ages: each source above is current (2026-10-08 or later), except the 2026-10-08 plans, which are aging for code facts. Each of their claims was checked against the code (see "What changed since the pull requests were written").

## Plan validation

`/fit-validate-plan` (expectation-fit 0.9.0) ran two rounds on 2026-11-29. Report: `reports/20-D-fit-validate-plan.md` in the run folder (outside this repository).

- **Round 1** (four lenses: predictability, simplicity, convention, experience) on the first draft: **Revise first**. One P1 and 18 findings at P2 or P3 passed the gate. Lowest score: 6 of 10. The P1: the `--no-daemon` hint also printed for a held lock. All 19 are applied in this text, 2 of them in part (the old-id warning stays one line for each entry; D18 stays, with its reason).
- **Round 2** (the predictability lens, which made most of the round 1 findings and reads the code) on the revised text: no P0 and no P1. It marked 17 of the 19 gaps closed and 2 open in part, and gave 7 new findings (3 at P2, 4 at P3). Lowest score: 7 of 10. Six are applied in this text: the cause check in `failure_kind`, the dry-run rule, the baseline from another strategy, the copies of the `--only` rule, the hint of the no-ActiveRecord warning, and the two kinds of the boot reply. One is not applied: it asked for a file-key word for `strategy`, and `strategy` is a flag only.
- The other three lenses did not read the revised text. No validation ran after the round 2 edits.
- No Codex second opinion was asked for this plan. The orchestrator can ask for one (`WORKLIST.md`, "Why each model").

## Verdict

**#244: go. #245: go, after the parity check of 20-D2 U5 shows 0 differences.**
#244 is applied again on the current tree in six commits, and it converts the exit codes that groups 20-A, 20-B and 20-C added.
#245 follows on the tree that holds #244. Its in-process fallback starts only from a typed refusal, and a held lock always stops the run.

## Build notes (20-D2, 2026-12-02)

Built by Opus 5.5, effort medium, on `integration/v2.0` at `38868d43` (with #624, #335, #630 and #244). Changes to the text above:

- U1 step 2: the SQLite refusal reads the primary's lock base (`sqlite_lock_base`), not `per_worker_config`. It refuses `:memory:`, a blank name and a memory URI (`file:...?mode=memory`), which 20-C's pool check does not refuse. A `file:` name for a disk file stays with that pool check (#626).
- U2 step 3: the `--jobs` warning skips every `--dry-run`, also one with `--no-daemon`.
- U3 step 7: `test_default_daemon_with_several_databases_uses_one_daemon_worker` became `..._stays_on_the_daemon`. After #335 two SQLite files are both copied, so the fixture app cannot show one worker on SQLite. The one-worker rule is the same function for both paths and keeps its unit tests.
- Limits filed: L1 #635, L2 #636, L5 #637 (closed by the one-worker fallback), L6 #638, L7 #639, L8 #640.
- Changed after CI (David's request, 2026-12-02): a refusal under the default daemon no longer runs the mutants in-process. The run keeps the daemon and `reload` with one worker on the test database itself, unrouted (`DaemonBackend.use_base_database`, worker role `base`), and the warning names the grant that gives each worker its own copy. `CLI.collect_run` is gone; #637 (two boots) no longer applies.
