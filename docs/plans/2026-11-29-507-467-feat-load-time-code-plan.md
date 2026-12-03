---
title: "Load-time code under redefine: a mapped test keeps load-only lines, and full reload is the route for stored blocks - Plan"
type: feat
date: 2026-11-29
issues: [507, 467]
supersedes: wip/2026-11-22-v1.10.0-round2/plans/group-R-load-time-redefine-plan.md (verdict no-go, for 1.10.0)
artifact_contract: ce-unified-plan/v1
product_contract_source: ce-plan-bootstrap
execution: code
---

# Load-time code under redefine: a mapped test keeps load-only lines, and full reload is the route for stored blocks - Plan

Planned by: Fable 5.2, effort high, 2026-11-29

Suggested model and effort for the build: Opus 5.5, `medium`. The library change is 11 lines and a trial patch exists. The cache code is the reason not to go lower: a mistake there is silent.

## Goal Capsule

- **Group:** 20-F "Load-time code under `redefine`" of the mutineer 2.0 run.
- **Issues:** #507 (four limits left by the fix for #493) and #467 (two cases left by the fix for #426).
- **Answer to the group question:** full reload (20-G) solves the group in part. It gives 16 of the 17 mutants of the #507 limit 1 fixture the verdict of a fresh process (probe F2). It does not change an in-process `redefine` run, and it does not touch #467, which is about runs with no boot file. So this plan builds one small rule for #467, makes full reload the documented and tested route for #507, and builds no fix inside `redefine`.
- **Objective for #467:** a test that the user mapped to a source with a `tests:` entry judges the load-only lines of that source, beside the convention-paired test. Today it does not, and a kill is lost (probe P3a).
- **Objective for #507:** the docs say which run gives a verdict to a mutant in a block that a class macro stores, and one daemon test pins that this run does so.
- **Not built:** a new load order for `redefine` (#507 limit 1), the probe changes for #507 limits 2 to 4, and a verdict for `ran_at_load` mutants under `full_reload` (limit L2 of the 20-G plan). Each has a decision below and an issue.
- **Authority:** this plan, then `AGENTS.md`, then the issue texts.
- **Depends on:** `origin/integration/v2.0` must hold `origin/main` up to `f998b2b3`. Unit U2 also needs group 20-G merged (`--strategy full_reload` and `test/rails_full_reload_daemon_test.rb`). If 20-G is not merged when this group builds, build U1 and U3 only (see "Drop rule").
- **Execution profile:** one new pull request into `integration/v2.0`. Branch `feat/467-mapped-tests-keep-load-lines`. Labels: `enhancement`, `v2.0`, `priority: low`, `risk: medium`. No `breaking change` label (decision D8). Body: `Refs #467`, `Refs #507`. Neither issue closes.
- **Who ships:** the builder opens the pull request. The orchestrator merges it into `integration/v2.0`. No agent merges into `main`, tags or releases.
- **Size:** small. 11 lines in `lib/`, about 150 lines of tests, three fixture files, and doc rows.
- **Stop and report when:** a test of the exact-survivor oracle (`test/integration_test.rb`, `test/rspec_integration_test.rb`) or a test in `test/load_time_test.rb` changes a verdict, or the daemon test of U2 gives a status that differs from the table in U2.

---

## Product Contract

### Summary

A `tests:` map entry adds its tests to the tests that keep a source's load-only lines, when a convention-paired test of that source is in the run. A load-only line is a line that runs only while the source file loads.
The docs name `--strategy full_reload` as the run that gives a verdict to a mutant in a block that a class macro stored before the mutant. One daemon test pins that on a new fixture.
The score formula, every status, every JSON key and every exit code rule stay as they are.

### Problem Frame

**#467.** A standalone run (no `--boot`, no `--rails`, no daemon) loads every source in each test process. Since pull request #462, only the convention-paired test of a source keeps the lines that ran only at load (`Recording#paired_tests_in_run`, `lib/mutineer/coverage_map/recording.rb`). When no test of the run pairs with the source, every test keeps them.

1. Case 1: a paired test is in the run. A test that is not paired does not run a mutant on such a line. If only that test checks the value that the load built, the kill is lost. The mutant is `ran_at_load`.
2. Case 2: no test pairs with the source. Every test keeps the lines, so a cache hit checks every test. This is a speed limit. No kill is lost.

The pairing rule reads the naming convention only (`Pairing.infer_tests`). The CLI uses a wider meaning of "paired": the convention tests plus the `tests:` map tests (`CLI.convention_pairs`, stored in `config.tests_by_source`). So a test that the user mapped to a source is in the run, and it does not judge that source's load-only lines. Review threads on pull request #462 made the docs say so. No one chose it as a design.

**#507.** The #493 rule moves a survivor in a stored block to `ran_at_load` when a probe did not see the mutated expression return in a test.

1. Limit 1: in-process `redefine` with a boot file loads the class of every subject before the mutants (`Runner.preload_owners`, `lib/mutineer/runner.rb`). A class that calls a macro then keeps the original blocks, so the mutants of the macro are `ran_at_load`.
2. Limit 2: a `def` that reload places from a concern's hook block has the probe in the placed copy only, so `JobPlan.stored_block_candidate?` returns false for it.
3. Limit 3: three kinds of block mutant keep their 1.9.0 verdict (no probe fits, the probe cannot speak, the call runs only sometimes).
4. Limit 4: three cases of weak evidence (a block that leaves early, a test that replaces the probe's write, a `then` line).

### What changed since the no-go of 2026-11-22

The earlier plan (`wip/2026-11-22-v1.10.0-round2/plans/group-R-load-time-redefine-plan.md`) said no-go for 1.10.0. Its reasons were the release day, and that limit 1 needs a new load order.

| # | Change since then | Effect on this plan |
|---|---|---|
| 1 | Both issues carry the `v2.0` label (DECISIONS D8, and the 1.11.0 run, decision 2). No release day applies. | The "not on release day" reason is gone. |
| 2 | Pull request #322 is merged (group 20-B). A `ran_at_load` mutant that survived its tests has `tested: true`, and every `ran_at_load` mutant counts in the unrun share warning. | The lost kill of #467 is no longer silent (probe P2a: `tested=true`). |
| 3 | `config.tests_by_source` exists (pull request #557, 1.10.0). It holds the convention tests and the map tests of each source. | The safe part of #467 needs no map lookup in the runner and no new `Config` field. It is 11 lines (see "Trial of U1"). |
| 4 | Group 20-G plans `--strategy full_reload`: each mutant fork builds every class again with the mutant in place. | The cause of limit 1 does not exist on that path (probe F2). |
| 5 | Pull request #245 (group 20-D) makes the daemon the default for a Minitest `--rails` run. | In-process `redefine` with a boot file is no longer the default path of a Rails Minitest run. Limit 1 stays for `--no-daemon`, RSpec and plain `--boot` runs. |
| 6 | Group 20-H plans macro mutants. On the daemon they run each test file of the run, and a survivor is `survived`, never `ran_at_load` (20-H plan, R18 and KTD11). | It shows the rule that a later fix of limit L2 can reuse. This plan does not build it. |
| 7 | Issues #588 and #589 exist (filed by group 20-B). #588 tracks "a `ran_at_load` mutant has no verdict in the run that finds it". | The residue of #467 case 1 has a tracker. |

**Does the no-go still hold?** In part.

- For a fix inside `redefine` (limit 1): yes. It still needs a new load order, and items 4 and 5 make it less useful than it was.
- For the group: no. The safe part of #467 is smaller and the release-day reason is gone, so it is built (U1). The safe part of #507 in the earlier plan (its U1, the probe in both copies of a hook-block `def`) is not built (decision D5).

### Does full reload solve the group?

| Item | With `--strategy full_reload` (20-G) | This plan |
|---|---|---|
| #507 limit 1, stored blocks of a macro in another file | Solved on a Rails Minitest daemon run. Probe F2: 15 killed, 1 survived, 1 `ran_at_load`. A fresh process: 16 killed, 1 survived. | U2: docs and one daemon test. No change to `redefine` (D1). |
| The one mutant that stays `ran_at_load` in F2 | Not solved. Its line runs only at load, so no test is selected. This is limit L2 of the 20-G plan. | Not built (D2). |
| #507 limit 1 on an in-process `redefine` run | Not changed. `full_reload` needs the daemon. | Documented route: a daemon run. |
| #507 limits 2 to 4 | Limit 2 has no placed copy under `full_reload` (the payload is the whole file). Limits 3 and 4 do not change. | Not built (D5, D6). |
| #467, both cases | Not changed. #467 is about a run with no boot file, and `full_reload` needs a Rails daemon. | U1 for the mapped form of case 1. |

### Probes run for this plan

All probes ran on 2026-11-29. The scratch worktrees are removed.

**On `origin/integration/v2.0` at `1bec6cdb`.** Project `p467`: `lib/price.rb` with `def self.build(base) = base * 2` in three lines and `ALL = [build(3)].freeze`. `test/price_test.rb` is the convention pair and does not check `ALL`. `test/report_test.rb` checks `Price::ALL`. `test/mail_test.rb` loads nothing. One mutant: `arithmetic` in `Price.build`.

| Probe | Run | Result |
|---|---|---|
| P2a | `--test` price, report and mail, `--strategy reload` | `ran_at_load`, `tested=true`. This is #467 case 1. |
| P2b | `--test test/report_test.rb` alone, `reload` | `killed` |
| P2c, P2d | The runs of P2a and P2b with `--strategy redefine` | `ran_at_load` in both. `redefine` does not build `ALL` again, so no test can kill. |
| P2e | `--test-command` (a fresh process) | `killed` |
| P3a | No `--test`. `.mutineer.yml` maps `test/report_test.rb` to `lib/price.rb`. `reload`. | `ran_at_load`. The mapped test is in the run and does not judge. |
| P3b | P3a with `test/price_test.rb` removed (no convention pair) | `killed`. So a new convention-named test file removes a kill that the mapped test gave. |
| P3c | No pair and no map, `--test` report and mail | `killed`. Every test keeps the lines. This is #467 case 2. |

**#507 limit 1**, fixture `test/fixtures/load_time`, operators `comparison,statement_removal,call_to_receiver`, 17 mutants, test `test/language_product_test.rb`:

| Probe | Run | Killed | Survived | `ran_at_load` (tested) |
|---|---|---|---|---|
| P1a | Both files are sources, `language_lazy_boot.rb`, `redefine` (limit 1) | 9 | 1 | 7 (6) |
| P1b | Only `lib/language_record.rb` is a source, lazy boot, `redefine` | 16 | 1 | 0 |
| P1c | Both sources, lazy boot, `reload` | 16 | 1 | 0 |
| P1d | Both sources, `language_eager_boot.rb`, `reload` | 9 | 1 | 7 (6) |
| P1e | Both sources, `--test-command` whose command loads the eager boot itself (no `--boot` / `--rails` on Mutineer; `--test-command` refuses those) | 16 | 1 | 0 |

**On `origin/main` at `f998b2b3` plus `plans/20-G-spike.patch`**, in the Rails fixture app, with the same two classes as `app/models/language_record.rb` and `app/models/language_product.rb` and the same test as an `ActiveSupport::TestCase`:

| Probe | Run | Killed | Survived | `ran_at_load` |
|---|---|---|---|---|
| F1 | `--rails --daemon --strategy reload`, `MUTINEER_EAGER_LOAD=1` | 9 | 1 | 7 |
| F2 | `--rails --daemon --strategy full_reload`, `MUTINEER_EAGER_LOAD=1` | 15 | 1 | 1 |
| F3 | `--rails --daemon --strategy reload`, eager load off | 16 | 1 | 0 |
| F4 | `--rails --no-daemon --strategy redefine`, eager load off (limit 1 on Rails) | 9 | 1 | 7 |
| F5 | F2 with eager load off in the app config | 15 | 1 | 1 |
| F6 | `--test-command` (a fresh process) | 16 | 1 | 0 |

The one `ran_at_load` mutant of F2 and F5 is `statement_removal` of `limits[:language] = 35`. No test runs that line after the load, so no test is selected.

**Trial of U1** on `origin/main` at `f998b2b3` with `plans/20-F-trial-467.patch` (11 lines added, 3 removed):

| Probe | Run | Result |
|---|---|---|
| T1 | P3a | `killed` (was `ran_at_load`) |
| T2 | P3a with `--strategy redefine` | `ran_at_load`, as before |
| T4 | P3b | `killed`, as before |
| T5 | P2a (`--test` given, so the map is not active) | `ran_at_load`, as before |
| B1 to B5 | Two sources. `test/report_test.rb` is the convention pair of `lib/report.rb` and checks `Price::ALL` through `Report`. The test set is the same in each run. | No map: `ran_at_load`, then a cache hit. Map entry added: every test is captured again, `killed`, and `load_line_pairs` holds both tests. Then a hit. Map entry removed: captured again, `ran_at_load`. |
| Suite | `bundle exec rake test` with the trial patch | 2,630 runs, 0 failures, 0 errors, 6 skips. No existing test fails with the change. |

Not run: a prototype of the U2 test file (it needs the merged 20-G code), the Minitest 6 and Prism 2 suites, `rake fizzy:sample`. Probe P2 of the earlier plan (limits 3a and 3b have no known case with the built-in operators) was not run again. It is aging by one week and the probe code did not change.

### Requirements

**The mapped test (U1)**

- R1. In a standalone run, a test of `config.tests_by_source[source]` that is in the run keeps the load-only lines of that source, when a convention-paired test of that source is in the run too.
- R2. When no convention-paired test of the source is in the run, every test keeps the lines, as today. A map entry does not narrow this case (decision D3).
- R3. The set of tests that keep a load-only line only grows. No test that keeps a line today loses it.
- R4. With `--test` given, the map is not active (`config.tests_by_source` is empty), and the rule is the convention rule of today.
- R5. A saved coverage cache is captured again when the tests that keep load-only lines change. A cache of a project with no map entry in effect stays a hit. One case is not probed: a project that has a Minitest file and an RSpec file for one source. There the row of `tests_by_source` can hold a test that `Pairing.infer_tests` does not give the map. U1 tests this first (see its test scenarios).
- R6. A boot map and a daemon map do not change. They credit no test with a load-only line.

**The route for stored blocks (U2)**

- R7. `docs/rails-setup.md` and `docs/json-schema.md` name `--strategy full_reload` as a run that gives a verdict to a mutant in a block that a class macro of another file stored. They keep the two routes they name today (`--daemon` with eager load off, `--test-command`), say what each route needs, and name the one kind of mutant that stays `ran_at_load` under `full_reload`.
- R8. One daemon test runs the new fixture under `reload` with eager load and under `full_reload`, and asserts each mutant's status.
- R9. `Runner.preload_owners` does not change. `test_boot_redefine_preloads_a_lazily_loaded_class` and the other tests in `test/load_time_test.rb` stay green with no edit.

**What must not change**

- R10. `score = killed / (killed + survived)`. Excluded statuses stay out of the denominator. No new status and no new JSON key.
- R11. The exact-survivor oracle keeps its verdicts. No test in it is edited.
- R12. A kill, an error and a timeout keep their verdict. A survivor on a load-only line is still `ran_at_load` with `tested: true` (`JobPlan.load_verdict`).

**Records (U3)**

- R13. Each limit that stays open is named in the docs with its issue. #507, #467 and #588 get one comment each.

### Acceptance Examples

- AE1. **Covers R1.** Given the project of P3a (convention pair `test/price_test.rb`, map entry for `test/report_test.rb`), when a standalone `reload` run starts with no `--test`, then the run holds those two tests, the `Price.build` mutant is `killed`, and a `--matrix` row names `test/report_test.rb`. At map level, with an explicit test list that also holds `test/mail_test.rb`: `tests_for` on the load-only line gives the price test and the report test, not the mail test.
- AE2. **Covers R2, R3.** Given the same project with `test/price_test.rb` removed. With the map entry and no `--test` (probe P3b), the mutant is `killed`. With no map entry and `--test test/report_test.rb --test test/mail_test.rb` (probe P3c), every test keeps the load-only line and the mutant is `killed`. With no pair and no map, a run with no `--test` has no test for the source and exits 2, as today.
- AE3. **Covers R4.** Given the project of AE1 and `--test test/price_test.rb --test test/report_test.rb`, then the mutant is `ran_at_load` with `tested: true`, as on the base.
- AE4. **Covers R5.** Given the two-source project of B1 and a saved cache, when the map entry is added, then the next run captures every test again and the saved `load_line_pairs` holds both tests for `lib/price.rb`. When the entry is removed, the next run captures again. A project with no map: a cache written by the base code is still a hit.
- AE5. **Covers R6.** Given a `CoverageMap` with `boot_path:` and a `tests_by_source:` value, then its map equals the map built without that value.
- AE6. **Covers R12.** Given AE1 under `--strategy redefine`, then the mutant is `ran_at_load` with `tested: true`.
- AE7. **Covers R8.** Given the fixture of U2, when the daemon runs it under `reload` with `MUTINEER_EAGER_LOAD=1`, then 7 mutants are `ran_at_load`, 9 are `killed` and 1 is `survived`. Under `full_reload`, 15 are `killed`, 1 is `survived` and 1 is `ran_at_load`.

### Scope Boundaries

Not built, with the reason:

1. A change to `Runner.preload_owners` or to the load order of `redefine` (#507 limit 1). Decision D1.
2. A verdict for a `ran_at_load` mutant under `full_reload` (limit L2 of the 20-G plan, and decision D5 there). Decision D2.
3. The probe in both copies of a hook-block `def` (#507 limit 2, U1 of the earlier plan). Decision D5.
4. The entry probe (#507 limits 3a, 3b and 4a, U2 of the earlier plan). Decision D6.
5. A rule that credits a test by the constants it names (#467 case 1). It is a second pairing rule, and it misses a test that reaches the value through another class. In probe B1 the test reaches `Price::ALL` through `Report`.
6. A narrower no-pair case (#467 case 2). It can drop a kill, and it only saves time.
7. Macro mutants (#397). Group 20-H owns them. This plan changes no code that 20-H changes.
8. A stderr hint for an in-process run that has stored-block mutants. The unrun share warning of #322 already names the `ran_at_load` count.

### Corrections to the issue texts

1. **#467, "Why".** The issue says case 1 can lower a score with no signal. Since #322 the lost kill is a `ran_at_load` mutant with `tested: true`, and it counts in the unrun share (P2a). The issue comment of 2026-11-27 already says it is `ran_at_load`, not `survived`.
2. **#467, case 1.** It holds for `--strategy reload` only. Under `redefine` the mutant is `ran_at_load` with any test list, because nothing builds the value again (P2c, P2d).
3. **#467, case 1.** The most surprising form is the mapped test (P3a, P3b): a convention-named test file that the user adds later removes a kill that the mapped test gave.
4. **#507, limit 1.** The issue names `--daemon` with lazy loading as the run that kills. A daemon `reload` run with eager load on gives the same 7 `ran_at_load` mutants as in-process `redefine` (P1d, F1). A Rails test environment turns eager load on when `CI` is set. So the daemon alone is not the route on CI. `full_reload` is (F2).
5. **#507, limit 4b.** The probe writes with `IO.sysopen` since pull request #524, not with `File.write`. The limit holds for a test that replaces `IO.sysopen` or the file system. `docs/json-schema.md` already says this.

---

## Planning Contract

### Key Technical Decisions

- KTD1. **A map entry adds to the convention pair. It never replaces the no-pair rule.** `Recording#paired_tests_in_run` returns the convention tests in the run, plus the `tests_by_source` tests of that source in the run when the convention list is not empty. So `credit_load_only_line?`, `load_line_pairs` and `load_line_pairs_match?` need no change: all three call that one method. The cache check follows for free, because `save` stores `load_line_pairs` and a hit compares it (probe B3, B5). Rejected: mapped tests count as the pair when no convention test is in the run. That narrows the no-pair case and can drop a kill of today (decision D3). The method keeps its name, so the diff stays small. Its comment and the docs say "the tests that keep load-only lines" for the wider list, and "conventionally paired" only for the `Pairing.infer_tests` part.
- KTD2. **The paired rows reach the map as data that exists.** `Runner.execute` passes `config.tests_by_source` to the standalone `CoverageMap.new` call (the one that ends with `.build_or_load`). `CoverageMap#initialize` takes `tests_by_source: {}` and stores it with project-relative keys and values (`relativize(absolute(path))`), the form that `paired_tests_in_run` reads. Rejected: resolve the `tests:` map again in the runner (KTD4 of the earlier plan). `CLI.autopair!` already did it.
- KTD3. **The boot map and the daemon map get no value.** `Runner.execute` does not pass `tests_by_source` to the `CoverageMap.new` call that ends with `.build_via_fork`, and `DaemonServer` does not either. Those maps never credit a load-only line (`record_paired_load_lines` returns when the reply has no `load_coverage`).
- KTD4. **`Runner.preload_owners` stays.** It exists for #187. A smaller preload does not fix limit 1: a class body can call a method of its own class through any macro, and the text does not show it. A fix needs a child that loads each owner itself and measures the load lines there. That changes verdicts in each in-process boot run, for a path that is no longer the Rails Minitest default.
- KTD5. **`ran_at_load` under `full_reload` does not change in this group.** Two parts are missing for a verdict. Part A: a test selection for a line that runs only at load. Part B: a rule that trusts a survivor on a line that the reload ran again. The 20-H probe P6 shows that the paired tests alone are not enough for part B: a test of another file kills 2 of 14 macro survivors. So a correct build runs each test file of the run, as a macro mutant does (20-H plan, KTD11), and it must know which lines the reload ran again. That needs a spike on merged 20-G and 20-H2 code, not on two spike patches.
- KTD6. **The fixture of U2 is a copy of the #493 fixture inside the Rails app.** The same class names and the same method bodies as `test/fixtures/load_time/lib/language_record.rb` and `language_product.rb`. So the mutant names of `LANGUAGE_STALE` and `LANGUAGE_FRESH` in `test/class_macro_load_test.rb` apply, and the two tests can be read side by side.

### Decisions for David

The run takes each recommendation. The builder copies this table into the pull request body.

| # | Choice | Recommendation | Why | Other option |
|---|---|---|---|---|
| D1 | Fix #507 limit 1 inside `redefine` | No. `Runner.preload_owners` and the load order stay. The routes are a daemon run with `--strategy full_reload`, a daemon run with eager load off, and `--test-command`. | `full_reload` gives 16 of 17 fresh-process verdicts on the fixture (F2). In-process `redefine` is not the Rails Minitest default after #245. No user reported the limit. A new load order changes verdicts in each in-process boot run. | Build the three-part design of the earlier plan ("Design note for limit 1"): no preload in the parent, load lines measured in a fork, and only the owner loaded before the mutant in the child. |
| D2 | A verdict for `ran_at_load` mutants under `full_reload` (limit L2 of the 20-G plan, D5 there) | Not in 2.0. The L2 issue moves from `v2.0` to `backlog`. Group 20-I records the counts on the reference apps first (see "Notes for 20-I"). | The strict rule adds no wrong verdict. The share is small: 1 of 17 here, 2 of 33 on the 20-G fixture, 0 of 63 on the Fizzy sample. The correct rule needs a spike on merged code (KTD5). | A new group after 20-H2 that plans and builds L2 for 2.0: such a mutant runs each test file of the run, and a survivor stays `survived` when the reload ran its line again. |
| D3 | Which map rule | Grow only: a map entry adds to the convention pair, and the no-pair case keeps every test (KTD1). | No kill of today is lost, so no score can fall. | One rule: the paired tests are the convention tests plus the map tests, also when no convention test is in the run. It gives #467 case 2 a way to narrow, and a test that is not mapped then loses its kill on such a line. |
| D4 | Build the mapped-test rule in 2.0 | Yes. | The 1.11.0 plan (11-E, D1) left it for a maintainer's yes. Probe P3b shows a real surprise: a new test file removes a kill. The change is 11 lines. It adds kills, and no score can fall. A mutant that was `ran_at_load` can also become `timeout` or `error` in a mapped test (risk RK1). | Do not build it. Move #467 to `backlog` as it is. |
| D5 | #507 limit 2: the probe in both copies of a hook-block `def` | Not built. | No known case. It moves verdicts in two directions (`survived` to `ran_at_load`, and `no_coverage` to `survived`). Under `full_reload` no placed copy exists. | Build U1 of the earlier plan, for `reload` runs. |
| D6 | #507 limits 3a, 3b and 4a: the entry probe | Not built. | No known case (probe P2 of the earlier plan). It reverses KTD4 of the #493 plan. | Build U2 of the earlier plan. |
| D7 | The issues after the merge | `Refs`, not `Closes`. Both issues stay open and move from `v2.0` to `backlog`. This reverses DECISIONS D8 for #507. | What is left has no known case or is a design limit with a counted result. 2.0 can ship with it. | Keep `v2.0` on both until group 20-I. Or close #467 and cite #588 for what is left. |
| D8 | `breaking change` label | No. | No score can fall: U1 adds kills, and a mapped test can also give `timeout` or `error` where the mutant was `ran_at_load` (RK1). U2 changes no library code. | Add it, because a score can change. |
| D9 | Build model | Opus 5.5, `medium`. | The diff is small, and the cache code needs care. | Sonnet 5.5, `medium`. |

### Assumptions

- A1. `config.tests_by_source` keeps its meaning when groups 20-C to 20-H2 merge: each paired source with its convention tests and its map tests, and empty with `--test` given. If group 20-E (#553) changed how a `--since` run narrows `config.tests`, the rule still holds, because `paired_tests_in_run` keeps only tests of the run.
- A2. The names of 20-G exist as its plan gives them: `--strategy full_reload`, `test/rails_full_reload_daemon_test.rb`, and its helper for one `Runner.execute` run in the fixture app.
- A3. Group 20-H gives a macro operator no default-on status for the U2 test. The test passes an explicit operator list, so a macro operator cannot add a mutant.
- A4. The two fixture classes load with no error in each existing daemon test, also with `MUTINEER_EAGER_LOAD=1`. They are plain Ruby classes with no table. The builder checks this (U2, step 3).

### Places that compare reports or expect fixed text

| Place | What it expects | Effect |
|---|---|---|
| `test/coverage_map_test.rb`, the tests under "#426: standalone load lines are not coverage of every test" | The convention rule and the no-pair rule. | Stay green with no edit. U1 adds tests beside them. |
| `test/coverage_map_test.rb`, `test_an_unselected_exact_spec_rebuilds_the_load_line_map` | A cache is captured again when the paired list changes. | Stays green. AE4 follows its pattern. |
| `test/docs_contract_test.rb`, `test/site_test.js` | Docs tables and links. | Run the website checks after the doc edits. |
| `.expectation-fit/decisions/pairing-of-sources-and-tests.md`, "Load-Only Line Pairing" | "do not count a `tests:` map entry" | U1 rewrites this line. |
| `rake/fizzy_sample.json` | Counts of a Rails daemon run. | No effect. U1 changes standalone maps only. |
| `test/class_macro_load_test.rb`, `LANGUAGE_STALE` and `LANGUAGE_FRESH` | The verdicts of the #493 fixture outside Rails. | Not edited. U2 uses the same mutant names. |

---

## Implementation Units

### U1. A `tests:` map entry keeps a source's load-only lines (#467)

- **Goal:** a test that the user mapped to a source judges the load-only lines of that source.
- **Requirements:** R1 to R6, R10 to R12. AE1 to AE6.
- **Dependencies:** none.
- **Start from:** `plans/20-F-trial-467.patch` in the run folder. It applies on `origin/main` at `f998b2b3`. Remove the two "TRIAL" comments and write the final comments.
- **Files:**
  - `lib/mutineer/coverage_map.rb`: `initialize` takes `tests_by_source: {}` and stores `@tests_by_source` (KTD2). Add the `@param` line. It says: the paired tests of each source, used by a standalone map only; a map with `boot_path:` ignores it; with no convention test in the run every test keeps the lines, whatever the row holds. Update the comment of `LOAD_LINE_PAIRS`: the list now holds map tests too.
  - `lib/mutineer/coverage_map/recording.rb`: `paired_tests_in_run` (KTD1). Update the comments of `paired_tests_in_run`, `credit_load_only_line?`, `load_line_pairs` and `record_paired_load_lines`: "paired" is the convention tests, plus the map tests when a convention test is in the run. Cite #467.
  - `lib/mutineer/runner.rb`: one line in the standalone `CoverageMap.new` call of `Runner.execute` (KTD2, KTD3).
  - `test/coverage_map_test.rb`, `test/cli_test.rb`.
  - `docs/cli.md`, `README.md`, `CHANGELOG.md`, `.expectation-fit/decisions/pairing-of-sources-and-tests.md`.
  - Not changed: `lib/mutineer/cli.rb`, `lib/mutineer/pairing.rb`, `lib/mutineer/job_plan.rb`, `lib/mutineer/daemon_server.rb`, `lib/mutineer/coverage_map/cache.rb`.
- **Approach:**
  1. First, write the test of AE1 on the base and see it fail with `ran_at_load`. If it passes, stop and report.
  2. Apply the three library edits.
  3. `paired_tests_in_run` keeps its memo (`@paired_in_run`). The value is the convention tests of the run, then the map tests of the run that are not in the list yet.
  4. Give each changed method a correct YARD comment (`rake yard:strict`).
- **Siblings ("Cover the siblings"):** Minitest and RSpec share the method, and `Pairing.infer_tests` takes the framework, so one RSpec run of AE1 is enough. A boot map and a daemon map do not credit load-only lines (AE5). `--test-command` builds no map. A library caller that sets `tests_by_source` on its `Config` gets the rule. One that does not gets the convention rule.
- **Patterns to follow:** `write_standalone_price` and `standalone_price_map` in `test/coverage_map_test.rb`. `test_standalone_capture_does_not_credit_an_unrelated_test_with_load_lines`. `test_recapturing_one_test_does_not_take_another_sources_load_lines`. `with_test_map_project` and `config_resolved_by_cli` in `test/cli_test.rb`.
- **Test scenarios:**
  - Covers AE1, the map. `standalone_price_map` gets a `tests_by_source:` argument. With `{ "lib/price.rb" => %w[test/price_test.rb test/caller_test.rb] }` and the three test files in the list, `tests_for` on the line of `n + 9` (`only_at_load`) gives the price test and the caller test, not the mail test.
  - Covers AE1, the run, through the CLI entry, so `tests_by_source` is the value that `CLI.autopair!` sets. A temporary project like P3a with a `.mutineer.yml`. The mutant is `killed`, and with `--matrix` the kill names `test/report_test.rb`. A second run types the source as `./lib/price.rb`: the result is the same. This proves the key form (risk RK3).
  - Covers AE2, the run. The two runs of AE2 that reach a mutant (P3b and P3c): `killed` in both.
  - Covers AE3. `--test` given: `ran_at_load` with `tested_at_load?` true.
  - Covers AE4. A hit, then a map entry with the same test set: captured again. Remove it: captured again. No map: a cache written before the change is a hit (write the cache with the base code path, or build the expected `load_line_pairs` by hand).
  - Covers AE5. A boot map with a `tests_by_source:` value equals the boot map without it.
  - Covers AE6. `redefine`: `ran_at_load`, `tested_at_load?` true.
  - RSpec. The AE1 project with spec files and `framework: "rspec"`: the mapped spec keeps the line.
  - A partial recapture (#421) of the mapped test credits it with the load-only line again, and the map equals a full capture.
  - The rule across inputs ("Test the rule, not the example"). One table test on a map object, with no capture. Four rows: the convention test is in the run or not, and the map test is in the run or not. For each row, assert the answer of `credit_load_only_line?` for three candidate tests (the convention test, the map test, a third test), and the value of `load_line_pairs`. This table carries the map half of AE2, and the case of a map test that is not in the run (a `--since` run with `since_paired_tests` left it out): it keeps nothing, and `load_line_pairs` does not hold it.
  - Run this first, before the other cache tests (R5). A project with `test/price_test.rb` and `spec/price_spec.rb` for one source, no map, through the CLI entry, once for each framework. Compare `load_line_pairs` with the base code. If the lists are equal, R5 holds as written. If they differ, such a project captures again once after the upgrade: say so in the CHANGELOG entry, and do not add code to prevent it.
- **Docs:**
  - `docs/cli.md`, the "Cache hit" item: replace "A `tests:` map entry does not count as that pair." with: "A test that a `tests:` map entry adds for that source covers the line too, when a conventionally paired test is in the run. `--test` turns the map off." Keep the #467 citation on the no-pair sentence. Then add the action: "If a `ran_at_load` mutant has `tested: true` and a test outside that pair checks the value that the load built, add a `tests:` entry for that test. In a run with `--test`, the map is off: leave `--test` out, or confirm with `--test-command`."
  - `docs/cli.md`, "Extra tests for a source": one sentence after "A mapped test can thus also kill a mutant of another source in that run.": in a standalone run (no `--boot`, no `--rails`, no `--daemon`), a mapped test also runs the mutants on the lines of its source that run only while the source loads. Under `--strategy redefine` it runs them and cannot kill them. Cite #467.
  - `README.md`, step 3 of the run description: replace "A `tests:` map entry does not count." with the same rule in one sentence.
  - `docs/json-schema.md`, the paragraph on `ran_at_load[].tested` (it starts "Each `ran_at_load[]` entry also has `tested`"): one sentence after "when the class body of the mutated file made the call". In such a run, only a conventionally paired test and a test that a `tests:` map entry adds judge a line that runs only at load (#467), so map the test that checks the value. A user who sees `tested: true` reads this page, not the cache text of `docs/cli.md`.
  - `CHANGELOG.md`, under "Unreleased", "Changed". One entry, marked **Score change**: a mapped test now runs the mutants on its source's load-only lines in a standalone run, so a `ran_at_load` mutant can become `killed`. No score can fall. A cache of a run that holds a mapped test beside a convention test is captured again once. These mutants now run the mapped tests too, so such a run can take longer, and a mutant that times out or errors in a mapped test is `timeout` or `error` and counts in `no_verdict`. A red mapped test now stops a run on a cache hit too, because the clean check runs it. Name the two parts that stay (a test that is neither paired nor mapped, and a run with `--test`), with #467.
  - `.expectation-fit/decisions/pairing-of-sources-and-tests.md`, the line "Load-Only Line Pairing": the paired tests are the `Pairing.infer_tests` tests of the run, plus the `tests_by_source` tests of the run when the first list is not empty. Keep every test when no convention test is in the run. Replace the trailing cubic id with "(#467)": the rule is no longer the one that cubic recorded. If cubic's own copy of the old rule flags the new code in review, answer that thread with the new line.
- **Verification:** `bundle exec ruby -Ilib -Itest test/coverage_map_test.rb` and `test/cli_test.rb` pass. `test/load_time_test.rb`, `test/integration_test.rb` and `test/rspec_integration_test.rb` pass with no edit.

### U2. Full reload is the documented and tested route for a stored block of another file (#507)

Build this unit only when group 20-G is merged into `integration/v2.0`. If it is not, see "Drop rule".

- **Goal:** a user who sees `ran_at_load` on a mutant in a stored block knows which run gives the verdict, and a test keeps that true.
- **Requirements:** R7 to R9. AE7.
- **Dependencies:** group 20-G. No library code changes.
- **Files:**
  - New: `test/fixtures/rails_app/app/models/language_record.rb`, `test/fixtures/rails_app/app/models/language_product.rb`, `test/fixtures/rails_app/test/models/language_product_test.rb`.
  - `test/rails_full_reload_daemon_test.rb` (added by 20-G): one test.
  - `docs/rails-setup.md`, `docs/json-schema.md`, `CHANGELOG.md`, `.expectation-fit/decisions/reload-and-redefine-strategies.md`.
- **Approach:**
  0. First, find the L2 issue of 20-G by its title ("full_reload: give a verdict to a mutant on a line that the reload runs again"). If the 20-G builder did not file it, file it now with `enhancement`, `priority: medium`, `risk: medium`, `backlog`. The docs, the CHANGELOG entry and the test comment of this unit carry its number, so it must exist before commit 2. Below, "the L2 issue" is that number.
  1. Copy `test/fixtures/load_time/lib/language_record.rb` and `language_product.rb` into `app/models/` of the fixture app. Keep the class names and each method body. Change only the header comments: say that the file is the Rails copy of the #493 fixture, for #507.
  2. Copy `test/fixtures/load_time/test/language_product_test.rb` to `test/models/language_product_test.rb` of the app. Change `require "minitest/autorun"` to `require "test_helper"` and the parent class to `ActiveSupport::TestCase`. Keep the four tests.
  3. Run `bin/dogfood` and `bundle exec rake test:daemon`, and the daemon suite once more with `MUTINEER_EAGER_LOAD=1`, before the new test exists. Each must pass with the three new files (A4).
  4. Add `test_full_reload_gives_a_stored_block_of_another_file_its_verdict` to `test/rails_full_reload_daemon_test.rb`. Sources: both model files. Test: the new test file. Operators: `comparison`, `statement_removal`, `call_to_receiver`. Name each mutant by operator and source text, as `run_rows` in `test/class_macro_load_test.rb` does. Two runs:

     | Run | Expected |
     |---|---|
     | Daemon, `strategy: "reload"`, `MUTINEER_EAGER_LOAD=1` | The seven mutants of `LanguageRecord.language_field` are `ran_at_load`. Nine `initialize` mutants are `killed`. `comparison >` is `survived`. These are the rows of `LANGUAGE_STALE`. |
     | Daemon, `strategy: "full_reload"`, `MUTINEER_EAGER_LOAD=1` | The rows of `LANGUAGE_FRESH`, with one difference: `statement_removal limits[:language] = 35` is `ran_at_load`, and its `tested_at_load?` is false. So 15 `killed`, 1 `survived`, 1 `ran_at_load`. |

     Write both expected tables in the test file. Do not load `test/class_macro_load_test.rb` from a daemon test. A comment on the one `ran_at_load` row names the L2 issue. Set `MUTINEER_EAGER_LOAD` for both runs and remove it in an `ensure`, as the eager-load test in `test/rails_dogfood_daemon_test.rb` does. The probes did not show `tested_at_load?`, because the spike base has no such field: no test is selected for that line, so false is the expected value. If the run gives true, stop and report (RK7).
- **Docs:**
  - `docs/rails-setup.md`, the row "The caller loaded before the mutant": add that a daemon run with `--strategy full_reload` builds the calling class again with the mutant in place, so a mutant in a block that the macro stored gets a verdict. Add the exception in the same cell: a statement of the macro that no test runs after the load stays `ran_at_load` there (the L2 issue). Link the "Full reload (opt-in)" section of 20-G. Keep the citation that 20-G left there.
  - `docs/rails-setup.md`, the row "The macro and the class that calls it are both sources": add `--strategy full_reload` on a daemon run beside "`--daemon` with eager load off", with the same exception. Say that `--daemon` with eager load off gives that statement a verdict too, and `full_reload` does not (probes F3 and F2). Keep the #507 link.
  - `docs/rails-setup.md`, the row "A `ran_at_load` mutant is in a block": the confirm step names three runs, each with what it needs. `--daemon --strategy full_reload`: a Rails Minitest run on the daemon, also with `CI` set. `--daemon` with eager load off: the daemon, and `CI` not set. `--test-command`: every other run (RSpec, `--no-daemon`, a plain `--boot` run), and the only run that confirms a survivor.
  - `docs/rails-setup.md`, the row "A verdict is needed": it names `--test-command` only. Add: for a mutant in a block that a class macro stored, a daemon run with `--strategy full_reload` gives the verdict too.
  - `docs/rails-setup.md`, the paragraph that starts "Mutineer does not read `CI`": add two sentences. With `CI` set, a daemon run with `--strategy full_reload` still gives the block mutants a verdict. A statement of the macro that no test runs after the load stays `ran_at_load` there (the L2 issue): use `--test-command` for it, or a daemon run with eager load off.
  - `docs/json-schema.md`, the paragraph on `ran_at_load[].tested`: the sentence "Two coverage-guided runs can kill such a mutant" becomes three runs. The third is a daemon run with `--strategy full_reload`, when another class made the call: it builds that class again with the mutant in place. Keep the last sentence: a mutant that survives there is still `ran_at_load`, so only `--test-command` confirms a survivor.
  - `docs/json-schema.md`, the last item of the limit list under `ran_at_load` ("An in-process `redefine` run with a boot file loads the class..."): after "`--daemon` with lazy loading can kill it", add "and so can a daemon run with `--strategy full_reload`". Keep "(#507)".
  - `CHANGELOG.md`, under "Unreleased", "Changed": one entry. The docs name `--strategy full_reload` for a mutant in a block that a class macro of another file stored (#507). Say what stays: a mutant on a line that runs only at load stays `ran_at_load` (the L2 issue). The fixture counts go in the pull request body, not here.
  - `.expectation-fit/decisions/reload-and-redefine-strategies.md`: one line, "Redefine Keeps Its Load Order", in the "When ... Not when ..." form of that file. When a change proposes a new load order for in-process `redefine`, or a change to `Runner.preload_owners`, to give a verdict to a mutant of a macro that is `ran_at_load`: check that it names the three routes that exist and says why they are not enough. Not when: a maintainer chose that fix on #507. Cite #507 and #187. So the line records decision D1 and does not close it.
- **Test expectation for the prose:** none. The website checks apply.
- **Verification:** `bundle exec rake test:daemon` passes. `bundle exec rake site:build`, `node --test test/site_test.js` and the browser tests pass.

### U3. Records: issue comments, labels, and the note for 20-I

No commit. Do this after the pull request is open. Each comment starts with `**Claude:**`.

1. **#467:** what U1 changed (the mapped test), with P3a, P3b and T1. What stays: a kill by a test that is neither paired nor mapped (tracked by #588 too), a run with `--test`, and the no-pair case, which is a speed limit by design. Add corrections 1 to 3 of this plan.
2. **#507:** the decision for each limit (D1, D5, D6), the counts of P1a and of F1, F2 and F6 in one sentence each, a link to the plan copy in `docs/plans/` for the tables, and corrections 4 and 5.
3. **#588:** the measurement that its option 2 asks for. On the stored-block fixture, `full_reload` gives a verdict to 6 of the 7 mutants that are `ran_at_load` under `reload` with eager load. The one left has no selected test. Name the two missing parts (KTD5) and the 20-H rule.
4. **The L2 issue of 20-G** (found or filed in U2, step 0): add a comment with KTD5 and decision D2. If it has the `v2.0` label, move it to `backlog` (`gh issue edit <N> --add-label backlog --remove-label v2.0`).
5. **Labels, after the merge into `integration/v2.0`:** `gh issue edit 507 --add-label backlog --remove-label v2.0`, and the same for #467 (D7). Both labels exist. To undo: swap the two flags.
6. **Notes for 20-I:** add one comment on #284. For each reference app, record `summary.ran_at_load` and `summary.ran_at_load_tested` under `reload` and under `full_reload`. These numbers decide the priority of the L2 issue and of #588.

### Drop rule

- If 20-G is not merged when this group builds: build U1 and U3 without step 4. In U3 step 2, say that the docs change waits for 20-G. On this path the Definition of Done leaves out R7 to R9 and AE7, #507 keeps its `v2.0` label (U3 step 5 moves #467 only), and the builder writes in its report that U2 is open, so the orchestrator starts it after 20-G merges. The verdict of this plan still holds.
- If U1 fails its step 1 (the base already kills the mutant): stop and report. Do not build U2 alone.

---

## Commit order

1. `feat: a tests: map entry keeps a source's load-only lines (Refs #467)`: U1 with its docs.
2. `docs: name full reload for a block that a class macro stored, and pin it with a daemon test (Refs #507)`: U2.

The plan copy goes in commit 1: `docs/plans/2026-11-29-507-467-feat-load-time-code-plan.md`. A fix from review goes in a new commit that names its issue.

## Verification Contract

| Check | Command | Proves |
|---|---|---|
| Unit and CLI tests | `bundle exec ruby -Ilib -Itest test/coverage_map_test.rb`, and the same for `test/cli_test.rb` | AE1 to AE6 |
| Zero-dependency suite | `bundle exec rake test` | Nothing else moved. The exact-survivor oracle is green. |
| Load smoke | `ruby -Ilib -e 'require "mutineer"'` | The gem loads |
| Docs coverage | `bundle exec rake yard:strict` | Each changed method has a correct comment |
| Daemon tests | `bundle exec rake test:daemon`, and once with `MUTINEER_EAGER_LOAD=1` | AE7, and the new fixture breaks no daemon test |
| Rails dogfood | `test/fixtures/rails_app/bin/dogfood` | The new model files do not change the dogfood run |
| Website checks | The commands in `AGENTS.md`, "Website checks" | The docs build, and the generated `llms-full.txt` holds the new text |
| Pre-PR gate | The author self-check skill, `/ce-code-review`, `/fit-review`, then `/cubic-loop` in local mode, on the head commit | RULES, builder rule 6 |

Not needed: the Minitest 6 suite and the Prism 2 suite (no unit changes the Minitest integration or parsing), and `rake fizzy:sample` (U1 changes standalone maps only, and U2 changes no library code).

## Definition of Done

- R1 to R13 hold, and each acceptance example has its test.
- Each check in the Verification Contract is green on the pull request head.
- No test of the exact-survivor oracle and no test in `test/load_time_test.rb` or `test/class_macro_load_test.rb` was edited.
- The pull request has its labels, `Refs #467`, `Refs #507`, the table of "Decisions for David", "Planned by" and "Built by", the fixture counts of F1 and F2 in one sentence, and a link to the plan copy for the probe tables.
- The comments and label moves of U3 are done.
- `STATUS.md` is not in a commit. No "TRIAL" comment is in the diff.

## Risks

| # | Risk | Effect | Guard |
|---|---|---|---|
| RK1 | A mapped test is slow | Each mutant on a load-only line of that source now runs it. A timeout is a `timeout` result, which counts in `no_verdict`. | The mutant timeout comes from the capture time of the selected tests. The CHANGELOG entry says that these mutants run more tests. |
| RK2 | A cache is not captured again after a map change | A stale map hides or adds a test | AE4. `load_line_pairs` is saved and compared by code that exists (probe B3, B5). |
| RK3 | The keys of `tests_by_source` do not match the form of `relativize` | The rule never applies, with no error | The AE1 run goes through the CLI entry, once with `./lib/price.rb`. |
| RK4 | The clean check runs more tests on a cache hit | A mapped test is now on the map through the load-only lines, so a hit checks it | Intended. It is the test that a mutant can run. A red mapped test stops the run, as any covering test does. |
| RK5 | The fixture classes break a daemon test under eager load | A red daemon suite | U2, step 3, before the new test exists. |
| RK6 | Text conflicts with 20-G and 20-H in `docs/rails-setup.md`, `docs/json-schema.md` and `CHANGELOG.md` | A wrong merge of doc rows | Build after both are merged, from a fresh `origin/integration/v2.0`. Edit the rows as they are then. |
| RK7 | The 20-G build gives a status in the `full_reload` run that differs from probe F2 | The U2 test fails | Stop and report. Do not change the expected table to match without a cause. |

## Open Questions

1. The number of the L2 issue is not known until the 20-G builder files it (U2, step 0).
2. Decision D2 leaves `full_reload` with `ran_at_load` mutants that a fresh process can score. If David wants a verdict for them in 2.0, the orchestrator adds a group after 20-H2. The plan for it starts from KTD5.
3. Decision D7 reverses the `v2.0` label that David gave #507 on 2026-11-23. He can swap the labels back with one command for each issue.

## Limits left open

No limit is new. The builder files no new issue, except the L2 issue when it does not exist (U2, step 0).

| Limit | Tracked by |
|---|---|
| In-process `redefine` with a boot file loads each source class before the mutants (limit 1). By decision D1 the fix is not in `redefine`. | #507 (`backlog`) |
| A hook-block `def` is outside the #493 rule (limit 2) | #507 |
| A mutant with no probe inside the block, a probe that cannot speak, a call that runs only sometimes (limits 3a, 3b, 3c) | #507 |
| A block that leaves early, a test that replaces the probe's write, a `then` line (limits 4a, 4b, 4c) | #507 |
| A kill on a load-only line that only a test gives which is neither paired nor mapped (#467 case 1) | #467 (`backlog`), and #588 for the verdict |
| A `tests:` map is not active with `--test`, so the rule of U1 does not apply there | #467, cited in `docs/cli.md` |
| No test pairs with the source, so a cache hit checks every test (#467 case 2) | #467 |
| Under `full_reload`, a mutant on a line that runs only at load has no test, and a survivor on a line that ran at load is `ran_at_load` | The L2 issue of 20-G (`backlog` after U3), and #588 |
| A `ran_at_load` mutant has no verdict in the run that finds it | #588 |
| Code that runs only sometimes on a load line, and a test that checks the old copy of a block | #589 |

## Notes for 20-I

- Record `summary.ran_at_load` and `summary.ran_at_load_tested` for each reference app, under `reload` and under `full_reload` (U3, step 6).
- #507 and #467 are `backlog` after this group. They do not block the 2.0 checklist.

## Sources

- Issues #507 (no comment) and #467 (one comment, 2026-11-27), read with `gh` on 2026-11-29. Issues #426, #588, #589, #389 and #479. Review threads of pull request #462 on the `tests:` map.
- The earlier plan: `wip/2026-11-22-v1.10.0-round2/plans/group-R-load-time-redefine-plan.md` (aging by one week, verdict no-go for 1.10.0). The 1.11.0 plan `docs/plans/2026-11-27-552-554-feat-known-limits-plan.md` on `origin/main` (decision D1 and probe P7).
- Run folder: `RULES.md`, `WORKLIST.md`, `DECISIONS.md`, `plans/20-B-ran-at-load-plan.md`, `plans/20-G-plan.md` ("Interface for 20-H2 and 20-F", KTD10, D5, limit L2, U3, U4), `plans/20-G-spike.patch`, `plans/20-H-plan.md` (R18, KTD11, probe P6; read while its planner still wrote it), `plans/20-H2-spike.patch`.
- Code read on `origin/integration/v2.0` at `1bec6cdb` and on `origin/main` at `f998b2b3`: `Runner.preload_owners`, `Runner.run` and `Runner.execute` (`lib/mutineer/runner.rb`), `JobPlan.coverage_selection`, `ran_at_load?`, `stored_block_candidate?`, `stored_block_verdict` and `load_verdict` (`lib/mutineer/job_plan.rb`), `lib/mutineer/coverage_map/recording.rb`, `CoverageMap#initialize`, `cached_or` (`lib/mutineer/coverage_map/capture_reuse.rb`), `cache_hit?` and `partial_plan` (`lib/mutineer/coverage_map/cache.rb`), `CLI.convention_pairs`, `CLI.prepare_test_map!` and `CLI.autopair!`. `recording.rb` is the same on both branches.
- Rules: `AGENTS.md` ("Score-model discipline", "Shift-left rules"), `.expectation-fit/decisions/pairing-of-sources-and-tests.md`, `scoring-and-verdicts.md` and `reload-and-redefine-strategies.md`.
- Tools: Augment codebase retrieval for discovery, then `grep`.
- Source freshness: every source is current (checked on 2026-11-29), except the earlier plan, which is one week old and was checked against the code.

## Second opinion and plan validation

- **`/fit-validate-plan`:** four lenses, one round, on 2026-11-29. Report: `reports/20-F-fit-validate-plan.md` in the run folder. Verdict on the first draft: "Ready to implement", with no P0 and no P1. It gave 14 findings (6 P2, 8 P3), which are 13 after one repeat. All 13 are applied, one of them in part:
  1. The L2 issue number is needed before the docs commit. U2 now finds or files the issue first (step 0).
  2. The docs gave three routes with no rule for who can use which. The row now says what each route needs.
  3. Two more doc places named the routes and were not in U2: the `tested` paragraph of `docs/json-schema.md` and the row "A verdict is needed".
  4. The U1 doc sentences had no action for the user. They now say when to add a `tests:` entry and what to do under `--test`.
  5. A user who sees `tested: true` reads `docs/json-schema.md`. U1 adds one sentence there. The same sentence is not added to `docs/rails-setup.md`, because the rule applies to a run with no boot file.
  6. AE1 and AE2 named run states that a CLI run with no `--test` cannot reach. Both are reworded.
  7. The mapped-test sentence had no "standalone run" scope.
  8. "These mutants get a verdict" was too wide for `full_reload`: one of seven stays `ran_at_load`. The rows carry the exception.
  9. "Only adds kills" left out `timeout` and `error` (RK1). D4, D8, the CHANGELOG text and the verdict now say "no score can fall".
  10. The CHANGELOG entry lacked the slower run and the wider clean check.
  11. The method name `paired_tests_in_run` stays, and KTD1 says which words the comments use.
  12. The decision line keeps no cubic id, and "Redefine Keeps Its Load Order" is worded as a check with a "Not when" case.
  13. The fixture counts leave the CHANGELOG entry and stay in the pull request body.
- **From the lens notes (no finding):** the drop rule now says what the Definition of Done leaves out. The rule table is four rows with three candidate tests each, and it carries two cases that had their own capture test. The probe tables are in the plan copy only. A test for a project with a Minitest file and an RSpec file for one source runs first (R5). The U2 test sets and removes `MUTINEER_EAGER_LOAD`.
- **Not done:** the final text was not read again by a lens. No Codex second opinion ran for this plan.
- **Suite with the trial patch:** `bundle exec rake test` on `origin/main` at `f998b2b3` plus `plans/20-F-trial-467.patch`: 2,630 runs, 0 failures, 0 errors, 6 skips.

## Verdict

**Go.** The #467 change is reproduced, tried in a patch that adds 11 lines and lets no score fall, and the #507 part is docs and one test, because full reload gives the stored-block mutants their verdict and a fix inside `redefine` is still not worth a new load order.
