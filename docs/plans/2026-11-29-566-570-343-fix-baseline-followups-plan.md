---
title: Baseline follow-ups (a dropped repeat is the same mutant, no --baseline under --fail-fast, no score check under --only) - Plan
type: fix
date: 2026-11-29
issues: [566, 570, 343]
pull_requests: []
group: 20-J
artifact_contract: ce-unified-plan/v1
product_contract_source: ce-plan-bootstrap
execution: code
---

# Baseline follow-ups (a dropped repeat is the same mutant, no --baseline under --fail-fast, no score check under --only) - Plan

Planned by: Fable 5.2, effort high, 2026-11-29

Suggested model and effort for the build: Opus 5.5, `medium`. The plan gives the code of each change, the text of each message and the name of each test. A trial of both fixes is in `plans/20-J-trial.patch`.

**Verdict: go, after group 20-D (#244 and #245) is merged into `integration/v2.0`.**

## Goal Capsule

- **Group:** 20-J "Baseline follow-ups" of the mutineer 2.0 run.
- **Issues:** #566 (a stored survivor that this run drops as a repeat reads as fixed), #570 (`--baseline` under `--fail-fast` or `--only` compares a partial score and can miss new survivors), #343 (four limits left by pull request #314).
- **Objective:** a `--baseline` run treats a dropped repeat of an edit as the mutant it repeats, when one of the two reports lists the link. It stops before a `--fail-fast` run, and it does not compare the score of an `--only` run.
- **State of #343:** all four limits are fixed on `integration/v2.0` by pull request #314 (commit `7264b6d5`). This plan adds no code for #343. U3 closes it out.
- **Means:** one new pull request with three commits. U1 fixes #566. U2 fixes #570. U3 closes out #343 and holds the plan copy.
- **Authority:** this plan, then `AGENTS.md`, then the issue text. Where this plan differs from an issue, this plan wins (see "Corrections to the issues").
- **Depends on:** group 20-D. Both pull requests (#244 and #245) must be in `origin/integration/v2.0` before the build starts. 20-D removes the old-id code from `Baseline#diff` and adds `Baseline#strategy`. Its plan says that 20-J starts from its signature. If 20-D is not merged, do not build. Set 20-J to `waiting`.
- **Order relative to 20-E:** after 20-E, as `WORKLIST.md` says. This is not a hard dependency. If 20-E is blocked, 20-J can go first. See A4.
- **Drop rule:** U1 and U2 do not depend on each other. If one is blocked, ship the other, and say so in the pull request body. U3 ships in each case.
- **Execution profile:** one new pull request, base `integration/v2.0`, branch `fix/566-570-baseline-followups`. Open it as a draft and mark it ready when the pre-PR gate passes (`RULES.md`, builder rule 7).
- **Labels:** `bug`, `v2.0`, `breaking change`, `priority: medium`, `risk: medium`. All five exist. U2 changes an exit code, so the pull request is a breaking change.
- **Who ships:** the builder opens the pull request. The orchestrator merges it into `integration/v2.0` (squash, title `fix!:`). No agent merges into `main`, tags or releases.
- **Size:** small. About 35 lines in `lib/`, about 200 lines of tests, and doc rows in 12 files.

---

## Product Contract

### Summary

A stored baseline survivor and a current mutant are one mutant when they share an id, or when one report lists the other id as a dropped repeat (`copies`).
`--baseline` with `fail_fast` on is a usage error (exit 2).
Under `--only`, the report says that the score check was skipped, and a new survivor still fails the run.

### Problem Frame

**#566.** Two operators can make the same edit on one line. Mutineer runs one copy and drops the other (#159, #275, pull request #329). The JSON report lists the dropped id on the kept mutant (`copies`, #374). The mutant id holds the operator name, so the two copies have two ids. The kept copy is the one whose operator comes first in `MutatorRegistry::ALL`.

`Baseline#diff` (`lib/mutineer/baseline.rb`) matches by id only. So when the kept copy differs between the baseline run and this run, one mutant reads as two:

| Case | Stored baseline | This run | Result today | Probe |
|---|---|---|---|---|
| A | The id of copy S (the baseline ran operator S only) | Keeps copy L, drops S | S is in `fixed_survivors`, L is in `new_survivors`, exit 1 | P1 |
| B | The id of copy L, with `copies: [S]` (the baseline ran L and S) | Runs operator S only | L is `not_run`, S is in `new_survivors`, exit 1 | P2 |
| C | Both ids (a report from before 1.8.0, which ran both copies) | Keeps L, drops S | S is in `fixed_survivors`. No new survivor, exit 0 | The issue's probe |

The kept copy changes when the `--operators` list changes, or when a release changes the registry order. Case C is the form in the issue text. Cases A and B give a false exit 1, which the issue did not see.

**#570.** `CLI.execute` passes `partial: config.fail_fast || !config.only.nil?` to `Baseline#diff`. `Baseline#diff` uses it only for the fixed-survivor list. Two defects stay:

1. **`--fail-fast` can miss a new survivor.** The run stops at the first survivor. If the baseline already has that one, the run never reaches a later new survivor, and it exits 0 (probe P4).
2. **The score of a part is compared with the score of the whole.** This holds for `--fail-fast` and for `--only`. It can hide a drop, and it can report a drop that is not there (probes P5 and P6).

`docs/ci.md` tells the user to pass `--no-fail-fast`. Nothing enforces it.

**#343.** The issue lists four limits. All four are fixed on `integration/v2.0`:

| Limit in #343 | Fixed by (on `integration/v2.0`) | Test | What stays open |
|---|---|---|---|
| 1. A foreign stored path never counts as fixed | `Baseline#absent_status` gives the status `foreign_path`, and the human report explains it | `test_an_absent_survivor_with_a_path_from_another_machine_is_foreign_path`, `test_human_report_explains_foreign_path` (`test/baseline_test.rb`) | #567, item 2 |
| 2. The Action checks `baseline.incomplete` only for JSON | `action.yml` refuses a gem older than 2.0.0 when the format is not `json` and a baseline is set | Harness cases `case26` to `case26i` (`test/fixtures/action_harness.sh`) | #568 |
| 3. The score-drop check compares rounded scores | `Baseline#score_dropped?` compares the exact counts | `test_a_drop_smaller_than_the_rounding_is_a_score_drop`, `test_score_drop_matches_the_exact_rule_for_many_counts` | #567, item 1 |
| 4. The HTML report has no baseline section | `Reporter#baseline_html` prints the lines of the human report | `test_baseline_section_holds_the_same_lines_as_the_human_report` and the three tests beside it (`test/html_reporter_test.rb`) | Nothing |

The issue is still open for two reasons. Its four boxes are not ticked. And the squash commit of #314 has no closing word for it, so it does not close when `integration/v2.0` goes to `main`.

### Probes run for this plan

All probes ran on 2026-11-29 in a scratch worktree of `origin/integration/v2.0` at `1bec6cdb`. "Trial" means `plans/20-J-trial.patch` applied by hand.

**Fixture for P1 to P3.** `g.rb` holds `class G`, with `def a` that returns `"hi"` and `def b(x)` that returns `x + 1`. `g_test.rb` asserts `G.new.a` and `assert_equal 2, G.new.b(1)`. `literal_mutation` and `string_literal` both turn `"hi"` into `""`. The id of the `literal_mutation` copy is `f479f3c58636`. The id of the `string_literal` copy is `fc98a5d59649`.

- **P1. Case A.** Baseline: `mutineer run g.rb --test g_test.rb --operators string_literal --format json`. It has 1 survivor, `fc98a5d59649`. Then `--operators literal_mutation,string_literal --baseline <file>`: exit 1, `new_survivors` is `[f479f3c58636]`, `fixed_survivors` is `[fc98a5d59649]`, and the survivor row has `copies: ["fc98a5d59649"]`. With the trial: exit 0, and both lists are empty.
- **P2. Case B.** Baseline with both operators: 3 mutants, 2 killed, 1 survivor `f479f3c58636` with `copies: ["fc98a5d59649"]`, score 66.7. Then `--operators string_literal --baseline <file>`: exit 1, `new_survivors` is `[fc98a5d59649]`, `unverified_survivors` is `[f479f3c58636, not_run]`, and `score_dropped` is true (66.7 to 0.0). With the trial: both lists are empty. The exit code stays 1, because the score of one operator is compared with the score of two. That is limit L1.
- **P3. Control.** The baseline of P2 and the same two operators: exit 0, and all three lists are empty, before and after the trial.

**Fixture for P4 to P8.** `test/fixtures/calculator.rb` and a copy of `calculator_strong_test.rb`, with operator `arithmetic` (6 mutants, in the order add, subtract, multiply, divide, modulo, power). The baseline test file checks `divide(1, 1)` and `modulo(0, 1)`, so the baseline has 2 survivors (`Calculator#divide`, `Calculator#modulo`) and the score 66.7. Then the test of `power` changes to `power(1, 1)`, so `Calculator#power` is a new survivor.

- **P4. `--fail-fast` misses the new survivor.** The full run exits 1 and names `Calculator#power` as new. The same run with `--fail-fast` runs 4 mutants (3 killed, then `Calculator#divide` survives), has the score 75.0, prints "OK: no regression vs baseline" and exits 0. With the trial: exit 2 before the run, with the message of KTD3.
- **P5. `--only` reports a drop that is not there.** `--only Calculator#divide --baseline <file>`: 1 mutant, score 0.0, `score_dropped` true, 0 new survivors, exit 1. With the trial: `score_comparable` is false, the human report holds the line of KTD5a, and the exit code is 0.
- **P6. `--only` shows the two scores as comparable.** `--only Calculator#add --baseline <file>`: score 100.0 against 66.7, `score_comparable` true, exit 0.
- **P7. `--only` keeps the new-survivor check.** With the trial, `--only Calculator#power --baseline <file>` exits 1.
- **P8. Where the setting comes from.** With the trial and `fail_fast: true` in `.mutineer.yml`: exit 2, and the message ends with "pass --no-fail-fast to run without it". With `--no-fail-fast` the run starts and exits 1 for `Calculator#power`. With `baseline:` in the file and a typed `--fail-fast`: exit 2, and the message ends with "run without --fail-fast, or remove baseline: from .mutineer.yml". A dry run with `fail_fast` and `baseline` set exits 2 too. With a `--test` glob that matches nothing and the same flag pair, the `--test` error shows first, also with exit 2 (KTD4).
- **P8a. AE2.** A source with `def a` only. The baseline with both operators has 1 survivor with a `copies` list and the score 0.0. With the trial, the run with `--operators string_literal --baseline <file>` exits 0, and all three baseline lists are empty.
- **P9. A baseline written under `--fail-fast`.** The report has 1 survivor and no marker. A full run against it, with no code change, exits 1 with a "new" survivor. That is limit L2.
- **P10. The existing tests with the trial.** `test/baseline_test.rb`: 65 runs, 0 failures. `test/cli_test.rb -n "/baseline|fail_fast|only_|matrix/"`: 31 runs, 1 failure, `test_fail_fast_keeps_absent_baseline_survivors_out_of_fixed`. U2 replaces that test. `test/reporter_test.rb`, `test/json_reporter_test.rb` and `test/html_reporter_test.rb`: 0 failures.
- **P11. How often a repeat exists.** A dry run of mutineer's own `lib` (89 sources). Default operators: 7,312 mutants, 0 dropped. All 22 operators: 29,512 mutants, 1,588 dropped (5.1% of the candidates). So #566 needs opt-in operators, and a change of the operator list or of the registry order between the baseline and the run.

### Requirements

**A dropped repeat is the same mutant (U1, #566)**

- R1. `Baseline#diff` takes the copy map of the current run: `copies:`, kept id to the list of dropped ids, default `{}`.
- R2. The ids of a current result are its own id and the ids in `copies[id]`. The ids of a stored survivor are its `id` and the ids in its `copies` list. A stored `copies` value that is not an array counts as empty.
- R3. A stored survivor matches each current result that shares one id of R2 with it. When it matches results of more than one kind, the worst kind wins: a survivor first, then an undecided result, then a kill or an ignore.
- R4. A current survivor is in `new_survivors` only when none of its ids is an id of a stored survivor.
- R5. A stored survivor gets the verdict of the result that wins in R3: no list for a survivor, `unverified_survivors` with the status for an undecided result, `fixed_survivors` for a kill or an ignore.
- R6. With `copies: {}` and no stored `copies`, every answer is the same as before U1. The proof is that `test/baseline_test.rb` stays green with no edit to an existing test.
- R7. `CLI.execute` passes `extras.fetch(:copies, {})`. The three backends give the same map, because all three use `JobPlan.collect_jobs`.

**No partial run under `--baseline` (U2, #570)**

- R8. A `run` with a baseline and `fail_fast` on exits 2 before any test runs. This holds for the flag and for the file key, on each side, and for a dry run.
- R9. The message names where each setting comes from (`Config#origin`) and says why. It ends with a way out for each origin except two typed flags (KTD3).
- R10. `Baseline#diff` with `partial: true` sets `score_comparable` to false and `score_drop` to false. `CLI.execute` passes `partial: !config.only.nil?`.
- R11. Under `--only`, a new survivor still sets `regressed`, and an incomplete run still fails. The fixed-survivor rule for a partial run does not change.
- R12. No backend gets its own check. The one check in `CLI.validate!` covers the in-process, daemon and `--test-command` runs, and the Action.

**Close-out and docs (U3, and each unit)**

- R13. Each contract copy changes in the commit that makes it false: the `--help` text, `README.md`, `docs/index.md`, `docs/cli.md`, `docs/ci.md`, `docs/results.md`, `docs/json-schema.md`, `action.yml`, `STABILITY.md`, `CHANGELOG.md`.
- R13a. The report line for a skipped score check names its possible causes, `--only` included.
- R14. `STABILITY.md` "2.0 changes" names each change of U1 and U2 that can change an exit code.
- R15. Each limit this plan leaves open has an issue, and the code and the docs cite its number.
- R16. `Reporter::SCHEMA_VERSION` does not change. No JSON key is added or removed.
- R17. #343 has its four boxes ticked and a comment that names the fix of each limit. The U3 commit body holds `Closes #343`.

### Acceptance Examples

Each example is a probe of this plan. The values come from the probes.

- AE1. **Covers R3, R4, R5.** P1 after U1: exit 0, `baseline.new_survivors` and `baseline.fixed_survivors` are empty, and `survivors[0].copies` holds the stored id.
- AE2. **Covers R2, R3, R4.** A baseline of both operators on a file with only `def a` (1 survivor, score 0.0), then a run of `string_literal` only: exit 0, and all three baseline lists are empty.
- AE3. **Covers R5.** A stored id that is a copy of a killed mutant is in `fixed_survivors`. A stored id that is a copy of an errored mutant is in `unverified_survivors` with the status `error`.
- AE4. **Covers R8, R9.** P4 after U2: exit 2, no mutant runs, and stderr holds `mutineer: --baseline cannot be combined with --fail-fast (a fail-fast run stops at the first survivor, so it can miss a new survivor)`.
- AE5. **Covers R8, R9.** P8 after U2: with `fail_fast: true` in the file, stderr names `fail_fast in .mutineer.yml` and ends with `; pass --no-fail-fast to run without it)`. With `--no-fail-fast` the run starts. With `baseline:` in the file and a typed `--fail-fast`, stderr ends with `; run without --fail-fast, or remove baseline: from .mutineer.yml)`.
- AE6. **Covers R10, R13a.** P5 after U2: exit 0, `baseline.score_comparable` is false, `baseline.score_dropped` is false, and the human report holds the line of KTD5a.
- AE7. **Covers R11.** P7 after U2: exit 1, and `baseline.new_survivors` names `Calculator#power`.

### Scope Boundaries

Considered and not built:

- **`--fail-fast` that stops at the first new survivor.** It gives the flag a second meaning, it needs the baseline ids in the stop rule of three backends, and its score is still partial. See D2.
- **A check for a run with fewer sources or operators than the baseline.** The stored report does not record its operators, so the check needs a new report key. Limit L1.
- **A refusal of a baseline that a `--fail-fast` or `--only` run wrote.** The stored report has no marker for it. Limit L2.
- **A new key in the `baseline` block that names a match made through a copy.** In cases A and C the survivor row of this run lists its `copies`. In case B the link is in the stored report only. `docs/results.md` gets one sentence that says where to look (U1). Nobody asked for more.
- **A `--no-baseline` flag.** A `baseline:` key in `.mutineer.yml` has no flag that turns it off for one run. With U2, a typed `--fail-fast` in such a project always exits 2. The message says so (KTD3), and `docs/ci.md` already tells the user to keep `baseline:` out of the file. A new public flag is more than #570 asks.
- **A warning in a 1.x release for `--baseline` with `--fail-fast`.** That is a change on `main`. See D5.
- **#584 (a preflight exit 2 in the Action leaves the `exit-code` output empty).** It changes `action.yml` only, for every preflight, and it has the label `backlog`. It does not touch `baseline.rb`. With U2, the new exit 2 comes from the CLI, so the Action sets the output. See D7.
- **A harness case in `test/fixtures/action_harness.sh`.** The harness runs a stub in place of the gem, so it cannot show the CLI check.

### Corrections to the issues

1. **#566 says "The gate does not fail on it".** True only for case C. Cases A and B give exit 1 with no real regression (probes P1 and P2).
2. **#566 says to treat "a stored id that is a copy of a current survivor as still surviving".** That covers cases A and C. Case B needs the other direction: the stored survivor's own `copies` list. U1 does both.
3. **#566 says the second form was "read from the code and not probed".** Probe P2 reproduces it.
4. **#570 offers "refuse or fail" for `--fail-fast`.** This plan takes "refuse" (exit 2). A failed gate (exit 1, or 3 after 20-D) would say that the tests or the run are bad. The flags are bad.
5. **The comment on #343 says "All four limits are fixed on pull request #314".** True, and #314 is merged into `integration/v2.0`. The boxes in the issue body are still empty.
6. **`docs/json-schema.md` says a run that is partial by design "(`--fail-fast`, `--only`)" is not incomplete.** After U2 no `--baseline` run is partial through `--fail-fast`. U2 changes the row.

---

## Planning Contract

### Key Technical Decisions

- KTD1. **One mutant, many ids, and the link comes from data that both reports already hold.** The current run gives `extras[:copies]`. The stored report gives `survivors[].copies` (since gem 1.9.0, schema `1.10`, #374). `Baseline#diff` reads both. No new report key and no schema change. `Triage` already treats a copy id as a name of the kept mutant (`lib/mutineer/triage.rb`, `copy_owner`), so the rule is not new to the code. Governs R1 to R6.
- KTD2. **The link sits in the two lookup helpers, not in the loop.** `match_index` adds each copy id of a result as one more key for that result. `stored_match` looks up the stored own id, then each stored copy id. The loop over `@survivors` and its three indexes stay as they are, in their order: survivors, then undecided results, then kills and ignores. That order is the "worst kind wins" rule of R3, and it is the safe side: a stored edit that still survives under one of its ids is never listed as fixed. No rule says "an own id wins over a copy": one run never has an id as a result and as a copy (`JobPlan.collect_jobs` gives a dropped repeat no job), so `match_index` needs one pass. Governs R3, R5.
- KTD3. **`--baseline` with `fail_fast` is a usage error, in the form of the `--matrix` rule.** `CLI.validate_matrix!` already refuses `--matrix` with `--fail-fast`, with the text "a fail-fast run is partial". The new check uses the same message form and the same hint rule. The text:

  ```text
  mutineer: <origin of baseline> cannot be combined with <origin of fail_fast> (a fail-fast run stops at the first survivor, so it can miss a new survivor<hint>)
  ```

  `<hint>` depends on where the two settings come from:

  | `fail_fast` from | `baseline` from | `<hint>` |
  |---|---|---|
  | `.mutineer.yml` | flag or file | `; pass --no-fail-fast to run without it` |
  | `--fail-fast` | `.mutineer.yml` | `; run without --fail-fast, or remove baseline: from .mutineer.yml` |
  | `--fail-fast` | `--baseline` | empty: the user typed both flags |

  The second row differs from `validate_matrix!`, which has `--no-matrix`. No flag turns a `baseline:` key off, so the message names the two ways out. Governs R8, R9.
- KTD4. **One call site, in `CLI.validate!`.** Put the call right after the `validate_test_command!` line, before the `--since`, `--output` and baseline-file checks. A flag conflict is then reported before a missing file. `validate!` runs for each `run`, a dry run included, and before each backend starts. `validate_matrix!` has a second, earlier call in `CLI.start`, so that a `--test` shape error does not hide a matrix conflict (#407). This check does not get one: when both mistakes exist, the `--test` error shows first, both are exit 2, and the user sees this message on the next try. `mutineer config baseline` and `mutineer migrate` do not call `validate!`, so both keep their behaviour. Governs R8, R12.
- KTD5. **`--only` keeps its baseline run, without the score check.** A `--only` run with a baseline has a use that tests pin: it checks that one method's survivor is fixed (`test_only_reports_the_killed_baseline_survivor_as_fixed`). So it is not refused. Its score covers one method, so `Baseline#diff` treats `partial:` as it treats a diff-scoped side: `score_comparable` is false, and the reports say that the check was skipped. The Action summary text for `score_comparable: false` gives its reason ("the two scores do not share a comparable denominator") and needs no change. Governs R10, R11.
- KTD5a. **The report line for a skipped check names its causes.** Today `Reporter#baseline_lines` prints "score-drop check skipped (scores not comparable)". Under `--only` a reader cannot tell why. The reporter does not know which cause applies, and a new `Delta` field for it is more than the line needs. So the one line lists the causes: `score-drop check skipped (scores not comparable: a --since or --only run scores part of the baseline, or a score is missing)`. No test on `1bec6cdb` asserts the old text (`grep -rn "score-drop check skipped" test` prints nothing). The human and HTML reports share the line. The verdict line after it stays "OK: no regression vs baseline": the line before it says which check did not run. Governs R13a.
- KTD6. **The `partial:` keyword of `Baseline#diff` stays.** After U2 the CLI sets it for `--only` alone. A program that calls `Baseline#diff` with `partial: true` gets the new score rule too.
- KTD7. **No code for #343.** The four limits are fixed. Each `#343` comment in `lib/`, `action.yml` and the tests says why a line exists. None cites #343 as an open limit, so no citation moves.
- KTD8. **Three commits, in this order: U1, U2, U3.** One commit for each issue (`RULES.md`, builder rule 3). Each commit body holds its closing line (`Closes #566`, `Closes #570`, `Closes #343`). A squash merge keeps the commit bodies in its message, so each issue closes when `integration/v2.0` goes to `main`.

### Decisions for David

The run takes the recommended option. Each row names the other option.

| # | Choice | Recommended (taken) | Why | Other option |
|---|---|---|---|---|
| D1 | #566: which links make two ids one mutant? | Both directions: the copy map of this run, and the `copies` list of the stored survivor. | Probe P2 shows that the stored direction gives a false new survivor too. It costs two more lines. | This run's copy map only, as the issue text says. Case B then stays wrong. |
| D2 | #570: `--baseline` with `fail_fast` on. | Exit 2 before the run, with a hint. | `--matrix` already does this for the same reason. The docs already tell the user to pass `--no-fail-fast`. | `--fail-fast` stops at the first new survivor. Or: run to the end and warn that `fail_fast` was ignored. |
| D2a | A project with `baseline:` in `.mutineer.yml` cannot run `--fail-fast` after D2. | Say so in the message and in the docs. No new flag. | `docs/ci.md` already tells the user to keep `baseline:` out of the file and to pass it in the gate job. | Add `--no-baseline`, in the form of `--no-since`. It is a new public flag in the 2.0 contract. |
| D3 | #570: `--baseline` with `--only`. | Keep the run. Skip the score check and say so. New survivors still fail. | Tests pin the use (verify one method's fix). `--since` works the same way. | Exit 2, as for `fail_fast`. |
| D4 | Does the `fail_fast` check apply to a dry run? | Yes. | A dry run shows what the real run does with the same flags. A bad baseline file already exits 2 in a dry run. | Skip the check under `--dry-run`, because a dry run compares nothing. |
| D5 | A notice in a 1.x release for `--baseline` with `fail_fast`. | None. `STABILITY.md` and the CHANGELOG name the break. | The docs already require `--no-fail-fast`. A notice needs a change on `main` and a 1.11.x release. | A stderr notice on `main`, like the `--rails` notice of 1.8.0. |
| D6 | #343: close it now, or with the code? | Tick the boxes and comment now. Close it through `Closes #343` in the commit body, when `integration/v2.0` goes to `main`. | The released 1.x gem still has the four limits. #283 and #286 also stay open until then. | Close #343 by hand when this pull request merges into `integration/v2.0`. |
| D7 | #584 in this group? | No. | It is an Action change for every preflight, with the label `backlog`. | Add it as a fourth unit. It is about 15 lines of Bash and one harness check. |
| D8 | Label of limit L1 (a run with fewer sources or operators compares a partial score). | `backlog`. | The docs state the rule (`docs/ci.md`, `docs/cli.md`). The fix needs a new report key. The usual result is a loud false failure, with the `not_run` list in the report. | `v2.0`, because the fix can change an exit code. |
| D9 | The pull request label `breaking change`. | Yes. | U2 turns a run that exited 0 or 1 into exit 2. | No label, if David counts a refused flag pair as a fix. |

### Assumptions

- A1. Group 20-D is merged. The builder checks with `git grep -n "id_map" origin/integration/v2.0 -- lib/mutineer/baseline.rb` (expected: no hit) and `git grep -n "def strategy\|attr_reader.*strategy" origin/integration/v2.0 -- lib/mutineer/baseline.rb` (expected: one hit). If `id_map` is still there, stop and set 20-J to `waiting`.
- A2. After 20-D, `match_index` takes the results only and returns one hash of id to result, and `stored_match` takes the index and the stored survivor. If 20-D left another shape, keep the rule of KTD2 and adapt the code. The trial patch shows the same rule on the code before 20-D.
- A3. `Baseline#diff` has one caller in `lib/`: `CLI.execute`. The builder checks with `git grep -n "\.diff(" origin/integration/v2.0 -- lib`.
- A4. 20-E changes the mutant id format (#508, id format 3 in its trial). U1 does not depend on the format: it compares ids as text, and a stored `copies` list has the format of the stored `id`. How a baseline of another id format is refused or migrated is 20-E's work. 20-E must keep the `copies` extra of `JobPlan.collect_jobs` (kept id to dropped ids). The builder checks with `git grep -n "copies\[kept_id\]" origin/integration/v2.0 -- lib/mutineer/job_plan.rb`.
- A5. 20-D added the list "Upgrade from 1.x" to `CHANGELOG.md` (its plan, 20-D1 U6 step 2). 20-D is a hard dependency, so the list exists. The builder finds it with `grep -n "Upgrade from 1.x" CHANGELOG.md`. If 20-D gave it another heading, use that list.
- A6. 20-D changed the exit code of an incomplete `--baseline` run from 1 to 3. This plan writes "fails" for that case and does not name the code.

### Places that compare reports or expect fixed text

- `test/cli_test.rb`, `test_fail_fast_keeps_absent_baseline_survivors_out_of_fixed`: U2 replaces it (probe P10).
- `test/cli_test.rb`, `test_only_reports_the_killed_baseline_survivor_as_fixed`: stays green. U2 adds one assertion to it.
- `test/baseline_test.rb`: every existing test stays green with no edit (probe P10: 65 runs, 0 failures with the trial). That is the proof of R6. The tests that pass `partial: true` assert no score field.
- No test asserts the text "score-drop check skipped" today, so KTD5a breaks none.
- `test/cli_test.rb`, the `--matrix` conflict tests: no edit. The matrix check still runs first.
- `test/docs_contract_test.rb` and `rake docs:check`: they compare the generated contract blocks. `docs/fragments/contract.yml` does not change: its exit 2 row says "Usage / invalid-flag error", which covers the new case.
- `action.yml`, the step summary: the `jq` text for `score_comparable == false` exists and gives its reason. No Bash changes.
- `rake/fizzy_sample.rb`: the sample run uses no baseline. No change.
- `test/fixtures/rails_app/bin/dogfood`: its baseline lines use neither `--fail-fast` nor `--only`. No change.

---

## Implementation Units

### U1. A dropped repeat is the same mutant (#566)

- **Goal:** `Baseline#diff` treats a stored survivor and a current result as one mutant when one report lists the other id as a dropped repeat.
- **Requirements:** R1 to R7, R13, R14, R16.
- **Dependencies:** group 20-D merged (A1).
- **Commit:** `fix: a baseline survivor that is a dropped repeat of a current mutant is the same mutant (#566)`. Body: `Closes #566`.
- **Files:**
  - `lib/mutineer/baseline.rb`
  - `lib/mutineer/cli.rb`
  - `test/baseline_test.rb`
  - `test/cli_test.rb`
  - `docs/json-schema.md`
  - `docs/results.md`
  - `STABILITY.md`
  - `CHANGELOG.md`
  - `.expectation-fit/decisions/json-schema-and-baseline.md`
- **Approach:**
  1. `Baseline#diff`: add the keyword `copies: {}` before `project_root:`. Add `@param copies [Hash{String => Array<String>}] this run's kept id => the ids it dropped as repeats of that edit ({JobPlan.collect_jobs}, #566).`
  2. In `Baseline#diff`, the stored id set: `baseline_ids = @survivors.flat_map { |h| stored_ids(h) }.to_set`.
  3. In `Baseline#diff`, the new-survivor rule: a current survivor `r` is new unless `[r.id, *copies.fetch(r.id, [])].any? { |id| baseline_ids.include?(id) }`.
  4. Pass `copies` to the three `match_index` calls (survivors, undecided results, kills and ignores).
  5. `match_index(results, copies)`:

     ```ruby
     index = {}
     results.each do |r|
       next if r.id.nil?

       # The ids this run dropped as repeats of r name r too (#566).
       [r.id, *copies.fetch(r.id, [])].each { |id| index[id] ||= r }
     end
     index
     ```

     Before the build, check the claim of KTD2 on the head: in `JobPlan.collect_jobs`, a repeat takes `next` before it gets a job, so no id is a result and a copy in one run. If that is false on the head, use two passes (every own id first, then the copies) and add a test for the tie.

  6. `stored_match(index, stored)`: `index.values_at(*stored_ids(stored)).compact.first`.
  7. New private method, with a YARD comment (`yard:strict` needs it):

     ```ruby
     # Every id that names a stored survivor: its own id first, then the ids
     # its report listed as dropped repeats of the same edit (`copies`, #566).
     # A `copies` value that is not a list counts as none.
     #
     # @param stored [Hash] a stored survivor.
     # @return [Array<String>]
     def stored_ids(stored)
       listed = stored["copies"]
       [stored["id"], *(listed.is_a?(Array) ? listed : [])]
     end
     ```

  8. Comments in `lib/mutineer/baseline.rb`: in the `Delta` comment, add to `new_survivors` and `fixed_survivors` one sentence: an id that either report lists as a dropped repeat (`copies`) names the same mutant. Add one paragraph to the comment of `diff` with the links of R2 and the "worst kind wins" rule of R3.
  9. `CLI.execute`: add `copies: extras.fetch(:copies, {}),` to the `Baseline#diff` call.
  10. `docs/json-schema.md`, the `baseline` section. In the sentence before the table ("matched by `id`"), add: "A dropped repeat of an edit names the same mutant: a stored survivor also matches through an id in its own `copies` list, and through an id that this run lists in `copies` on a current mutant (#566)." In the `new_survivors[]` row, change "absent in the baseline" to "absent in the baseline under each of their ids (`id` and `copies`)".
  10a. `docs/results.md`, the paragraph that starts "Two changes on one line that produce the same source are one edit": add after the sentence on `copies`: "`--baseline` treats a dropped copy as the mutant it repeats. A baseline survivor also matches through an id in `copies`, in the baseline report or in this run's report (#566)."
  11. `STABILITY.md`, "2.0 changes": add this item after "The `--baseline` score-drop check uses the exact counts":

      ```text
      - **`--baseline` treats a dropped repeat as the same mutant.** Documented only.
        Two operators can make the same edit. One copy runs, and the report lists the other id in `copies`.
        In 1.x, a change of the operator list can change which copy runs. The stored id then reads as fixed, and the copy that runs reads as a new survivor (exit 1).
        In 2.0 both ids name one mutant, so that survivor is not fixed and not new. The run can still exit 1 for another reason, for example the score check when the operator list changed.
      ```

  12. `CHANGELOG.md`, `## [Unreleased]`, `### Fixed`: "**`--baseline` matches a dropped repeat of an edit (#566).** Two operators can make the same edit, and only one copy runs. When the baseline and the run kept different copies, the stored survivor read as fixed and the same edit read as a new survivor, so `--baseline` could exit 1 with no real regression. A stored survivor now also matches through the ids in `copies`, in the baseline report and in this run. The exit code of such a run can change from 1 to 0."
  13. `.expectation-fit/decisions/json-schema-and-baseline.md`: add one line: "**A Copy Names The Same Mutant.** In `Baseline#diff`, a stored survivor and a current result are one mutant when they share an id, when this run dropped the stored id as a repeat of the result (`copies` of the run), or when the stored report lists the result's id in the survivor's `copies`. When the stored survivor matches more than one current result, a survivor wins, then an undecided result, then a kill or an ignore. (#566)"
- **Patterns to follow:** `Triage` (`copy_owner`) for "a copy id names the kept mutant", and its guard for a `copies` value that is not a list.
- **Test scenarios** (`test/baseline_test.rb`, with the helpers `baseline_doc`, `survivor`, `as_status`, `agg`, `unverified`). The first four fail before the change. R6 needs no new test: the existing tests of this file stay green with no edit.
  - `test_a_stored_id_dropped_as_a_repeat_of_a_current_survivor_is_not_fixed_and_not_new`: stored `%w[copy]`, current `survivor("kept")`, `copies: { "kept" => ["copy"] }`. Assert: `new_survivors`, `fixed_survivors` and `unverified_survivors` are empty, and `regressed` is false. Then the issue's form: stored `%w[kept copy]`, the same run. The same asserts.
  - `test_a_current_id_in_a_stored_copies_list_is_not_new`: a stored survivor hash with `"id" => "kept", "copies" => ["copy"]`, current `survivor("copy")`, no copy map. Assert: all three lists are empty.
  - `test_two_reports_that_kept_different_copies_match_through_a_shared_copy`: stored `"id" => "a", "copies" => ["c"]`, current `survivor("b")`, `copies: { "b" => ["c"] }`. Assert: all three lists are empty.
  - `test_a_stored_copy_gets_the_verdict_of_its_kept_mutant` ("Test the rule, not the example"): for each status in `killed`, `ignored`, `survived`, `error`, `timeout`, `no_coverage`, `ran_at_load`, `unplaceable`, `uncapturable` and `skipped`, build one result with the id `kept`. Diff the baseline `%w[kept]` with no copy map, and the baseline `%w[copy]` with `copies: { "kept" => ["copy"] }`. Assert that the two deltas put the stored survivor in the same list, with the same `status`, and that the two `new_survivors` lists are equal.
  - `test_a_stored_survivor_still_survives_when_one_of_its_ids_survives`: stored `"id" => "x", "copies" => ["y"]`. Current: `x` killed and `y` survived, as two results. Assert: `x` is not in `fixed_survivors` and `y` is not in `new_survivors`. A comment says that this is the safe side.
  - `test_a_stored_survivor_is_unverified_when_one_of_its_ids_is_undecided`: the same stored survivor. Current: `x` killed and `y` errored. Assert: `unverified(delta)` is `[%w[x error]]`, and `fixed_survivors` is empty.
  - `test_a_stored_copies_value_that_is_not_a_list_is_ignored`: `copies` as `nil`, a string, a hash and a number. Each gives the same delta as a stored survivor with no `copies` key.
  - `test_a_copy_of_a_mutant_that_did_not_run_is_not_run_in_a_partial_run`: stored `%w[copy]`, no result with the id `kept`, `partial: true`, `copies: { "kept" => ["copy"] }`. Assert: `[%w[copy not_run]]`.
- **Test scenarios** (`test/cli_test.rb`, "Repro becomes fixture"). Write the two files of probe P1 in a temp folder, as `test_dry_run_counts_a_dropped_copy_and_json_lists_its_id` does.
  - `test_baseline_matches_a_survivor_that_this_run_drops_as_a_repeat` (AE1): baseline with `--operators string_literal`, then the run with `literal_mutation,string_literal --baseline`. Assert: exit 0, `baseline.new_survivors` and `baseline.fixed_survivors` are empty, and `survivors[0]["copies"]` equals the list of the one stored id ("Assert the mechanism").
  - `test_baseline_matches_a_survivor_through_its_stored_copies` (AE2): a source with `def a` only. Baseline with both operators, then the run with `--operators string_literal --baseline`. Assert: exit 0, the stored survivor has a `copies` list, and all three baseline lists of the run are empty.
- **Verification:** the checks of the Verification Contract.

### U2. No `--baseline` under `--fail-fast`, and no score check under `--only` (#570)

- **Goal:** a `--baseline` run reaches every mutant it compares, or it says which check it skipped.
- **Requirements:** R8 to R16.
- **Dependencies:** none on U1. The follow-up issues L1 (#651) and L2 (#652) are filed first (step 1), because the code and the docs cite their numbers.
- **Commit:** `fix!: --baseline refuses --fail-fast, and skips the score check under --only (#570)`. Body: `Closes #570`.
- **Files:**
  - `lib/mutineer/cli.rb`
  - `lib/mutineer/baseline.rb`
  - `lib/mutineer/reporter.rb` (one text line and two comments)
  - `test/cli_test.rb`
  - `test/baseline_test.rb`
  - `test/reporter_test.rb`
  - `README.md`
  - `docs/index.md`
  - `docs/cli.md`
  - `docs/ci.md`
  - `docs/json-schema.md`
  - `action.yml` (the description of the `baseline` input only)
  - `STABILITY.md`
  - `CHANGELOG.md`
  - `.expectation-fit/decisions/json-schema-and-baseline.md`
- **Approach:**
  1. File the two issues of "Limits left open" (L1 and L2), each with its four labels. Use the numbers in steps 5 and 9.
  2. New method in `lib/mutineer/cli.rb`, placed after `validate_matrix!`:

     ```ruby
     # --baseline needs a run that reaches every mutant. --fail-fast stops at the
     # first survivor, which can be one the baseline already has, so a later new
     # survivor is never found (#570). A usage error (exit 2), like --matrix
     # with --fail-fast.
     #
     # @api private
     # @param config [Mutineer::Config] run configuration (baseline set).
     # @return [void]
     def self.validate_baseline!(config)
       return unless config.fail_fast

       hint = if config.origin(:fail_fast) != "--fail-fast" then "; pass --no-fail-fast to run without it"
              # No flag turns a baseline: key off, so name both ways out.
              elsif config.origin(:baseline) != "--baseline" then "; run without --fail-fast, or remove baseline: from .mutineer.yml"
              else ""
              end
       warn "mutineer: #{config.origin(:baseline)} cannot be combined with #{config.origin(:fail_fast)} " \
            "(a fail-fast run stops at the first survivor, so it can miss a new survivor#{hint})"
       exit 2
     end
     ```

  3. `CLI.validate!`: add `validate_baseline!(config) if config.baseline` on the line after `validate_test_command!(config) if config.test_command` (KTD4).
  4. `CLI.execute`: change `partial: config.fail_fast || !config.only.nil?` to `partial: !config.only.nil?`. In the comment above the call, add: "An `--only` run is a partial run. It keeps the new-survivor check and skips the score check. `--fail-fast` never gets here (`validate_baseline!`)."
  5. `Baseline#diff`: `comparable = unscoped && !partial && !@score.nil? && !current_score.nil?`. Change the comment above that line: a partial run (`--only`) scores a part of the mutants, so its score has another denominator too. Add: "A run with fewer sources or operators than the baseline run is not detected (#651)."
  5a. `Reporter#baseline_lines`: the line for `!delta.score_comparable` prints the text of KTD5a. Change the comment above it, and the comment above `score_comparable:` in `Reporter#baseline_json`: add "or a partial run (`--only`)" to the causes.
  6. Comments in `lib/mutineer/baseline.rb`: in the `Delta` comment, `score_drop` and `score_comparable` name "a partial run (`partial: true`)" beside the diff-scoped side. In the comment of `diff`, the paragraph on `partial:` names `--only` alone, and says that the score check is skipped.
  7. `BANNER` in `lib/mutineer/cli.rb`. In the `--baseline` text, add at the end, inside the bracket of "(CI delta gate)" or after it: "Not with --fail-fast (exit 2). --only skips the score check". In the `--fail-fast` text: "Stop at the first surviving mutant; not with --baseline (--no-fail-fast beats a .mutineer.yml fail_fast:)". Keep the column layout of the lines beside them.
  8. `README.md` and `docs/cli.md`, the `--baseline FILE` rows: add "Not with `--fail-fast` (exit 2). Under `--only` the score check is skipped." `docs/index.md`, the `--baseline FILE` row: change the bracket to "(score drop is skipped under `--since` and `--only`, whose scores have a different denominator)" and add "Not with `--fail-fast` (exit 2)." `docs/cli.md`, the `--[no-]fail-fast` row: "Stop at first survivor. Not with `--baseline` (exit 2)". `docs/cli.md`, the `baseline` config key row: add "Not with `fail_fast: true` (exit 2). A `baseline:` key refuses each `--fail-fast` run of the project, and no flag turns the key off for one run."
  9. `docs/json-schema.md`, the `baseline` table:
     - `score_comparable`: "True when the two scores share a denominator: neither side was diff-scoped, the run was not narrowed by `--only`, and both scores are non-null. False means the score-drop check was skipped: do not render the scores as a comparison. A run with fewer sources or operators than the baseline run is not detected (#651). Changed in `2.0`: false under `--only` (#570)."
     - `incomplete`: change "(`--fail-fast`, `--only`)" to "(`--only`)".
     - `fixed_survivors[]`: change "Under `--only` or `--fail-fast`" to "Under `--only`".
     - `unverified_survivors[]`: remove "`--fail-fast`," from the list of what gives `not_run`.
     - After the table, add: "`--baseline` with `fail_fast` on exits 2 before the run: a fail-fast run stops at the first survivor and can miss a new one (#570). A report that a `--fail-fast` or `--only` run wrote is not refused as a baseline (#652)."
  10. `docs/ci.md`. In the table at the top, the "Baseline" row: change "A full run (`--no-since` or `since: none`) also fails on a score drop." to "A full run (`--no-since` or `since: none`, and no `--only`) also fails on a score drop." In the section "Baseline": change "It checks score drops only on full runs; a `--since` run skips that check." to "It checks score drops only on full runs: a `--since` run and an `--only` run skip that check." After the command block, add: "A `--baseline` run must reach every mutant. With `fail_fast` on, Mutineer 2.0 exits 2 before the run. Pass `--no-fail-fast`, as the commands on this page do." In the Action section, beside the first example with `extra-args: "--no-fail-fast"`, add: "Keep `--no-fail-fast` in `extra-args` when `.mutineer.yml` sets `fail_fast: true`. Without it the step fails with exit 2, and the reason is in the step log."
  11. `action.yml`, the description of the `baseline` input: add the sentence "If `.mutineer.yml` sets `fail_fast: true`, pass `--no-fail-fast` in `extra-args`: mutineer 2.0 exits 2 for a baseline with fail-fast." No Bash changes (the rule "Shell passes values, never parses them"). If `docs/ci.md` or `README.md` holds a copy of that description, change the copy too.
  12. `STABILITY.md`, "2.0 changes": add these two items after the item of U1:

      ```text
      - **`--baseline` refuses `--fail-fast`.** Documented only.
        In 1.x a `--baseline` run under `--fail-fast` stops at the first survivor. It can exit 0 with a new survivor that it did not reach.
        In 2.0 that run exits 2 before it starts.
        Pass `--no-fail-fast` in the job that uses the baseline.
      - **`--baseline` skips the score check under `--only`.** Documented only.
        In 1.x a `--baseline` run under `--only` compares the score of the selected method with the score of the full baseline.
        In 2.0 that check is skipped, and `baseline.score_comparable` is false. A new survivor still exits 1.
      ```

  13. `CHANGELOG.md`, `## [Unreleased]`, `### Changed`: "**Breaking: `--baseline` refuses `--fail-fast`, and skips the score check under `--only` (#570).** A fail-fast run stops at the first survivor. When the baseline already had that survivor, the run never reached a later new one, and `--baseline` exited 0. `--baseline` with `--fail-fast` or `fail_fast: true` now exits 2 before the run: pass `--no-fail-fast`. Under `--only` the run scores one method, so its score is no longer compared with the full baseline: `baseline.score_comparable` is false, the reports say that the score check was skipped, and a new survivor still exits 1." In the #283 entry of the same section, change "Under `--only` or `--fail-fast`, known kills and ignores still count as fixes" to "Under `--only`, known kills and ignores still count as fixes". In the list "Upgrade from 1.x" (A5), add two items. (1) "A job that uses `--baseline` must not use fail-fast. Search `.mutineer.yml` for `fail_fast: true`, and search the CI scripts and the Action's `extra-args` for `--fail-fast`. Add `--no-fail-fast` to the job, or remove `--fail-fast` from it. The run exits 2 otherwise. A project with `baseline:` in `.mutineer.yml` cannot run `--fail-fast` at all: move the baseline to the `--baseline` flag of the gate job." (2) "A job that uses `--baseline` with `--only` no longer fails on a score drop. Remove `--only` from the job if it must check the score."
  14. `.expectation-fit/decisions/json-schema-and-baseline.md`: add one line: "**A Narrowed Run Has No Comparable Score.** `Baseline#diff` sets `score_comparable` false and skips the score-drop check when a side is diff-scoped (`--since`) or the run is narrowed by `--only`. `--baseline` with `fail_fast` on is a usage error (exit 2). (#570)"
  15. Sweep for copies, with two patterns. `grep -rn -i "only. or .--fail-fast\|--fail-fast., .--only\|fail-fast" README.md STABILITY.md action.yml docs/*.md docs/*.html docs/llms.txt skills/` finds each sentence that says a `--baseline` run can use `--fail-fast`. `grep -rn "baseline FILE\|score drop\|score drops" README.md docs/*.md docs/*.html docs/llms.txt skills/` finds each row that states the score rule and does not name `--fail-fast`. On `1bec6cdb` the hits that need a change are the ones named in steps 8 to 11.
- **Patterns to follow:** `CLI.validate_matrix!` and its tests (`test_matrix_with_fail_fast_exits_two`, `test_no_matrix_and_no_fail_fast_beat_the_config_file`). The `scoped:` rule of `Baseline#diff` for the score check.
- **Test scenarios** (`test/cli_test.rb`). Each uses `with_project` and a real baseline file, so the check is not hidden by a path error.
  - `test_baseline_with_fail_fast_exits_two_before_the_run` (AE4, and the repro of P4: "Repro becomes fixture"): the fixture of P4. Assert that the full run exits 1 and names `Calculator#power` in `baseline.new_survivors`. Then the same run with `--fail-fast`. Assert: exit 2, stderr holds `--baseline cannot be combined with --fail-fast` and `can miss a new survivor`, stderr holds neither `pass --no-fail-fast` nor `remove baseline:`, and stdout is empty (no mutant ran). A comment gives the result before the fix: 4 mutants, score 75.0, exit 0.
  - `test_baseline_with_fail_fast_from_the_config_file_names_the_file_and_the_way_out` (AE5): `fail_fast: true` in `.mutineer.yml`. Assert: exit 2, stderr holds `--baseline cannot be combined with fail_fast in .mutineer.yml` and `pass --no-fail-fast to run without it`. Then the same command with `--no-fail-fast`: stderr has no `cannot be combined`, and the exit code is 0 (the baseline and the run use the same tests). Then `baseline: base.json` in the file and `--fail-fast` typed: stderr holds `baseline in .mutineer.yml cannot be combined with --fail-fast` and `run without --fail-fast, or remove baseline: from .mutineer.yml`.
  - `test_baseline_with_fail_fast_exits_two_in_a_dry_run` (D4): the first command with `--dry-run`. Assert: exit 2 and the same message.
  - `test_matrix_conflict_is_reported_before_the_baseline_conflict`: `--matrix --fail-fast --baseline base.json`. Assert: stderr holds `--matrix cannot be combined with --fail-fast`.
  - `test_only_with_a_baseline_skips_the_score_check` (AE6): the fixture of P5. Assert: exit 0, `baseline.score_comparable` is false, `baseline.score_dropped` is false, `baseline.new_survivors` is empty. The same run in the human format holds the line of KTD5a, with the words `--only run`, and "OK: no regression vs baseline".
  - `test_only_with_a_baseline_still_fails_on_a_new_survivor` (AE7): the fixture of P7. Assert: exit 1 and the subject `Calculator#power` in `baseline.new_survivors`.
  - `test_only_reports_the_killed_baseline_survivor_as_fixed`: add `assert_equal false, doc["baseline"]["score_comparable"]`.
  - Delete `test_fail_fast_keeps_absent_baseline_survivors_out_of_fixed`. Its unit twin, `test_partial_run_reports_only_verified_fixed_survivors`, keeps the fixed-survivor rule for a partial run.
- **Test scenarios** (`test/baseline_test.rb`).
  - `test_a_partial_run_skips_the_score_check`: a baseline with the counts 9 killed and 1 survived, and a run of 1 survivor with a stored id. With `partial: true`: `score_comparable` is false, `score_drop` is false, `regressed` is false. With no keyword: `score_drop` is true. This fails before the change.
  - `test_a_partial_run_still_regresses_on_a_new_survivor`: the same baseline and a survivor with a new id, `partial: true`. Assert: `regressed` is true, and `score_comparable` is false.
  - `test_a_partial_incomplete_run_is_still_incomplete`: two errored results and `partial: true`. Assert: `incomplete` is true.
- **Test scenarios** (`test/reporter_test.rb`).
  - `test_a_skipped_score_check_names_its_causes`: a delta with `score_comparable: false`. The human report and the HTML report hold the line of KTD5a. A delta with `score_comparable: true` holds no line that starts with "score-drop check skipped".
- **Verification:** the checks of the Verification Contract.

### U3. Close out #343, and the plan copy

- **Goal:** #343 shows that its four limits are done, and it closes when the code is in `main`.
- **Requirements:** R15, R17.
- **Dependencies:** none.
- **Commit:** `docs: the plan for the baseline follow-ups (#343)`. Body: one sentence that the four limits of #343 are fixed in `7264b6d5`, then `Closes #343`.
- **Files:**
  - `docs/plans/2026-11-29-566-570-343-fix-baseline-followups-plan.md` (a copy of this file, `RULES.md`, builder rule 14)
- **Approach:**
  1. Check each row of the table in "Problem Frame", "#343" on the head: the function exists and the test is green. Use `git grep -n "def absent_status\|def score_dropped?\|def baseline_html" -- lib` and `git grep -n "2.0.0.A" -- action.yml`.
  2. Tick the four boxes in the body of #343: `gh issue view 343 --json body --jq .body`, change each `- [ ]` to `- [x]`, then `gh issue edit 343 --body-file <file>`. Change nothing else in the body.
  3. Comment on #343. Start with `**Claude:**`. Give the table of "Problem Frame", "#343": each limit, where it is fixed, and the issue that holds what stays open (#567, #568). Say that the fix is on `integration/v2.0` (commit `7264b6d5`, pull request #314), that the released 1.x gem still has the limits, and that the issue closes when 2.0 is in `main`.
  4. Copy this plan to `docs/plans/` with the file name above. In the copy, write the numbers of L1 (#651) and L2 (#652) where this plan named them.
  5. The pull request body: `Closes #566`, `Closes #570`, `Closes #343`, the table "Decisions for David" with D1 to D9 and D2a, the limits L1 and L2 with their issue numbers, "Planned by: Fable 5.2, effort high, 2026-11-29" and "Built by: <model>, effort <effort>".
- **Test scenarios:** none. The commit holds one doc file.
- **Verification:** `gh issue view 343 --json body --jq .body` shows four `- [x]` lines.

---

## Verification Contract

Set `LANG=en_US.UTF-8` and `LC_ALL=en_US.UTF-8` for every command. Run each check on the head commit, before each push.

| Check | Command | Proves |
|---|---|---|
| Zero-dependency suite | `bundle exec rake test` | R1 to R12, unit and CLI scenarios |
| Load smoke | `ruby -Ilib -e 'require "mutineer"'` | The gem loads |
| Docs coverage | `bundle exec rake yard:strict` | `stored_ids`, `validate_baseline!` and the new `@param` have comments |
| Generated docs | `bundle exec rake docs:check` | The contract copies are not stale |
| Website checks | The commands in `AGENTS.md`, "Website checks" | `docs/cli.md`, `docs/ci.md` and `docs/json-schema.md` build, and the browser tests pass |
| Only planned files | `git diff origin/integration/v2.0...HEAD --stat` | The diff holds only the files this plan names |
| One caller | `git grep -n "\.diff(" -- lib` | `CLI.execute` is the only caller of `Baseline#diff`, and it passes `copies:` |
| No partial flag for fail-fast | `git grep -n "partial:" -- lib/mutineer/cli.rb` | One hit, and it reads `!config.only.nil?` |
| The oracle | `test/integration_test.rb` is green with no edit | The exact-survivor oracle does not move |
| No schema or version change | `git diff origin/integration/v2.0...HEAD -- lib/mutineer/version.rb` prints nothing, and `git diff origin/integration/v2.0...HEAD -- lib/mutineer/reporter.rb \| grep -c SCHEMA_VERSION` prints 0. The reporter diff holds one text line and comment lines only | R16, and `RULES.md`, builder rule 13 |

Not needed: `bundle exec rake test:daemon`, the Minitest 6 run and the Prism 2 run. No daemon, reload, Minitest integration or parsing code changes. The check of U2 runs before each backend starts.

Score-model check: this plan adds no status, no exclusion and no count. The score, the denominator and `no_verdict` do not change. The score-drop check still compares exact counts (the rule "Gate on unrounded values"): U2 only decides when the check runs.

Then the pre-PR gate of `RULES.md`, builder rule 6: the author self-check skill, `/ce-code-review`, `/fit-review`, and `/cubic-loop` in local mode against `integration/v2.0`.

## Definition of Done

- U1, U2 and U3 are in the pull request, as three commits.
- AE1 to AE7 hold, and each one has its test.
- The pull request body is in What, Why, How form, has "Decisions for David" with D1 to D9 and D2a, has the three closing lines, names L1 and L2 with their numbers, and ends with the attribution line.
- The pull request has the base `integration/v2.0` and the labels `bug`, `v2.0`, `breaking change`, `priority: medium`, `risk: medium`.
- L1 and L2 exist with four labels each. #343 has four ticked boxes and the comment of U3.
- `STABILITY.md` "2.0 changes" has the three new items, and the list "Upgrade from 1.x" in `CHANGELOG.md` has the two new items.
- CI is green on the head commit. Each review thread has a reply that starts with `**Claude:**`.
- `reports/20-J.md` in the run folder has the details, and `runs.jsonl` has the builder's line.

## Risks

| Risk | What to do |
|---|---|
| 20-D left `Baseline#diff`, `match_index` or `stored_match` in another shape than A2 says. | Find each function by name. Keep the rule of KTD2: copy ids are more keys in each index, and the order of the three indexes decides. The tests of U1 prove the rule. |
| A stored `copies` link hides a real new survivor. | It cannot. A current survivor matches only when the stored report says that its edit survived then (the kept row is in `survivors[]`). `test_a_stored_survivor_still_survives_when_one_of_its_ids_survives` pins the case where the answer is on the safe side. |
| A CI job has `fail_fast: true` in `.mutineer.yml` and a baseline. It exits 2 after the upgrade. | That is the break. The message names the way out. `STABILITY.md`, the CHANGELOG and `docs/ci.md` name it. |
| A user reads exit 0 under `--only` as "the score did not drop". | The human and HTML reports say that the score check was skipped and name `--only` as a cause (KTD5a). The Action summary says it too. `baseline.score_comparable` is false. |
| 20-E changes the id format, and a stored baseline holds ids of the old format. | U1 compares ids as text and adds no rule for a format. 20-E owns that case (A4). |
| A later sync from `main` brings back `partial: config.fail_fast || ...`. | The check "No partial flag for fail-fast" and `test_baseline_with_fail_fast_exits_two_before_the_run` fail for it. |

## Open Questions

- Q1. Does David want #343 closed now (D6)? The run leaves it open, with ticked boxes, until 2.0 is in `main`.
- Q2. The squash commits of #314 (`7264b6d5`) and #322 (`81b918b0`) hold no closing word for #283 and #286. Both issues stay open when `integration/v2.0` goes to `main`. Group 20-I can close them by hand. This is not work of 20-J.
- Q3. Should limit L1 be in 2.0 (D8)? The run files it as `backlog`.

## Limits left open

Each limit has a follow-up issue that the builder files in U2, step 1 (#651, #652).

**L1 (#651). A `--baseline` run with fewer sources or operators than the baseline run compares a partial score.** Labels: `bug`, `priority: medium`, `risk: medium`, `backlog`.

- **What:** a user makes a baseline from a full run. A later `--baseline` run names fewer source files, or a shorter `--operators` list. Mutineer compares the score of that part with the score of the full baseline.
- **Why:** the result can be a failed check with no real regression, or a real score drop that does not show. Probe (2026-11-29, `integration/v2.0` at `1bec6cdb`, with the fix of #566): a baseline with `--operators literal_mutation,string_literal` has the score 66.7. A run with `--operators string_literal` has the score 0.0, 0 new survivors, `score_dropped: true` and exit 1. The stored survivors outside the selection show as `not_run` in `baseline.unverified_survivors[]`, so the report gives a sign. `docs/ci.md` and `docs/cli.md` tell the user to use the sources and operators of the baseline run. Nothing enforces it. `--since`, `--only` and `--fail-fast` are handled (#570). A second effect of a changed operator list: when the baseline ran only one operator of a repeated edit and this run uses only the other, neither report lists the link in `copies`. The stored id is then `not_run`, and the same edit reads as a new survivor (the limit of #566).
- **How:** the stored report does not record its operator list or its source list. Options: (1) record both in the report (`summary.operators`, and the source list), and set `baseline.score_comparable` to false when the run's selection differs. (2) Refuse such a run with exit 2. Each option can change an exit code.

**L2 (#652). A report that a `--fail-fast` or `--only` run wrote is accepted as a baseline.** Labels: `enhancement`, `priority: low`, `risk: low`, `backlog`.

- **What:** a user can pass a report from a partial run as the baseline file. Mutineer refuses a report from a `--since` run (exit 2), because that report has `summary.scoped`. A report from a `--fail-fast` or `--only` run has no such marker.
- **Why:** such a baseline holds only some of the survivors. Each other survivor then reads as new. Probe (2026-11-29): a baseline written with `--fail-fast` holds 1 survivor. A full run against it, with no code change, exits 1 and names a "new" survivor. The failure is visible, so no wrong pass comes from it. The docs tell the user to write the baseline with `--no-fail-fast` and without `only:`.
- **How:** record a marker in the report (for example `summary.partial`), and make `Baseline.load` refuse a report that has it, with the same kind of message as for `summary.scoped`.

Already tracked, and not changed by this plan:

- #567: a stored report with no integer counts is compared on rounded scores, and a `foreign_path` survivor cannot be verified.
- #568: the Action's gem floor for a baseline with a format other than `json` uses the fallback parser for a gem with no `mutineer config`.
- #584: a preflight exit 2 in the Action leaves the `exit-code` output empty.

## Sources

- Issues #566, #570, #343 (with its one comment), #584, #567 and #568, read on 2026-11-29. Pull requests #314 and #329. Issue #374.
- `plans/20-A-baseline-plan.md`, `reports/20-A.md`, `plans/20-D-plan.md` (20-D1 U1 and U4, 20-D2 U3, and the table of who owns each `STABILITY.md` item) and `plans/20-E-trial-508.patch` in the run folder. `plans/20-E-plan.md` did not exist when this plan was written.
- Code read on `origin/integration/v2.0` at `1bec6cdb`: `lib/mutineer/baseline.rb` (all of it), `lib/mutineer/cli.rb` (`validate!`, `validate_matrix!`, `preflight_baseline!`, `execute`, `BANNER`), `lib/mutineer/job_plan.rb` (`collect_jobs`, `result_keys`, `scope_since`, `narrow_copies!`), `lib/mutineer/reporter.rb` (`json_report`, `baseline_json`, `baseline_lines`, `baseline_verdict`, `copies_for`), `lib/mutineer/triage.rb`, `lib/mutineer/mutant_id.rb`, `lib/mutineer/config.rb` (`origin`), `action.yml`, `docs/fragments/contract.yml`.
- Rules: `AGENTS.md` ("Score-model discipline", "PR review gate"), `.expectation-fit/ways-of-working.yaml` ("Cover the siblings", "Gate on unrounded values", "Track every limitation", "Estimate exclusion frequency", "Assert the mechanism", "Repro becomes fixture", "Test the rule, not the example", "Shell passes values, never parses them"), `.expectation-fit/decisions/json-schema-and-baseline.md`, `.expectation-fit/decisions/cli-contract-and-exit-codes.md`.
- Source freshness: every source above is current (read or run on 2026-11-29).
- Probes P1 to P11: a scratch worktree of `origin/integration/v2.0`, created and removed by the planner on 2026-11-29. The trial is `plans/20-J-trial.patch` (3 files, 54 lines added, 12 removed, on the code before 20-D). It holds the code of U1 and U2 as this plan gives it, with no tests and no docs.

## Second opinion and plan validation

- **Codex:** not run by the planner. `WORKLIST.md` gives the second opinion on each plan to Codex. The orchestrator starts it.
- **`/fit-validate-plan`:** four lenses, on 2026-11-29. Report: `reports/20-J-fit-validate-plan.md` in the run folder. Verdict: "Ready to implement", with no P0 and no P1. It gave 17 findings (4 at P2, 13 at P3). Two of them are on one rule. 15 are applied in this text, 1 is applied in part, and 1 is not applied, each with its reason in the report. The main changes: the rule "an own id wins over a copy" is replaced by the rule the code has (R3, KTD2), the message has a way out for a `baseline:` key in the file (KTD3, D2a), the skipped-check line names its causes (KTD5a), and the upgrade list covers each way to reach the break.

## Verdict

**Go, after group 20-D (#244 and #245) is merged into `integration/v2.0`.** Both defects are reproduced, the trial fixes both with 54 added lines and one test to replace, and all four limits of #343 are already fixed, so #343 needs no code.
