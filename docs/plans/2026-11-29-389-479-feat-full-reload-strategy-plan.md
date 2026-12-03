---
title: Full-reload strategy for Rails daemon runs, and the six kept-callback cases - Plan
type: feat
date: 2026-11-29
issues: [389, 479]
supersedes: docs/plans/2026-11-10-389-feat-rails-full-reload-strategy-plan.md
artifact_contract: ce-unified-plan/v1
product_contract_source: ce-plan-bootstrap
execution: code
---

# Full-reload strategy for Rails daemon runs, and the six kept-callback cases - Plan

Planned by: Fable 5.2, effort high, 2026-11-29

Suggested model and effort for the build: Opus 5.5, `medium`. The spike is done and its prototype is a patch file. The plan names each function, each test and each new string. Use `high` only for U2, if the builder wants more care on the daemon and coverage code.

## Goal Capsule

- **Group:** 20-G "Full reload" of the mutineer 2.0 run.
- **Issues:** #389 (a strategy that gives each mutant fork a freshly built app) and #479 (reload keeps both copies of a callback in six cases).
- **Objective:** a Rails team can pass `--strategy full_reload` on a `--daemon` run. Each mutant then runs on classes that Rails built once, with the mutant in place. Five of the six #479 cases give the verdict of a fresh process, and one is `ran_at_load`. None is a false kill. The run stops with a clear message when the app is not safe to reload.
- **Means:** one new stdlib-only file, `lib/mutineer/full_reload.rb`, and small changes in the daemon, the backend, the coverage capture and the CLI. The spike prototype (`plans/20-G-spike.patch` in the run folder) is the starting point.
- **Spike (unit U1 of the earlier plan):** done by the planner on 2026-11-29. Result: go. See "Spike results".
- **Authority:** this plan, then `AGENTS.md`, then the issue texts. This plan replaces `docs/plans/2026-11-10-389-feat-rails-full-reload-strategy-plan.md`. "Changes against the earlier plan" lists each difference.
- **Depends on:** `origin/integration/v2.0` must hold the four commits of `origin/main` up to `f998b2b3` (pull requests #586, #592, #601, #605). On 2026-11-29 it does not. The orchestrator merges `main` forward first (RULES, merge rule 5). If #592 is not in the base, do not build.
- **Execution profile:** one new pull request into `integration/v2.0`. Branch `feat/389-full-reload`. Labels: `enhancement`, `v2.0`, `priority: medium`, `risk: high`. No `breaking change` label: the strategy is opt-in and no default changes. Body: `Closes #389`, `Closes #479` (decision D4).
- **Who ships:** the builder opens the pull request. The orchestrator merges it into `integration/v2.0`. No agent merges into `main`, tags or releases.
- **Size:** medium. About 400 lines in `lib/` (130 of them the new file), about 700 lines of tests and fixtures, and doc rows.
- **Stop and report when:** the Socket check flags `RubyVM::InstructionSequence.compile_file` (risk RK1), or a parity test in U3 differs from the fresh-process verdict and the cause is not in this plan.

---

## Product Contract

### Summary

`--strategy full_reload` is a third value of `--strategy`. It works with `--daemon` and Minitest only.
Each daemon of such a run boots the app with class reloading on, and loads every class.
Each mutant fork compiles the mutant, gives it to Ruby in place of the source file, reloads the app and loads every class again. Then it runs the covering tests.
Each coverage capture fork and each clean-check fork reloads the app first, with no mutant. A test that goes red after a reload stops the run before any mutant.
The reload guards (`ReloadGuards`) and the concern placement (`ConcernBlocks`) are not used on this path.
`reload` and `redefine` runs do not change, except for one coverage fix (KTD11 part 1, decision D7).

### Problem Frame

The daemon uses the `reload` strategy. It `load`s the mutated file over classes that exist, so each class body runs a second time.
Pull requests #391, #451, #514 and #592 added a guard for each Rails macro that breaks on a second run. The guard code is 1,388 lines (`lib/mutineer/reload_guards.rb`).
Six cases remain where reload cannot tell which old callback a new one repeats (#479). It keeps both copies. A test that counts callback runs or errors then fails for each mutant of that file. Those kills are false. A warning names the class (#514), and the verdict stays wrong.
Reload also cannot place some methods. Each has a counted `unplaceable` cause (`Subject#unplaceable?`): a def in a concern's hook block (#297), a def in a superclass block (#492), a def a second load skips (#528, #529), a def that calls `define_callbacks` (#504), and a def that feeds a load-time skip (#543).

Vladimir Dementyev's prototype reloads the whole app in each fork instead. It needs the `require-hooks` gem and a hand-written boot file. Mutineer has no runtime dependency, so it cannot ship that prototype.

### Spike results

The planner ran the spike on 2026-11-29 in a scratch worktree of `origin/main` at `f998b2b3`. The prototype is `plans/20-G-spike.patch` (apply with `git apply` on `f998b2b3`). It contains spike-only switches (`MUTINEER_SPIKE_*`) and comments that say "SPIKE". The build removes them.
Apps: the fixture app `test/fixtures/rails_app` (Rails 7.2.3.1, Zeitwerk 2.8.2, Ruby 3.4.9, SQLite, no Bootsnap) and the pinned Fizzy sample of `rake fizzy:sample` (Rails 8.2.0.alpha, Zeitwerk 2.8.3, Bootsnap 1.24.5, Ruby 3.4.8, SQLite, 8 files, 63 mutants).
Each time is one run on a laptop that did other work. Treat each as an estimate.

| # | Question | Result |
|---|---|---|
| S1 | Does the hook place the mutant on Rails 8.2 with Bootsnap? | Yes. Fizzy: each of 57 mutant forks loaded the mutant once. 0 errors. |
| S2 | Does the boot turn reloading on when the test environment turns it off? | Yes. Fizzy's `config/environments/test.rb` sets `enable_reloading = false`. A `before_initialize` hook set `cache_classes = false`, and the main autoloader reloads. |
| S3 | Does the run stop for an app that is not safe to reload? | Yes. Fixture with a class attribute set in `after_initialize`: the clean check goes red, names `test/models/stale_note_test.rb`, and the run stops before any mutant. The same app passes under `reload`. |
| S4 | Are hook-block defs placed? | Yes. A def that `reload` scores `unplaceable` is killed (fixture `Loudness`). |
| S5 | Eager load against lazy load, Fizzy | Reload only: 0.21 s for each fork. Reload plus eager load: 0.52 s (mean of 57 forks). The first lazy prototype failed: the mutant file was gone when Rails loaded the source (28 errors, 9 false kills). KTD2 now compiles the mutant before the reload. A capture fork, which reloads with no mutant, took 0.70 s (mean of 9). |
| S6 | Does the worker database survive a reload? | Not by itself. With `connects_to` in `ApplicationRecord`, the tests of a fork used the shared database `test.sqlite3`. A second call of `RailsWorkerDb.after_fork` is wrong: it builds a name from the worker name (`test-0-0.sqlite3`), and the Fizzy clean check then went red for all 8 test files. Connecting the config of the first route again gave `test-0.sqlite3` on the fixture and a green Fizzy run (KTD7). PostgreSQL and MySQL: not run, the servers exist only in CI. |
| S7 | Cost for each mutant, Fizzy | `--jobs 1`: the mutant phase took 66.3 s under `reload` and 82.3 s under `full_reload`, 0.28 s more for each of 57 mutants. Whole run: 90.8 s against 115.1 s. `--jobs 4`, last pair of runs with the final prototype: 40.8 s against 45.8 s. Earlier pairs gave 55.6 s against 65.0 s, and 55.6 s against 55.3 s. |
| S8 | Do verdicts equal `reload` and a fresh process? | Fizzy: the same status for each of 63 mutant ids under `reload` and `full_reload`, at `--jobs 1` and `--jobs 4`, also with the final prototype (41 killed, 16 survived, 6 `no_coverage`). Fixture: 33 of 33 ids equal `reload` with eager load. The 29 scored mutants equal `--test-command`. `--test-command` kills 2 mutants that are `ran_at_load` here, and it scores 2 `no_coverage` mutants as survivors because it has no coverage. |
| S9 | A second app (rubygems.org) | Not run. It needs PostgreSQL and a new clone. It stays with #284 (limit L7). |
| S10 | Which Ruby versions have the hook? | A plain Ruby probe passes on 3.1.6, 3.3.6, 3.4.9 and 4.0.10. `__dir__` and `require_relative` match the source, and `$LOADED_FEATURES` holds the real path. |
| S11 | The six #479 cases | Each is a fixture now. Under `reload` each mutant is killed, and the warning names all 6 classes. Under `full_reload` 5 survive and 1 is `ran_at_load`. `--test-command` says survived for all 6. |
| S12 | A reference to a class from before the reload | A test that reaches the class only through a constant set at boot ran the original code. So did a test that calls the new class with no check and checks the result of the old class. The spike first scored those mutants `survived`, which is false. With KTD11 both cases score `no_coverage`. |
| S13 | A source in an autoload path that Rails does not eager load | The eager load skips it, so the mutant did not load and scored `error`. With one `Loader#load_file` call for the target (KTD4) it is killed. |
| S14 | How often do the new exclusions hit real code? | Fizzy sample: 0 of 8 sources are unmanaged, 0 of 63 mutants lose test credit through the live-class rule, and the one-entry-for-each-def fix moves 0 of 63 mutants under `reload`. The `not_reloaded` exclusion (D6) hits 0 of 63 Fizzy mutants and 0 of 33 fixture mutants. Not measured: a larger sample and a second app. |

Six defects that the spike found in its own prototype. Each has a rule in this plan and a test.

1. **One-line defs lost their tests.** After a reload, Ruby's method coverage lists the old class and the new class. `CoverageMap#lines_with_called_defs` skips a line where more than one method starts, so 7 of 33 fixture mutants became `no_coverage`. KTD11.
2. **A stale reference got credit.** A sum over both classes credited a test that ran only the old class. The mutant then survived falsely. KTD11 counts only a class that its name still finds.
3. **An empty map ran every test.** When no test reached new code, the daemon map was empty, and `DaemonBackend.coverage_map_from_client` fell back to the full test set. Both stale mutants then survived falsely. KTD11 keeps the empty map as a real map.
4. **A second `after_fork` call routed to a new, empty database** (S6). The fixture hid it, because its test helper loads the schema. KTD7.
5. **An autoload-only source scored `error`** (S13). KTD4.
6. **A test that reached the old and the new class kept its credit** (S12). KTD11 part 3.

One older defect that the spike found on `main`. It gets an issue (limit L6): with `connects_to` in `ApplicationRecord` and eager load off, a `reload` fork loads that class after the route and runs its tests on the shared database.

The zero-dependency suite with the prototype: 2,630 runs, 0 failures, 2 errors. Both errors are test doubles for the config that have no `strategy` method (`test/daemon_backend_contract_test.rb`, the two `coverage_reply` tests). U2 updates those doubles.

### Requirements

**Selecting the strategy**

- R1. `--strategy full_reload` is accepted on the command line and through the Action's `strategy` input. No default changes.
- R2. `full_reload` needs the daemon. A CLI run that does not use the daemon exits 2 and names `--daemon`. This covers `--no-daemon`, `--test-command` and `--boot` without `--daemon`. A library call of `Runner.execute` raises `Mutineer::ConfigError` with the same text. RSpec keeps the existing daemon rejection.
- R3. A `--dry-run` applies the same checks as a real run.

**Booting**

- R4. Each daemon of a `full_reload` run boots with class reloading on and loads every class after the boot and the `--require` files. The run prints one stderr line that says so.
- R5. When reloading is off after the boot, the daemon does not start. The message names the cause and what to do. The run does not fall back to `reload`. The run ends as any daemon boot failure does today (exit 1).
- R6. On an app Ruby that is not MRI 3.2 or later, or on an app that is not a Rails app (`--boot FILE --daemon` with no Rails), the daemon does not start, with a message. The run ends the same way.

**Placing a mutant**

- R7. In a mutant fork the mutant's text stands in for the source file at the file's real path. `require_relative` and `__dir__` resolve as for the source. `__FILE__` and `source_location` name the hidden mutant file, as under `reload`.
- R8. A source that the reloading autoloader does not manage is known at boot, when the app's Zeitwerk can answer (KTD5). Its mutants score `unplaceable` and do not run. One stderr line counts and lists those files.
- R9. When a mutant fork finishes its reload and Ruby did not load the mutant, the mutant scores `error`. The details name the file.
- R10. These defs are placeable under `full_reload`: a def in a concern's hook block, a def in a superclass block, a def that calls `define_callbacks`, and a def that feeds a load-time skip. A `Subject#not_reloaded` def stays `unplaceable` (decision D6).
- R11. The writing connection of a fork uses the fork's worker database, also when a class body calls `connects_to` during the reload. A second role, such as `reading:`, keeps the shared database (limit L6).

**Safety and scoring**

- R12. Each coverage capture fork and each clean-check fork reloads the app with no mutant, then runs its tests. A red test stops the run with the existing "unmutated suite is not green" message and exit code. The message adds text about state set at boot and what to do.
- R13. A reload that raises with no mutant stops the run before any mutant. The message names `full_reload`.
- R14. A test gets credit for a line of a source only when it ran the code that the reload built. A test that called a method of a class from before the reload gets no credit for that source file. Its mutants are `no_coverage` unless another test covers them. One stderr line counts those tests and sources, also on a cache hit.
- R15. No new status and no new JSON key. `unplaceable`, `no_coverage`, `ran_at_load` and `error` keep their counts and their place in the unrun share. The score formula does not change.
- R16. Under `full_reload`, `summary.callback_growth` is `[]`, and none of the six #479 cases is `killed`.
- R17. The docs say when to use the strategy, how to turn it on, what it costs, what it needs from the app (`to_prepare`), and its limits.

### Acceptance Examples

- AE1. **Covers R10, R16.** Given the six fixture classes of #479 and their tests, when `--daemon --strategy full_reload` runs them, then no mutant is `killed`, 5 are `survived`, the `RangedNote.floor` mutant is `ran_at_load` with `tested: true`, and `summary.callback_growth` is `[]`. Under `--strategy reload` the growth list names all 6 classes.
- AE2. **Covers R12.** Given the fixture with `MUTINEER_RELOAD_UNSAFE=1`, when a `full_reload` run starts, then it stops before any mutant, and stderr names `test/models/stale_note_test.rb` and `to_prepare`.
- AE3. **Covers R14.** Given the fixture with `MUTINEER_STALE_REGISTRY=1`, when a `full_reload` run scores `app/models/stale_note.rb` with `stale_note_test.rb` or with `stale_mixed_test.rb`, then both mutants are `no_coverage`, none is `survived`, and stderr has the stale-reach line with the test and the source.
- AE4. **Covers R8.** Given `lib/fixture_rounding.rb`, which an initializer requires, when it is a source of a `full_reload` run, then its mutant is `unplaceable`, no request is sent for it, and stderr names the file.
- AE5. **Covers R2.** Given `--rails --no-daemon --strategy full_reload`, when the run starts, then it exits 2 and stderr names `--daemon` once, with one `mutineer:` prefix.
- AE6. **Covers R11.** Given the fixture with `MUTINEER_CONNECTS_TO=1`, when a `full_reload` run with 2 workers runs a test that records the database of its writing connection, then each record names `test-0.sqlite3` or `test-1.sqlite3`, and no file `test-0-0.sqlite3` exists after the run.
- AE7. **Covers R7, R9.** Given a fork whose reload does not load the target, when the fork ends, then the mutant is `error` and the details name the file.
- AE8. **Covers R13.** Given the fixture with `MUTINEER_RELOAD_RAISES=1` (a class body that raises on its second load), when a `full_reload` run starts, then it stops before any mutant and stderr names `full_reload`.
- AE9. **Covers R9, KTD4.** Given the fixture with `MUTINEER_AUTOLOAD_ONLY=1` and the source `extras/extra_rule.rb`, when a `full_reload` run scores it, then its mutant is `killed`, not `error`.

### Scope Boundaries

**Not built, with the reason:**

- No default change. `reload` stays the daemon's strategy (decision D1).
- No `.mutineer.yml` key. `strategy` is a command-line setting (`STABILITY.md`, `docs/cli.md`). Evidence that would change this: a user who needs it in the config file.
- No verdict for `ran_at_load` mutants. `JobPlan.ran_at_load?`, `JobPlan.load_verdict` and `JobPlan.stored_block_verdict` do not change. Group 20-F owns that (decision D5, limit L2).
- No macro mutants. That is group 20-H2 (#397).
- No lazy-load mode (limit L5).
- No in-process `full_reload` and no RSpec (limit L4).
- No change to `ReloadGuards` or `ConcernBlocks`.

### Changes against the earlier plan

The plan of 2026-11-10 was written before pull requests #391, #451, #509, #514, #524 and #592. Its line numbers are stale. This table says what happens to each decision.

| Earlier plan | Now | Why |
|---|---|---|
| U1 spike, two days | Done. See "Spike results". | The planner ran it. |
| KTD1 third `--strategy` value | Kept. | |
| KTD2 `load_iseq` hook, `compile_file` inside the hook | Kept, and the mutant is compiled before the reload. | A syntax error shows before the reload. The mutant file can be gone when Rails loads the source (S5). |
| KTD3 a `TracePoint` and a prepended `cache_classes=` writer | Replaced by `ActiveSupport.on_load(:before_initialize)`. | It is a public Rails hook and needs no patch of a Rails class. Checked on Rails 7.2 and 8.2 (S2). |
| KTD4 eager load at boot and after each reload | Kept, plus one `load_file` call for a target that the eager load skipped (S13). | |
| KTD5 boot list and fork counter | Kept. Only the main autoloader is asked. `Loader#cpath_expected_at` returns nil for an unmanaged file. | Rails turns reloading on for the main loader only. The first prototype waited for an error and listed no file. |
| KTD6 a new `reload_check` daemon command that runs the whole test set | Dropped. The reload runs in each capture and clean-check fork. | The fork hook `coverage_after_fork` already runs in each of those forks, also on a cache hit (#398). No second test run and no new command. |
| KTD7 route, reload, check the route, route again if needed | Kept. The second route connects the config of the first route. | S6: a name built again from the current config is wrong. |
| KTD8 skip `ConcernBlocks` and the guards | Kept. The payload still carries the reach probe. | `ReachProbe.wrap_mutation` and `forget_load_reach` apply as today. |
| KTD10 no new status | Kept. | |
| R8 to R14, AE1 to AE5 | Kept or renumbered. R13, R14, AE3, AE8 and AE9 are new. | Spike defects 1 to 6. |
| Q1 to Q8 | Answered under "Decisions for David". | The run does not ask. |

### Corrections to the issues

- **#389 says the prototype ignores `hook_def`, so hook-block mutants are unplaced.** With the raw mutated file, the reload runs the mutated block in each new includer (S4). No `hook_def` is needed.
- **#389 names a require hook or `require-hooks`.** Neither is needed. The hook is `RubyVM::InstructionSequence.load_iseq`, from the standard library.
- **#389 says the extra cost is 0.6 to 0.9 s for each mutant.** The spike measured 0.52 s for each fork and 0.28 s more than `reload` for each mutant at `--jobs 1`, on another machine and a smaller sample.
- **#479 case 2, "the same block code on the concern and the class body".** Two blocks in two files do not compare the same: the key holds the file (`ReloadGuards::RepeatedCallbacks.block_key`). The case needs one block literal that both run, such as a class method that the concern's hook and the class body both call. The fixture `BlockNote` has that shape.
- **#479 case 3, "the same validator option names with different values".** The copy is kept only when a mutant changes the value. With def-only mutants that is a mutant in a method that the class body calls, so its line ran at load. Under `full_reload` that mutant is `ran_at_load`, not `survived`.
- **#479 case 6.** One block in a loop does not grow. Two identical block literals, one behind `@done ||=`, do.

---

## Planning Contract

### Key Technical Decisions

- KTD1. **`full_reload` is a third `--strategy` value, daemon only, opt-in.** `Config#full_reload?` is the one predicate. The rule "needs the daemon" has one home: `Config#check_full_reload!` raises `Mutineer::ConfigError` with `"--strategy full_reload needs --daemon (it reloads the app in each daemon fork)"`. `CLI.validate!` and `Runner.execute` both call it. A dry run does not reach `Runner.execute`, and a library call does not reach the CLI, so both calls are needed. `CLI.run` already rescues `ConfigError`, adds the `mutineer:` prefix and exits 2. Without the Runner call, `Runner.run` would treat the unknown value as `reload` with no error. Rejected: a separate boolean, because two settings would describe one choice.
- KTD2. **Substitute through `RubyVM::InstructionSequence.load_iseq`.** The fork writes the mutant to the hidden file beside the source, as `DaemonServer.apply_payload` does today. It compiles that file with `compile_file` at once. A module prepended to the singleton class of `RubyVM::InstructionSequence` returns that compiled code when Ruby loads the source's real path, and calls `super` (Bootsnap) or returns nil for any other path. A counter records each hit. Rejected: `RubyVM::InstructionSequence.compile` of the mutant string, because 0.6.1 removed string execution for supply-chain scanners. Rejected: `require-hooks`, a runtime gem. Rejected: tell Zeitwerk to ignore the source and `load` the mutant, because a file that owns a namespace directory would then define a module where the mutant defines a class.
- KTD3. **Turn reloading on with a `before_initialize` hook.** Before the boot file loads, `FullReload.enable_reloading!` requires `active_support/lazy_load_hooks` and registers `ActiveSupport.on_load(:before_initialize) { |app| app.config.cache_classes = false }`. Rails runs that hook after the environment file and before it sets up the main autoloader. After the boot, `FullReload.after_boot!` raises unless `Rails.application.config.cache_classes == false` and `Rails.autoloaders.main.reloading_enabled?` (R5). A `LoadError` from that require means the app has no ActiveSupport. `enable_reloading!` ignores it, and `after_boot!` then refuses the app (R6). Rejected: a boot file that the user writes, as in the prototype.
- KTD4. **Eager load after the boot and after each reload.** Each class body then runs with the mutant before the tests. Rails does not eager load a directory that is only in `autoload_paths`. So when the counter is zero after the eager load, `FullReload.reload!` calls `Rails.autoloaders.main.load_file(real_path)` once, when the loader has that method. If the call raises and the counter is above zero, the mutant itself raised while it loaded: raise that error again, so the mutant scores `error` as on the eager-load path. If the counter is still zero, the mutant did not load (R9): raise the R9 message, with the class and message of the `load_file` error when there was one. Rejected: lazy load, 0.3 s cheaper on Fizzy, because a mutant that no test loads would pass with no error (limit L5).
- KTD5. **Two placement guards.** At boot, `FullReload.unmanaged(sources)` asks `Rails.autoloaders.main.cpath_expected_at(real_path)` for each source. Nil means the reloading loader does not manage the file. An error from the call counts as nil. The ready reply carries the list as `"unmanaged_sources"`, and `DaemonClient#unmanaged_sources` reads it with `Array(...)`, so it is an empty Array for another strategy. `DaemonBackend.job_result` scores a subject in such a file `unplaceable` (R8). A loader with no `cpath_expected_at` method (an older Zeitwerk) gives an empty list, and the fork counter then reports the file as `error` (R9). The name is `unmanaged`, not `unreloadable` as in the patch, so it does not read like `Subject#not_reloaded`.
- KTD6. **The clean check is the reload-safety check.** `DaemonServer.coverage_after_fork` runs in each capture fork (`CoverageMap#fork_capture`) and each clean-check fork (`CoverageMap#fork_clean_pass?`). Under `full_reload` it also calls `FullReload.reload!` with no mutant. A red test then reaches `JobPlan.abort_if_unclean!` as today. A reload that raises makes the capture fail, and the same method stops the run (R13). The capture discards coverage from before the test (`Coverage.result(clear: true, stop: false)`), so the reload adds no line to a test. Cost: one reload for each capture fork (0.7 s on Fizzy). Rejected: a second run of the whole test set.
- KTD7. **Route, reload, connect the first route again when the reload moved it.** The fork routes to its worker database first, as today, so a class body that queries during the reload uses the worker database. `RailsWorkerDb.after_fork` and `RailsWorkerDb.connect` store the worker config in `@routed_config`. After the reload, the new `RailsWorkerDb.route_again` returns when the current database of `ActiveRecord::Base` equals the stored one. Otherwise it calls `establish_connection(@routed_config)` and `verify_connection!`. A failure raises, so the mutant scores `error`. The capture hook calls it too. Rejected: a second call of `after_fork(worker)`. `worker_db_config` builds its name from the current config, so the second call connects `test-0-0.sqlite3`, a new empty database (S6).
- KTD8. **No guards and no concern placement on this path.** `DaemonBackend.job_result` sends `ReachProbe.wrap_mutation(mutated, mutation, reach_path, reach_key)` as `"code"`, with no `"hook_def"` and no `"callback_growth_log"`. It does not call `JobPlan.reload_code`. `DaemonServer.apply_payload` calls `FullReload.reload!` in place of `ConcernBlocks.load_mutant`. `ReloadGuards.install!` does not run in such a fork, so Rails macros run unpatched.
- KTD9. **`Subject#unplaceable?("full_reload")` is `not_reloaded == true`.** The class is new, so a hook block, a superclass block, a `define_callbacks` call and a load-time skip all run once with the mutant. A `||=` or `defined?` guard on a constant that Zeitwerk does not remove still skips its code, so those defs stay `unplaceable` (decision D6, limit L3). `DaemonBackend` passes `"full_reload"` or `"reload"` to `unplaceable?`. It does not pass `config.strategy` as it is, because a library caller can set `daemon: true` with another strategy value.
- KTD10. **`ran_at_load` does not change.** A survivor on a line that ran at load is still `ran_at_load`. That is strict: it adds no kill and no survivor. Fixture numbers: 2 of 33 mutants, and a fresh process kills both (S8). Group 20-F decides their verdict.
- KTD11. **Coverage counts the code that the reload built.** Four changes in the capture:
  1. **One entry for each def.** `CoverageMap#method_call_entries` gives one entry for each def, keyed by start line and start column, with the sum of its call counts. Today a def in a hook block with two includers has two entries, so its line is skipped and its mutants are `no_coverage` on an eager-loaded run (reproduced on `main` with `reload`). This part applies to every strategy (decision D7). A cache from before this rule rebuilds once: `CoverageMap#save` writes a marker key, and the cache checks that today make a cache from before #426 rebuild (`cache_hit?`, and the partial-reuse path) require it.
  2. **Only a live class counts.** Under `full_reload`, an entry counts only when its owner is live. `CoverageMap#live_owner?` walks the owner's name from `Object`. The owner is live when the walk ends at that same module. It is not live when a name is missing, when a name is a pending autoload, or when the walk ends at another module. The walk uses `autoload?` and `const_defined?` before `const_get`, so it loads no file. An owner with no name is live, because it cannot be checked (limit L1). For a singleton class the walk uses `attached_object`.
  3. **A test that ran old code gets no credit for that file.** Under `full_reload`, `CoverageMap#fork_capture` drops the coverage of a source file when the test called a method there whose owner is not live (`CoverageMap#stale_owner_ran?`). The payload names those sources. `CoverageMap` keeps them by test, saves them in the cache file, and gives them to the tool in the coverage reply as `"stale_reach"`. `DaemonBackend.coverage_map_from_client` prints the stale-reach line once for each run (text in U2). A new capture of a test replaces its entry, and an empty list removes it. The place that drops a removed test from a cached map drops its entry too.
  4. **An empty map from a capture that worked is a real map.** Under `full_reload`, `DaemonBackend.coverage_map_from_client` takes its `narrowed` branch then too, with its own stderr line.
- KTD12. **The coverage cache key holds the strategy.** `CoverageMap#compute_digest` adds `"strategy\0full_reload\0"` under `full_reload` only, so other caches stay valid. A map captured after a lazy boot gives tests credit for load-only lines. A `full_reload` map does not. The spike saw one mutant change from `ran_at_load` to `killed` with a reused cache.
- KTD13. **Warnings are off during the reload.** A file that sets an extra constant, such as `LedgerRowBase = Struct.new(:cents)`, prints two Ruby warnings in each fork. `FullReload.reload!` sets `$VERBOSE` to nil for the reload and the eager load, and restores it, as `ConcernBlocks.load_mutant` does (#364).
- KTD14. **No growth check.** `Runner.execute` sets `checks_growth` to false under `full_reload`, so `extras[:callback_growth]` is `[]` and no log file is made.
- KTD15. **App Ruby floor: MRI 3.2.** `live_owner?` needs `Class#attached_object` (Ruby 3.2) to check a singleton method. Without it a class method of an old class would count as live. `FullReload.after_boot!` refuses an older Ruby (R6, decision D8). Ruby 3.1 is past its end of life.
- KTD16. **Opt-in, label `v2.0`, not breaking.** See decision D1.

### Interface for 20-H2 and 20-F

Groups 20-H2 (macro mutants on the daemon, #397) and 20-F (load-time code, #507 and #467) build on these points. The build must keep each name.

| Point | What it is | Who uses it |
|---|---|---|
| `Config#full_reload?` | True when `strategy == "full_reload"`. After `Config#check_full_reload!` it implies `daemon`. | 20-H2: the check that allows macro operators. 20-F: the branch for load-time verdicts. |
| Payload `"code"` | The whole mutated file, with the reach probe when one applies. No `"hook_def"`. Ruby compiles it once in place of the source during the reload. | 20-H2: a mutation in a class body needs no placement rule. Any valid edit of a managed file is placed, except a `not_reloaded` def. |
| No guards | `ReloadGuards.install!` and `ConcernBlocks` do not run in a `full_reload` fork. | 20-H2: #397 asks to narrow `EnumRedeclaration` and `CallbackReskipping` before macros are mutated. That holds for `reload` only. Under `full_reload` no guard is active. |
| `Subject#unplaceable?("full_reload")` | True only for `not_reloaded`. | 20-H2: a macro subject returns false here unless discovery marks it `not_reloaded`. |
| `DaemonClient#unmanaged_sources` | Real paths of the sources that the reloading autoloader does not manage, from the ready reply. An Array. It is empty for another strategy. | 20-H2: macro mutants of such a file are `unplaceable` by the same branch in `DaemonBackend.job_result`. |
| `FullReload.reload!(source_file = nil, mutant_path = nil)` | The one method that reloads and eager loads. With no argument it reloads with no mutant. | 20-F: the place to measure which lines a reload runs again. |
| `DaemonServer.coverage_after_fork` | Calls `FullReload.reload!` in each capture and clean-check fork, before `Coverage.result(clear: true, stop: false)`. | 20-F: a `Coverage.peek_result` between those two calls gives the lines that the reload ran again. `load_lines` minus those lines are the lines that only the boot ran. |
| What a fork guarantees | Each class body of each managed file that Rails eager loads ran once with the mutant in place, and so did each `to_prepare` block. An initializer and an `after_initialize` block did not run again. | 20-F: a load-time line in a managed file is not stale in the fork. A line that only an initializer ran still is. |
| What 20-G does not give | A test selection for a line that runs only at load. `JobPlan.coverage_selection` is unchanged, so such a mutant has no covering test and stays `ran_at_load`. | 20-H2 adds the class-wide selection of its plan (KTD9 there). 20-F adds its rule for #467. |

Spike evidence for 20-F: both `ran_at_load` mutants of the fixture (`PriceList.price`, `HelperChainNote.note_callbacks`) run again in a `full_reload` fork, and a fresh process kills both. With a cached map from a lazy boot, which gave the second one a test, `full_reload` killed it.

### Decisions for David

The run takes each recommendation. The builder copies this table into the pull request body.

| # | Choice | Recommendation | Why | Other option |
|---|---|---|---|---|
| D1 | Default or opt-in | Opt-in in 2.0. `reload` stays the daemon's strategy. | It stops a run for an app that sets state at boot outside `to_prepare`, it is proven on two apps and SQLite only, and it has limit L1. | Make it the default for `--rails --daemon` in 2.0, after the three-app proof of #284. |
| D2 | Where the reload-safety check runs | In the existing capture and clean-check forks. | No new command, no second test run, and it runs on a cache hit. | A `reload_check` command that runs the whole test set once (the earlier plan). |
| D3 | A test that reaches a class from before the reload | The test gets no credit for that source file, and stderr counts those tests (KTD11). One case stays open and needs David's written yes on the pull request: a class with no name from before the reload counts as live (limit L1). | The named cases become `no_coverage`, which is counted. A class with no name cannot be checked by name. | Drop the credit of every test that calls a method of a class with no name. That would hide real coverage of `Class.new` and `Struct.new` classes. |
| D4 | #479 | `Closes #479`. The six cases are tests, and the growth warning names `--strategy full_reload`. | The issue names full reload as the fix. | `Refs #479`, and keep it open until `full_reload` is the default. |
| D5 | `ran_at_load` under `full_reload` | No change. Group 20-F decides. | A verdict needs a rule for which tests judge load-time code (#467). | Give those mutants a verdict in this pull request. |
| D6 | `not_reloaded` defs | Stay `unplaceable` under `full_reload`. | A guard on a constant that Zeitwerk does not remove still skips the def. Fail closed. | Place them, and accept a false survivor for such a guard. |
| D7 | The one-entry-for-each-def fix (KTD11 part 1) | Apply it to every strategy. | One rule. Without it a one-line def in a hook block with two includers is `no_coverage` on each eager-loaded run. It can lower a score, so it goes in the CHANGELOG as a score change. It moved 0 of 63 mutants on the Fizzy sample. | Apply it under `full_reload` only, and file the `reload` case as an issue. |
| D8 | App Ruby floor for `full_reload` | MRI 3.2 or later. | The live-class rule needs `attached_object`. The other strategies keep their floor. | Allow 3.1 and accept that a class method of an old class counts as live. |
| D9 | Eager or lazy load after a reload | Eager. | The fork can prove that the mutant loaded. | Lazy: 0.3 s less for each mutant on Fizzy (limit L5). |
| D10 | PostgreSQL, MySQL and a second app | The pull request adds `full_reload` tests to each of the two CI database suites. The three-app proof stays with #284. | The planner cannot run those servers. | Hold the pull request until a second app is checked. |
| D11 | How reloading is turned on | Mutineer does it at boot (KTD3). | The user changes no file. | Ask the user to set `config.enable_reloading = true` in the test environment. |
| D12 | Build model | Opus 5.5, `medium`. | The design is settled and a prototype exists. | Opus 5.5, `high`. |

### Assumptions

- A1. `integration/v2.0` holds `main` up to `f998b2b3` when the build starts. If groups 20-C, 20-D or 20-E changed `CLI.validate_daemon!`, `Config.resolve` or `DaemonBackend.job_result` first, the builder applies this plan to the new text. Pull request #245 adds `Config#remember_requested_strategy!`, which restores a written strategy when a run leaves the daemon. A written `full_reload` on such a run must exit 2 (R2), not run in process. Check the message on that base: it must name why the run left the daemon, not only `--daemon`.
- A2. `__FILE__` and `source_location` name the hidden mutant file. `reload` already does this.
- A3. Rails 7.1 or later is the documented floor. Rails 7.0 has `cache_classes=` too, and it is not checked.
- A4. The Socket check does not flag `compile_file` of a file (risk RK1).
- A5. A reload that raises in each capture fork reaches the "no test recorded coverage, and capture failed for" branch of `JobPlan.abort_if_unclean!`. The planner read this and did not run it. AE8 checks it first.

### Places that compare reports or expect fixed text

| Place | What it expects | Effect |
|---|---|---|
| `test/cli_test.rb`, the #479 warning tests | The header start, and the text "--no-daemon --strategy redefine, or with --test-command". | U4 adds two sentences after that text. Both stay. |
| `test/cli_daemon_test.rb`, `test_daemon_forces_reload_when_redefine_requested` | `redefine` becomes `reload` with a warning. | Unchanged. U2 adds the `full_reload` twin. |
| `test/daemon_backend_contract_test.rb` | The `reload` payload, `hook_def`, the boot config keys, and config doubles with no `strategy`. | The `reload` payload does not change. The boot config gains `strategy`. Update the config doubles of the two `coverage_reply` tests. |
| `rake/fizzy_sample.json` | Counts under the default strategy. | Expected to stay as it is. `bundle exec rake fizzy:sample` is a required check, because D7 changes every strategy. |
| `test/docs_contract_test.rb`, `test/site_test.js` | Docs tables and links. | Run the website checks after U4. |
| `.expectation-fit/decisions/reload-and-redefine-strategies.md` | One line for each rule. | U4 adds lines. |

---

## Implementation Units

Commit order: U1, U2, U3, U4. Each commit passes the local gate.

### U1. The app-side module (#389)

**Goal:** `Mutineer::FullReload`, stdlib only, with unit tests that need no Rails.

**Requirements:** R5, R6, R7, R9.

**Files:**

- `lib/mutineer/full_reload.rb` (new). Start from the patch. Remove `MUTINEER_SPIKE_LAZY`, `MUTINEER_SPIKE_TIMING`, `timing` and the `eager:` argument. Rename `unreloadable` to `unmanaged`, and ask the main loader only.
- `test/full_reload_test.rb` (new, zero-dependency suite).

**Contents of the module:**

- `FullReload::Substitute#load_iseq(path)`: returns the compiled mutant when `path` is the target, else `super` when defined, else nil. Adds 1 to `FullReload.hits`.
- `FullReload.enable_reloading!`: KTD3.
- `FullReload.after_boot!`: raises one of three messages, then calls `Rails.application.eager_load!`.
  - R6, no Rails app (`Rails.application` is not defined or nil): `"full_reload needs a Rails app (it reloads through Rails.application.reloader). Run without --strategy full_reload."`
  - R6: `"full_reload needs MRI Ruby 3.2 or later in the app (it uses RubyVM::InstructionSequence.compile_file and Class#attached_object). Run without --strategy full_reload."`
  - R5: `"full_reload: class reloading is off after the boot. Something set config.cache_classes or config.enable_reloading after the environment file loaded, for example an initializer. Remove that setting for the test environment, or run without --strategy full_reload."`
- `FullReload.unmanaged(sources)`: KTD5. Returns real paths.
- `FullReload.reload!(source_file = nil, mutant_path = nil)`: sets `hits` to 0. With a mutant, compiles `mutant_path` and stores `[real path of source_file, compiled code]`. Prepends `Substitute` once. With `$VERBOSE` nil: `Rails.application.reloader.reload!`, then `Rails.application.eager_load!`, then the `load_file` call of KTD4 when the counter is zero, with its two error rules. With a mutant and zero hits it raises `"full_reload: the reload did not load <file>, so the mutant did not run"` (R9).
- `FullReload.same_file?(path, real)`: equal strings, or equal base names and equal real paths. The base-name test keeps `File.realpath` off the path of every other file.

The file loads with no Prism and none of the rest of the gem, like `concern_blocks.rb`. Each method and constant has a YARD comment.

**Test scenarios** (each runs in a fork, with temp files):

- `test_the_hook_gives_the_mutant_on_require`: `widget.rb` returns `:original`. With the mutant armed, `require` gives `:mutant` and `hits` is 1.
- `test_the_hook_gives_the_mutant_on_load`.
- `test_dir_and_require_relative_resolve_as_for_the_source`.
- `test_loaded_features_holds_the_real_path`.
- `test_same_file_matches_the_target_and_nothing_else`: one table. Rows: the same string, a path through a symlinked directory, the same base name in another directory, another base name in the same directory, a path that does not exist, a relative path.
- `test_the_hook_calls_an_earlier_load_iseq_for_other_files`: a stand-in module that defines `load_iseq` gets the other paths and not the target.
- `test_a_mutant_with_a_syntax_error_raises_before_the_reload`: `compile_file` raises `SyntaxError`, and the stand-in reloader was not called.
- `test_zero_hits_raises_with_the_file_name` (AE7): a stand-in `Rails` whose reloader loads nothing.
- `test_a_target_the_eager_load_skipped_is_loaded_once`: three rows for the stand-in loader's `load_file`. It requires the target: no raise, and `hits` is 1. It raises before the target loads: the R9 message holds the class and message of that error. It requires the target and then raises: that error is raised again.
- `test_reload_restores_verbose`.
- `test_unmanaged_lists_a_file_the_main_loader_does_not_manage`: a stand-in loader. Rows: nil, a name, a raise, and a loader with no `cpath_expected_at`.
- `test_after_boot_refuses_when_reloading_is_off` (R5), `test_after_boot_refuses_an_old_ruby` and `test_after_boot_refuses_an_app_with_no_rails` (R6), with a stand-in `Rails` or none.
- `test_the_file_loads_without_prism`: a new Ruby process requires `lib/mutineer/daemon_server.rb`, and `Prism` stays undefined.

**Verification:** `bundle exec ruby -Ilib -Itest test/full_reload_test.rb`, then `bundle exec rake yard:strict`.

### U2. Wire the strategy from the CLI to the fork (#389)

**Goal:** a `full_reload` run boots, places mutants, captures coverage and scores, end to end.

**Requirements:** R1 to R4, R8, R10 to R15.

**Files and changes:**

- `lib/mutineer/config.rb`: add `full_reload` to the `:strategy` values. Add `Config#full_reload?` and `Config#check_full_reload!` (KTD1).
- `lib/mutineer/cli.rb`:
  - Usage text: `--strategy NAME      reload (whole file), redefine (one method) or full_reload (a Rails app with --daemon only: reloads the app for each mutant); default: reload`.
  - `validate!` calls `config.check_full_reload!` after `validate_test_command!`, so a `--test-command` run gets the text below. Check that the call sits inside the `rescue Mutineer::ConfigError` of `CLI.run`.
  - `validate_daemon!` returns for `reload` and `full_reload`.
  - `validate_test_command!`: for `full_reload` it exits 2 with `"mutineer: --test-command cannot be combined with --strategy full_reload (full_reload needs --daemon; --test-command already gives each mutant a new process)"`. The `redefine` text stays.
- `lib/mutineer/runner.rb`: `Runner.execute` calls `config.check_full_reload!` before the external branch. `checks_growth` is false under `full_reload` (KTD14).
- `lib/mutineer/subject.rb`: `unplaceable?("full_reload")` (KTD9), and the doc comment. Remove the `MUTINEER_SPIKE_PLACE_ALL` switch of the patch.
- `lib/mutineer/daemon_backend.rb`:
  - `boot_config` adds `strategy: config.strategy`.
  - `job_result`: `subject.unplaceable?(config.full_reload? ? "full_reload" : "reload")`. Then a subject whose real path is in `client.unmanaged_sources` is `unplaceable` (or `no_coverage` for a `:maybe` selection, as today). The `"code"` comes from `ReachProbe.wrap_mutation` under `full_reload` (KTD8).
  - `coverage_map_from_client`: the empty-map branch (KTD11 part 4), with the text `"[mutineer] full_reload: no test ran a line of the sources after the reload, so every mutant that did not run at load scores no_coverage. Read the line above about classes from before the reload, or run without --strategy full_reload to compare."` The stale-reach line (KTD11 part 3) prints before it when the reply has `"stale_reach"`.
  - The stale-reach line, once for each run: `"[mutineer] full_reload: 2 test files ran code of 1 source through a class from before the reload (a reference that the app keeps from boot). Those tests get no credit for that source, so its mutants can score no_coverage. Set the reference in config.to_prepare. Sources: app/models/stale_note.rb"`. Singular and plural forms are correct. It names at most three sources, and `--verbose` lists each source with its tests. Paths are escaped as in `CLI.warn_callback_growth`.
  - The R4 line, once for each run: `"[mutineer] --strategy full_reload: each daemon boots with class reloading on and loads every class."`
  - The R8 line, once for each run: `"[mutineer] full_reload: 1 source is not managed by the Rails autoloader that reloads, so its mutants are unplaceable and do not run: lib/fixture_rounding.rb. Use --strategy reload or --test-command for it."` Same count, cap and escape rules.
- `lib/mutineer/daemon_client.rb`: `attr_reader :unmanaged_sources`, set from the ready reply.
- `lib/mutineer/daemon_server.rb`: the protocol comment. `boot!` calls `FullReload.enable_reloading!` before the boot file, and `FullReload.after_boot!` and `FullReload.unmanaged` after the `--require` files. The ready reply adds `"unmanaged_sources"`. `coverage_after_fork` calls `FullReload.reload!` and `route_again`. `apply_payload` calls `FullReload.reload!(source_file, f.path)` inside the tempfile block and skips `ConcernBlocks.load_mutant`. `run_mutant` calls `route_again` after `apply_payload`. `build_coverage_map` passes `strategy: @cfg["strategy"]` and adds `"stale_reach"` to its reply.
- `lib/mutineer/rails_worker_db.rb`: `@routed_config` in `after_fork` and `connect`, and `RailsWorkerDb.route_again` (KTD7).
- `lib/mutineer/coverage_map.rb`: a `strategy:` argument that sets `@full_reload`, and a reader for the stale-reach map.
- `lib/mutineer/coverage_map/recording.rb`: `method_call_entries` (KTD11 part 1), for the Hash shape and the `[line, column, count]` row shape. `live_owner?` and `stale_owner_ran?` (parts 2 and 3).
- `lib/mutineer/coverage_map/capture.rb`: `fork_capture` drops a stale source and names it in the payload. `accept_capture_payload` records it.
- `lib/mutineer/coverage_map/cache.rb`: the marker key of KTD11 part 1, and the stale-reach map in `save`, in the cache read, and in the place that drops a removed test.
- `lib/mutineer/coverage_map/skeleton_digest.rb`: `compute_digest` (KTD12).
- `lib/mutineer/job_plan.rb`: `abort_if_unclean!` takes `full_reload:`. When true, both raise sites that name test files add this text right after the file list: `" This run uses --strategy full_reload, so each check reloads the app first. If these tests pass without --strategy full_reload, the app sets state at boot outside config.to_prepare and the reload loses it. Move that setup into config.to_prepare, or run without --strategy full_reload."` The two sites are "Failed: <files>." and "no test recorded coverage, and capture failed for <files>". `DaemonBackend.coverage_map_from_client` passes the flag at each of its calls.

**Test scenarios:**

- `test/config_test.rb`: `test_strategy_accepts_full_reload`, `test_full_reload_predicate`, `test_check_full_reload_raises_without_the_daemon` (the text has no `mutineer:` prefix).
- `test/cli_daemon_test.rb`: `test_full_reload_with_the_daemon_is_kept` (no "forcing reload" warning), `test_full_reload_without_the_daemon_exits_2` (AE5: stderr has the prefix once), `test_full_reload_with_test_command_exits_2` (it asserts the `--test-command` text), `test_a_dry_run_checks_full_reload` (R3), `test_full_reload_with_rspec_keeps_the_daemon_rejection`.
- `test/runner_test.rb`: `test_execute_refuses_full_reload_without_the_daemon` (`ConfigError`, and no daemon is spawned), `test_a_full_reload_run_checks_no_callback_growth`.
- `test/subject_test.rb`: `test_full_reload_places_each_reload_cause_but_not_reloaded`. One row for each of the five causes.
- `test/daemon_backend_contract_test.rb` (stubbed client):
  - `test_a_full_reload_payload_is_the_mutated_file_with_no_hook_def`: a hook-block subject with a `reload_hook_call`. The `"code"` has no `store_hook_def` and no `ReloadGuards` call.
  - `test_full_reload_sends_a_def_that_reload_cannot_place`.
  - `test_full_reload_keeps_the_reach_probe`: a `:maybe` selection still sends `reach_path` and `reach_key`.
  - `test_an_unmanaged_source_is_unplaceable_without_a_request` (AE4).
  - `test_unmanaged_sources_warn_once_with_a_count`: 1 source and 4 sources (the cap).
  - `test_a_full_reload_run_keeps_an_empty_daemon_map_as_a_real_map`: twin of `test_a_narrowed_run_keeps_an_empty_daemon_map_as_a_real_map`.
  - `test_stale_reach_warns_once_with_counts`.
  - `test_boot_config_carries_the_strategy`.
- `test/coverage_map_test.rb`:
  - `test_a_def_with_two_owners_is_one_entry`: two keys with the same line and column. The line is credited. Hash shape and row shape.
  - `test_two_defs_on_one_line_are_still_skipped`: two columns.
  - `test_live_owner_follows_the_name`: one table. Rows: a class its name finds (live), a class whose name finds another class, a class whose name finds nothing, a nested name whose parent is gone, a name that is a pending autoload, a singleton class of a live class, a singleton class of an old class, a class with no name (live). The test also asserts that `$LOADED_FEATURES` is the same before and after.
  - `test_full_reload_drops_a_source_that_old_code_ran_in`: the payload has no coverage for that source and names it.
  - `test_another_strategy_counts_every_owner`.
  - `test_the_digest_differs_for_full_reload_only`.
  - `test_a_cache_from_before_the_def_entry_rule_rebuilds_once`: a cache with no marker key is a miss. One with it is a hit.
  - `test_the_cache_keeps_the_stale_reach_map`.
  - `test_a_recaptured_test_replaces_its_stale_reach_entry`: three rows on a partial reuse. A recaptured test that no longer reaches old code (entry gone), one that still does (entry kept), and a removed test (entry gone).
- The file that tests `abort_if_unclean!` today: `test_the_unclean_message_names_full_reload_after_the_file_list`, for both raise sites. `test_another_strategy_keeps_the_message`.
- `test/rails_worker_db_test.rb`: `test_route_again_connects_the_first_config_when_the_database_moved`, `test_route_again_does_nothing_when_the_database_is_the_same`, with the stubs that file already uses.

**Verification:** `bundle exec rake test`. The Minitest 6 run, because the capture and clean check change. `bundle exec rake fizzy:sample` on the committed branch: the stored counts must match.

### U3. Fixtures and daemon tests: the six #479 cases and each spike probe (#479, #389)

**Goal:** each of the six cases, and each spike repro, is a fixture with an expected verdict.

**Requirements:** R4, R8 to R14, R16. AE1 to AE4, AE6, AE8, AE9.

**Fixture files** (most are in the patch; change each comment that says "Spike"):

| #479 case | Class | Files | What grows under `reload` |
|---|---|---|---|
| 1. The same `&:name` | `StampedNote` (exists) | new test `test/models/kept/stamped_note_count_test.rb` | `before_save(&:stamp)` in the concern and the class body |
| 2. The same block code, with a new captured value | `BlockNote` | `app/models/block_note.rb`, `app/models/concerns/same_block.rb` | `logs_block`, called by the hook and the class body |
| 3. The same validator option names | `RangedNote` | `app/models/ranged_note.rb`, `app/models/concerns/min_title.rb` | `length: { minimum: floor }`, when a mutant changes `floor` |
| 4. A stateless callback object | `ObjectNote` | `app/models/object_note.rb`, `app/models/stamper.rb`, `app/models/concerns/object_stamps.rb` | `before_save Stamper.new` twice |
| 5. A new anonymous class | `AnonymousNote` | `app/models/anonymous_note.rb` | `before_save(Class.new { ... })` |
| 6. Fewer copies on a second run | `OnceNote` | `app/models/once_note.rb` | a second block behind `@done \|\|=` |

Each class has `def urgent?(level) = level > 2`, except `RangedNote`, whose mutant is in `floor`. Each test in `test/models/kept/` checks the exact list of callback runs, or the exact count of errors, and calls the mutated method with no check of its result. So the honest verdict of each mutant is `survived`.

Other fixtures in the patch: `app/models/concerns/loudness.rb`, `app/models/loud_note.rb` and its test (S4). `app/models/stale_note.rb`, `config/initializers/stale_note.rb`, `test/models/stale_note_test.rb` and `test/models/stale_mixed_test.rb` (S3, S12). `lib/fixture_rounding.rb`, its initializer and its test (AE4). `test/models/route_probe_test.rb` and the `connects_to` switch in `app/models/application_record.rb` (AE6). `extras/extra_rule.rb`, its test and the `MUTINEER_AUTOLOAD_ONLY` switch in `config/application.rb` (AE9).

Fixtures the builder adds: one def in a superclass block and one def that feeds a load-time skip (R10). A switch `MUTINEER_RELOAD_RAISES=1` for a class body that raises on its second load (AE8). A switch that sets `config.cache_classes = true` in `after_initialize` (R5).

Check before the commit: `bin/dogfood` and each existing daemon test still pass with the new files in `app/models`, also with `MUTINEER_EAGER_LOAD=1`, which loads every new class.

**New test file:** `test/rails_full_reload_daemon_test.rb`, added to `DAEMON_TESTS` in `Rakefile`. It uses `Mutineer::Runner.execute` with `strategy: "full_reload"`, as `test/rails_dogfood_daemon_test.rb` does.

- `test_each_kept_callback_case_runs_once_under_full_reload` (AE1): one run over the six sources and six tests. It asserts by class: `survived` for cases 1, 2, 4, 5 and 6; `ran_at_load` with `tested_at_load` for case 3; 0 killed; 0 errored; `extras[:callback_growth] == []`.
- `test_reload_still_names_each_kept_callback_class`: the same run under `reload`. `extras[:callback_growth]` names the 6 classes. This pins the repro, not the false kills.
- `test_a_fresh_process_says_survived_for_each_kept_callback_case`: `--test-command` with `bundle exec ruby -Itest -e 'ARGV.each { |f| require File.expand_path(f) }' %{files}` on the six files. Each mutant is `survived`. No skip.
- `test_full_reload_matches_reload_on_the_shared_models` (S8): `order`, `postage`, `parcel`, `shipment`, `billing/fee`. The same status for each mutant id under `reload` with `MUTINEER_EAGER_LOAD=1` and under `full_reload`, at 1 worker and at 2.
- `test_full_reload_kills_a_hook_block_def_that_reload_cannot_place` (S4): `unplaceable` under `reload`, `killed` under `full_reload`.
- `test_full_reload_places_a_superclass_block_def_and_a_load_time_skip` (R10): each verdict equals the expected fresh-process verdict.
- `test_full_reload_does_not_mark_a_define_callbacks_def_unplaceable` (R10): `HelperChainNote.note_callbacks`. Its mutants are `unplaceable` under `reload` with eager load off. Under `full_reload` none is `unplaceable` and none is `error`. They are `ran_at_load` (KTD10).
- `test_an_app_that_loses_state_on_reload_stops_the_run` (AE2): `Mutineer::SmokeCheckError`. The message names the test file, then `full_reload` and `to_prepare`.
- `test_a_reload_that_raises_stops_the_run` (AE8). Run it first and record the message in the pull request.
- `test_a_test_that_ran_the_old_class_gets_no_credit` (AE3): two runs, one with each test file. `no_coverage` for both mutants, and the stale-reach line names the test and the source. A third run with a warm cache prints the line again.
- `test_a_source_the_autoloader_does_not_manage_is_unplaceable` (AE4).
- `test_a_source_that_rails_does_not_eager_load_is_scored` (AE9).
- `test_the_worker_database_survives_connects_to` (AE6), with 2 workers.
- `test_a_full_reload_boot_refuses_when_reloading_stays_off` (R5): the run ends with `DaemonBootError`, and the message names reloading and the two ways out.
- `test_a_one_line_hook_def_with_two_includers_is_scored` (KTD11 part 1): under `reload` with eager load, and under `full_reload`.
- In `test/daemon_postgres_test.rb` and `test/daemon_mysql_test.rb`: one `full_reload` run each, same expectations as the `reload` run beside it, plus one run with `MUTINEER_CONNECTS_TO=1` that checks the database name. They skip with no server, as today.

**Verification:** `bundle exec rake test:daemon`. In CI: the `rails dogfood` job with the PostgreSQL and MySQL suites.

### U4. Docs, Action text, CHANGELOG, decisions, limit citations and follow-up issues (#389, #479)

**Goal:** a user can turn the strategy on and knows its cost and limits. Each limit has an issue.

**Requirements:** R1, R16, R17.

**Files:**

- `lib/mutineer/cli.rb`, `warn_callback_growth`: add after the existing text: `" On a --rails --daemon Minitest run, --strategy full_reload builds each class once, so no class runs a callback twice. It needs an app that is safe to reload (docs/rails-setup.md, Full reload)."`
- `docs/rails-setup.md`: a section "Full reload (opt-in)", in this order.
  1. Use it when: the run prints the "after a reload" warning; many mutants are `unplaceable` under `--daemon`; mutants `error` on a class body that runs twice.
  2. The command.
  3. What the boot changes (R4), and the cost: 0.5 s for each fork on Fizzy, and one reload for each capture fork.
  4. What the app needs: state set at boot belongs in `config.to_prepare`. Show the stop message and the fix.
  5. "A mutant is `no_coverage` on a file that has tests": the stale-reach line, what it means and the fix. Name limit L1.
  6. `unplaceable` for a source that the reloading autoloader does not manage, and for a `not_reloaded` def.
  7. Limits: Minitest and daemon only; app Ruby 3.2 or later; `ran_at_load` unchanged; a `reading:` role keeps the shared database (L6); an older Zeitwerk gives `error` in place of `unplaceable`.
  Update the "Default strategy" row, the "A class runs a callback twice after a reload" row and the daemon table.
- `docs/cli.md`: the `--strategy` row. `docs/ci.md`: the Action `strategy` row. `action.yml`: the `strategy` description only. No Bash changes.
- `docs/json-schema.md`: the `unplaceable` text gains the `full_reload` causes (`not_reloaded`, an unmanaged source) and says which `reload` causes `full_reload` places, with a link to the new docs section. The `callback_growth` row says `[]` under `full_reload`. The `no_coverage` text names the stale-reach case.
- `README.md`: the strategy table row. `STABILITY.md`: `--strategy` accepts a third value, with no default change.
- `CHANGELOG.md` under Unreleased: "Added" for `--strategy full_reload` (#389, #479). It says: five of the six #479 cases give the verdict of a fresh process and one is `ran_at_load`; the cost; the limits by issue number. "Fixed" for the one-entry-for-each-def coverage fix, marked **Score change**, with the note that the first run after the upgrade captures every test again.
- `.expectation-fit/decisions/reload-and-redefine-strategies.md`: four lines, each in the "When ... Not when ..." form of that file, with the issue number. "Full Reload Skips The Guards" (KTD8), "Full Reload Counts Live Classes Only" (KTD11), "Full Reload Keeps Not-Reloaded Defs Unplaceable" (KTD9), "Route Again With The First Config" (KTD7).
- `docs/plans/2026-11-29-389-479-feat-full-reload-strategy-plan.md`: a copy of this plan. Add one line under the title of the 2026-11-10 plan: "Superseded by the plan of 2026-11-29."
- **Limit citations.** These places name #389 as the tracker of a limit that stays open after this pull request. Move each to the issue of limit L2: `JobPlan.ran_at_load?` and `JobPlan.stored_block_candidate?` comments (`lib/mutineer/job_plan.rb`), `docs/json-schema.md` (three places), `docs/rails-setup.md` ("Re-running that class body is #389"), `test/class_macro_load_test.rb`, and `test/runner_test.rb`. Keep the #479 and #389 numbers in `ReloadGuards::RepeatedCallbacks` comments, and add "use `--strategy full_reload`". Do not edit released CHANGELOG entries.

**Follow-up issues the builder files** (existing labels only, all four label kinds): see "Limits left open".

**Verification:** `bundle exec rake site:build`, `node --test test/site_test.js`, the browser tests, `bundle exec rake test` (docs contract tests).

---

## Verification Contract

| Command | Why |
|---|---|
| `bundle exec rake test` | The zero-dependency suite: U1, U2, docs contract. |
| `ruby -Ilib -e 'require "mutineer"'` | Load smoke. |
| `bundle exec rake yard:strict` | 100% documented, with the new module. |
| `bundle exec rake test:daemon` | U3. It needs the bundle of `test/fixtures/rails_app`. |
| `BUNDLE_GEMFILE=gemfiles/minitest6.gemfile bundle exec rake test` | The capture and the clean check change. |
| `bundle exec rake site:build`, `node --test test/site_test.js`, `npm test --prefix test/browser` | U4 changes published docs. |
| `bundle exec rake fizzy:sample` | Required. D7 changes the coverage of every strategy, and this run shows that the default strategy still gives the stored counts. If a count moves, explain it by D7 in this pull request and run `bundle exec rake fizzy:record`. |

## Definition of Done

- Each test named in U1 to U3 exists and passes. Each failed before its unit, except the tests that guard today's behaviour.
- AE1 to AE9 hold in tests.
- A run without `--strategy full_reload` gives the same payload, boot behaviour and verdicts as before, except the one coverage fix of D7, which has its own test and CHANGELOG entry.
- No new status and no new JSON key (R15). The oracle tests stay green.
- No `MUTINEER_SPIKE_*` switch, no "SPIKE" comment and no timing code remains.
- Each limit in "Limits left open" has its issue, and the docs and code comments cite it.
- The pull request body has What, Why, How, the "Decisions for David" table, "Planned by" and "Built by", `Closes #389` and `Closes #479`. It asks David for the written yes of decision D3.

## Risks

| # | Risk | Handling |
|---|---|---|
| RK1 | The Socket check flags `RubyVM::InstructionSequence.compile_file`. 0.6.1 removed `eval` for such a flag. | `compile_file` reads a file, not a string. If the check fails, stop, leave the pull request as a draft, and report. No other stdlib way exists. |
| RK2 | PostgreSQL and MySQL were not run. | The two CI suites get `full_reload` tests. `route_again` connects the config that the first route stored. |
| RK3 | An app sets `cache_classes` after `before_initialize`. | R5 refuses the boot with a message. |
| RK4 | Reloading on changes app behaviour in tests (template caching, the reloader middleware). A request test could start a second reload, which would run `connects_to` again with no second route. | Opt-in. The clean check runs in that state, so a red suite stops the run. Docs name it. The mutant file is a hidden file, which the Rails file watcher does not match, so no second reload is expected. Not run: the fixture has no web stack. It is part of the #284 comment (L7). |
| RK5 | The earlier groups change the same functions. | A1. The builder applies the plan to the new text and runs the full gate. |
| RK6 | `load_iseq` is an MRI hook. | R6 refuses another Ruby at boot. Checked on 3.1, 3.3, 3.4 and 4.0. |
| RK7 | The D7 fix moves `no_coverage` mutants into the score on eager-loaded `reload` runs. | It is a real verdict. CHANGELOG marks the score change. The Fizzy sample is a required check. |
| RK8 | The stale-reach map in the cache and the reply, the cache marker, and the stale-reach line are not in the prototype. The drop rule itself is. | U2 names each place and each test. |

## Open Questions

None blocks the build. Each has a default above.

1. Does David want `full_reload` as the 2.0 default (D1)? The default answer is no.
2. Does David accept limit L1 in writing on the pull request (D3)? Until he does, the pull request can merge into `integration/v2.0`, and the limit is a point to settle before that branch goes to `main`.

## Limits left open

The builder files one issue for each row, with a type label, a priority label, a risk label and the version label shown.

| # | Limit | Issue to file | Labels |
|---|---|---|---|
| L1 | A class with no name from before the reload counts as live. A test that reaches a source only through such a class keeps its credit, and the mutant can survive falsely with no warning. Old code that a test runs with no method call of an old class, such as a block stored at boot, is not seen either. No case is known on the fixture or on Fizzy. | "full_reload: a class with no name from before the reload keeps its test credit". David's written yes on the pull request is needed (D3). | `bug`, `priority: medium`, `risk: medium`, `v2.0` |
| L2 | A line that the reload runs again still gets `ran_at_load` or no test, so its mutant has no verdict. On the fixture that is 2 of 33 mutants, and a fresh process kills both. | "full_reload: give a verdict to a mutant on a line that the reload runs again". Move the #389 limit citations here. Group 20-F reads it. | `enhancement`, `priority: medium`, `risk: medium`, `v2.0` |
| L3 | A `not_reloaded` def is `unplaceable` under `full_reload`, also when Zeitwerk removes its constant and the def would run. | "full_reload: place a def behind a guard on a constant that the reload removes" | `enhancement`, `priority: low`, `risk: medium`, `backlog` |
| L4 | No in-process `full_reload`, and no RSpec. | "full_reload without the daemon, and for RSpec" | `enhancement`, `priority: low`, `risk: medium`, `backlog` |
| L5 | No lazy-load mode. Eager load costs 0.3 s for each fork on Fizzy. | "full_reload: an option to skip the eager load after a reload" | `enhancement`, `priority: low`, `risk: medium`, `backlog` |
| L6 | Older defect on `main`: with `connects_to` in `ApplicationRecord` and eager load off, a `reload` daemon fork runs its tests on the shared database. Under each strategy a second role, such as `reading:`, keeps the shared database. | "The daemon runs tests on the shared database when a class body calls connects_to after the route". Repro: fixture with `MUTINEER_CONNECTS_TO=1`, `--strategy reload`, `test/models/route_probe_test.rb`. | `bug`, `priority: high`, `risk: medium`, `v2.0` |
| L7 | Proof on PostgreSQL, MySQL, Rails 7.0, 7.1, 8.0 and 8.1, an older Zeitwerk (no boot list, `error` in place of `unplaceable`), and a second app. | No new issue. A comment on #284 with the spike table and the CI results. | none |

## Sources

- Issues #389, #479, #413, #397, #507, #467, #284. Pull requests #514, #524, #592.
- `docs/plans/2026-11-10-389-feat-rails-full-reload-strategy-plan.md` (the earlier plan) and `docs/plans/2026-11-10-397-feat-class-body-macro-mutants-plan.md` (KTD9, the daemon part).
- Code read at `origin/main` `f998b2b3`: `DaemonServer` (`boot!`, `run_mutant`, `apply_payload`, `coverage_after_fork`, `build_coverage_map`), `DaemonBackend` (`job_result`, `boot_config`, `coverage_map_from_client`), `ConcernBlocks.load_mutant`, `ReloadGuards.during_load` and `RepeatedCallbacks`, `Subject#unplaceable?`, `JobPlan.reload_code` and `abort_if_unclean!`, `CoverageMap` (`fork_capture`, `fork_clean_pass?`, `cached_or`, `cache_hit?`, `lines_with_called_defs`, `compute_digest`), `RailsWorkerDb` (`after_fork`, `connect`, `worker_db_config`), `CLI.run`, `CLI.validate!` and `validate_daemon!`, `Config.resolve`.
- Spike files: `plans/20-G-spike.patch` in the run folder. The reports and logs were in the planner's scratch folder and are not kept.

## Second opinion and plan validation

- **`/fit-validate-plan`, round 1** (Expectation Fit 0.9.0, four lenses, 2026-11-29): Revise first. 22 findings: 1 P1, 10 P2, 11 P3. Report: `reports/20-G-fit-validate-plan.md` in the run folder.
- **Applied: 21.** The P1 (a false survivor for a test that reaches the old and the new class, tracked only by an issue) led to KTD11 part 3 and the stale-reach line, with a probe on the fixture. Other changes: one home for the daemon rule (KTD1), the autoload-only source (KTD4, S13, AE9), a reload that raises (R13, AE8), the rules of `live_owner?`, the cache marker for D7, the wording of R2, R11 and the objective, each new message with a way out, the name `unmanaged`, risk ids, the frequency estimates (S14), the Fizzy sample as a required check, and table tests for the two match rules.
- **Declined: 1.** The simplicity lens asked to call `RailsWorkerDb.after_fork(worker)` a second time in place of a new `route_again`. The planner ran it: the second call connects a new empty database (S6). `route_again` stays, with the config of the first route.
- **No Codex second opinion.** The planner did not run one for this plan.
- **Round 2** (predictability and convention lenses on the revised text): Ready to implement. Each of the 14 prior gaps of those two lenses is closed. 5 new P3 findings, all applied: the errors of the `load_file` call (KTD4), an app with no Rails (R6), the wording of the unclean message, the stale-reach entry of a recaptured or removed test, and the frequency of the `not_reloaded` exclusion (S14). The simplicity and experience lenses did not run again.

## Verdict

**go.** The spike gave the same status as `reload` for each of 63 Fizzy mutants and the verdict of a fresh process for the 29 scored fixture mutants, the six #479 cases stop being false kills, and each defect the spike found has a rule and a test in this plan.
