---
title: Class-body macro mutants on --test-command (20-H1) and on the full-reload daemon (20-H2) - Plan
type: feat
date: 2026-11-29
issues: [397]
pull_requests: [564]
supersedes: docs/plans/2026-11-10-397-feat-class-body-macro-mutants-plan.md
artifact_contract: ce-unified-plan/v1
product_contract_source: ce-plan-bootstrap
execution: code
---

# Class-body macro mutants on --test-command (20-H1) and on the full-reload daemon (20-H2) - Plan

Planned by: Fable 5.2, effort high, 2026-11-29

Suggested model and effort for the build. 20-H1: Opus 5.5, `medium`. A tested port of the prototype is in the run folder, and this plan names each change to it. 20-H2: Opus 5.5, `medium`, and `high` for unit U7, which chooses the tests that judge a mutant.

## Goal Capsule

- **Groups:** 20-H1 "Macro mutation on `--test-command`" and 20-H2 "Macro mutation on the daemon" of the mutineer 2.0 run.
- **Issue:** #397 (mutate class-body macros: `scope`, `validates`, associations, callbacks).
- **Objective:** a Rails team can learn if its tests notice a removed validation, association, callback, scope or macro option. A report never shows such a mutant as tested when the backend could not place it.
- **Means, 20-H1:** two opt-in operators, `macro_removal` and `macro_option_removal`. They run on `--test-command` only. Every other backend stops with exit 2. Five commits (U1 to U5).
- **Means, 20-H2:** the same operators also run on `--daemon --strategy full_reload` (group 20-G). A macro mutant runs every test file of the run. Four commits (U6 to U9).
- **Prototype:** draft pull request #564 (branch `feat/397-class-body-macros`, 4 commits, base `main` of 2026-11-10). It is replaced, not retargeted (decision D1). Its code, ported to `origin/integration/v2.0` at `1bec6cdb` by the planner, is `plans/20-H-spike.patch` in the run folder.
- **Authority:** this plan, then `AGENTS.md`, then the issue text. This plan replaces `docs/plans/2026-11-10-397-feat-class-body-macro-mutants-plan.md`. "Changes against the prototype and the earlier plan" lists each difference.
- **Depends on, 20-H1:** `origin/integration/v2.0` with `main` merged forward to `f998b2b3` or later (pull request #592 changes the fields of `Subject` and the arguments of `Project::SubjectVisitor`). If group 20-E2 (#508, id format 3) is merged first, use its `decline(mutation)` form (assumption A2).
- **Not a dependency, but a ship condition for 2.0:** the fix of finding F2 (limit L6, decision D12). Without it, `--test-command` does not start on an app that locks another `uri` version, and 20-H1 gives such an app no backend for macro mutants.
- **Depends on, 20-H2:** group 20-G (`--strategy full_reload`) and 20-H1, both merged into `integration/v2.0`. If 20-G is not merged, do not build 20-H2. Set its row to `waiting`.
- **Execution profile:** two new pull requests into `integration/v2.0`. 20-H1: branch `feat/397-macro-mutants-test-command`, body `Refs #397`. 20-H2: branch `feat/397-macro-mutants-full-reload`, body `Closes #397` (decision D8). Labels for both: `enhancement`, `v2.0`, `priority: medium`, `risk: high`. No `breaking change` label: both operators are opt-in and no default changes.
- **Who ships:** the builder opens each pull request. The orchestrator merges it into `integration/v2.0`. No agent merges into `main`, tags or releases.
- **Stop and report when:** a default run (no macro operator) changes a mutant, an id, a score or an exit code. Also when a parity check of U4 or U9 differs and the cause is not in this plan.
- **Size:** 20-H1 is medium: about 330 lines in `lib/`, about 600 lines of tests and fixtures, and doc rows. 20-H2 is small to medium: about 120 lines in `lib/`, about 350 lines of tests and fixtures, and doc rows.

---

## Product Contract

### Summary

Mutineer mutates only `def` bodies today. This plan adds two opt-in operators for calls in a class body.
`macro_removal` replaces one listed macro call, with its block, by `nil`.
`macro_option_removal` replaces one keyword option of such a call, for example `dependent: :destroy`, by `**{}`.
A macro mutant needs a class body that Ruby runs from the start with the mutant in it. Two backends give that: `--test-command` (a new process for each mutant) and, after 20-H2, `--daemon --strategy full_reload` (Rails builds each class again in the fork).
Each other backend stops with exit 2 and names the two that work.
A run that selects no macro operator gives the same mutants, ids, scores and exit codes as before.

### Problem Frame

Subjects are `Prism::DefNode`s only. `Project::SubjectVisitor#visit_def_node` creates each subject, and `Mutators::Base#mutations_for` visits only `subject.def_node.body`. So a class body is never mutated.
Much of a Rails model is class-body code (probe P4). Vladimir Dementyev's Fizzy report names this gap, and it lists a real Fizzy bug of this kind: a missing `has_many :entropies, dependent: :destroy`.

The backends differ in what they do with a class-body edit (probe P3 shows the two failures):

| Backend | What happens to a macro mutant | Result |
|---|---|---|
| `--strategy redefine` | It loads one mutated `def`. A macro has no `def`. | `Isolation` raises on a nil `def_node`, and the mutant scores `error`. |
| `--strategy reload`, in process and on the daemon | It loads the mutated file over the class that exists. The removed macro stays in effect. | A false survivor: 3 of 3 in probe P3. |
| `--test-command` | `Runner.run_external` writes the mutated file with `FileSwap.with`, and a new process runs the suite. | The verdict of a fresh class body (probes P5, P6). |
| `--daemon --strategy full_reload` (20-G) | The fork reloads the app with the mutant in place of the file. Rails builds each class again. | The verdict of a fresh process: 38 of 38 in probe P7. |

### Probes run for this plan

All probes ran on 2026-11-29. Scratch files are not kept, except the files in `plans/` that this section names.
"Fizzy" is the pinned clone of `rake fizzy:sample` (`palkan/fizzy` at `f220e4832`, Rails 8.2.0.alpha, Ruby 3.4.8, SQLite), copied to a scratch folder. "The seven sample files" are the model files of `rake/fizzy_sample.json`.
Each time is one run on a laptop that did other work. Treat each as an estimate.

| # | Probe | Result |
|---|---|---|
| P1 | Port the prototype. `git diff 354c77de d9c5fc6b` for `lib/` and the unit tests, applied to `origin/integration/v2.0` at `1bec6cdb` with a three-way merge. | 6 files in `lib/` and 2 test files had text conflicts (the `rescue_body` operator, the method counts of #386, the `Subject` fields of #492 and #503). All are resolved in `plans/20-H-spike.patch`. `bundle exec rake test` with the patch: 2,608 runs, 0 failures, 2 errors. Both errors are finding F1. No older test fails. |
| P2 | Finding F1. `Mutators::CollectionMethod#mutations_for` reads `subject.def_node.body` before it calls `super`. | It raises `NoMethodError` for a macro subject. The prototype guards only `Mutators::Base` and `Mutators::ReturnNil`. So a run with `--operators collection_method,macro_removal` would stop with a backtrace. KTD6 fixes it in one place. |
| P3 | A macro mutant without `--test-command`. The Rails-free fixture `test/fixtures/class_macros.rb` with `class_macros_strong_test.rb`, through `Runner.execute`, with the backend check switched off. | `strategy: "reload"`: 3 of 3 macro mutants `survived`. The same test kills all 3 on `--test-command`. `strategy: "redefine"`: 3 of 3 `error` (`undefined method 'location' for nil`). |
| P4 | Census. `mutineer run app/models --dry-run --operators macro_removal,macro_option_removal` on Fizzy, with the P1 code. | Models: 352 macro calls (182 associations, 82 scopes, 67 callbacks, 21 validations), 237 option mutants and 14 declined. 589 macro mutants, next to 731 mutants of the default operators (81% more). Controllers: 82 calls and 29 options, next to 340 (33% more). 122 of 351 model calls are in a concern's `included` block. Two calls share a name in 1 of 352 cases. 16 names have no symbol argument. Calls that the visitor does not read because they sit in another block or a condition: 0 of 351 in models, 4 of 86 in controllers. Macros that are not on the list: `delegate` 20, `enum` 11, `attribute` 10, `has_one_attached` 5, `normalizes` 4. Most frequent option keys: `dependent` 59, `default` 34, `class_name` 34, `if` 18, `through` 16, `touch` 15. |
| P5 | `--test-command "bin/rails test %{files}"` on the seven sample files, with their 7 paired test files (46 tests), with the P1 code. The copier of #457 was off (finding F2). | 38 macro mutants: 24 killed, 14 survived, 0 `error`, 0 `timeout`, 1 declined. 187 s, 4.9 s for each mutant. |
| P6 | A wider test set for the 14 survivors of P5. Each mutant on disk, then `bin/rails test test/models` (108 files, 685 tests) in a new process. Script: `plans/20-H-truth-probe.rb`. | 2 of 14 are killed: the `dependent: :destroy` option of `Card::Postponable.has_one(:not_now)` and of `Card::Stallable.has_one(:activity_spike)`. A test of another file kills each. 12 survive. So the paired tests alone give 2 false survivors in 38 mutants. Two of the 12 are `class_name:` options that name the class Rails already finds, so they are equivalent. |
| P7 | The daemon with full reload. `origin/main` at `f998b2b3`, plus `plans/20-G-spike.patch`, plus `plans/20-H-spike.patch`, plus `plans/20-H2-spike.patch` (30 changed lines: the check allows `full_reload`, and `DaemonBackend.job_result` sends a macro mutant every test file and skips `JobPlan.load_verdict`). `--daemon --jobs 4 --strategy full_reload --test test/models` on the seven sample files. | The same verdict as P6 for 38 of 38 mutants: 26 killed, 12 survived. 0 `error`, 0 `timeout`, 0 `unplaceable`, 0 `ran_at_load`. The table is `plans/20-H-fizzy-truth.json`. Mutant phase: 294 s. One mutant took 30 s on average and 59 s at most, and a survivor took 55 s. The daemon's default deadline is 60 s (KTD13). |
| P8 | The same run with a cheaper selection: only the test files that ran a line of the mutant's source file. | The P6 verdict for 38 of 38 mutants with this rule too. One mutant took 3.0 s on average and 21 s at most, against 30 s and 59 s. Mutant phase: 32 s, against 294 s. P7 shared the machine with P6, so read the ratio as "several times faster", not as a number. The rule has two failures that these seven files do not show. A source with no line that runs in a test gives `no_coverage` for each of its macro mutants. A killing test that runs no line of the source is not selected, and the mutant then survives falsely with no warning. P10 counts the first failure on the whole app. |
| P10 | The cheaper selection of P8 on all of `app/models` (589 macro mutants), to count how many get `no_coverage`. | 589 mutants in 100 source files: 396 killed, 154 survived, 33 `no_coverage`, 6 `error`, 0 `timeout`, 0 `unplaceable`, 0 `ran_at_load`. Mutant phase: 678 s with 4 workers. The 33 `no_coverage` mutants are in 10 files that have no line that runs in a test, so the cheaper rule leaves 5.6% of the macro mutants with no verdict. The rule of KTD11 gives each of them one. The 6 errors are one case: the removal of `through:` from a `has_many` that also has `source:`. Rails then raises `ArgumentError: Unknown key: :source` when the class loads. KTD7 declines it. Not measured: how many of the 154 survivors a test file outside the selection would kill (limit L9). |
| P9 | Finding F2, an older defect. `--test-command "bin/rails test %{files}"` on Fizzy, default operators. | The clean run fails: `Gem::LoadError: You have already activated uri 1.1.2, but your Gemfile requires uri 1.1.1`. `--test-command "bundle exec rails test %{files}"` fails the same way. `RUBYOPT=-ruri bin/rails test ...` fails the same way with no Mutineer. Cause: `ExternalBackend.spawn_capture` sets `RUBYOPT=-r.../command_redact.rb` (#457), and `lib/mutineer/redaction.rb` starts with `require "uri"`. So Ruby activates a `uri` gem before the app's Bundler setup. It is on `main` since 1.9.0 and no issue tracks it. Limit L6. |

### Requirements

**Mutants**

- R1. `macro_removal` gives one mutant for each listed macro call. It replaces the whole call, with its block, by `nil`.
- R2. `macro_option_removal` gives one mutant for each pair of the call's last keyword argument list. It replaces the pair by `**{}`.
- R3. `macro_option_removal` declines a pair when its removal makes Rails raise while the file loads: the last validator key of `validates`, the one required option of a `validates_*_of` call, and an association option that another option of the call needs, such as `through:` beside `source:` (KTD7). Each decline is counted in `summary.declined_by_operator`.
- R4. A listed macro is a call with no receiver, to a name in KTD3, that is a direct statement of a class body, a module body, or a concern's `included` or `prepended` block.
- R5. Both operators are opt-in. `DEFAULT_NAMES` and `TIER2_NAMES` do not change. `MutatorRegistry.tier` gives 3. The tier-2 hint never names them.

**Identity and counts**

- R6. A macro subject has a name that no method can have: `Card.has_many(:entropies)`, or `Card.before_save()` when the first argument is not a symbol literal.
- R7. A run with a macro operator gives each older mutant the same id, and adds or removes no older mutant.
- R8. `--only`, `# mutineer:disable-line`, `ignore:` and `--since` treat a macro mutant by the rules they use for a method mutant.
- R9. `summary.subjects` and `unmutated_subjects[]` count methods only. A macro call is not a method.
- R10. A def operator never gets a macro subject, and a macro operator never gets a def subject. One place in `JobPlan.collect_jobs` decides.

**Backends, 20-H1**

- R11. A run that selects a macro operator and has no `--test-command` stops before any boot, fork or capture. The CLI exits 2 with one `mutineer:` prefix. `Runner.execute` raises `Mutineer::ConfigError`. A `--dry-run` applies the same check.
- R12. `Subject#unplaceable?` is true for a macro subject under `reload` and `redefine`, so a path that misses R11 cannot load it over a live class.
- R13. On `--test-command`, a macro mutant is `killed` by a test that checks the macro and `survived` when no test of the run checks it. This is the done condition of #397. No new status and no new JSON key. The score formula does not change.
- R14. A test fails when a def operator gives a mutation outside a `def` body. The reload guards (`ReloadGuards::EnumRedeclaration`, `CallbackReskipping`, `RepeatedCallbacks`) depend on that. #397 asks for this test.
- R15. `--list-operators`, `README.md`, the docs pages, `STABILITY.md`, `CHANGELOG.md` and the decisions files describe the operators, the name form and the backend rule.

**Backends, 20-H2**

- R16. A `--daemon --strategy full_reload` run accepts the macro operators. An in-process run, a `redefine` run and a daemon run with `reload` still exit 2. The message names both backends that work.
- R17. A macro mutant runs each test file of the run whose capture worked, except a test file that ran code of the mutant's source through a class from before the reload (the stale-reach map of 20-G). The files that ran a line of the source run first, and the fork stops at the first failing test.
- R18. A macro mutant that passes its tests is `survived`. It is never `ran_at_load`, and it gets no reach probe. With no test file left it is `no_coverage`, or `uncapturable` when a capture failed.
- R19. When a run selects a macro operator, each clean check covers every test file of the run whose capture worked, also on a cache hit. So no test file reaches a mutant fork unchecked.
- R20. The deadline of a macro mutant grows with its tests (KTD13). An explicit `daemon_timeout` stays as written.
- R21. A macro call in code that a reload does not run again (`Subject#not_reloaded`), or in a source that the reloading autoloader does not manage, is `unplaceable` and is counted there.
- R22. A run with macro mutants prints one stderr line. On `--test-command` it gives the count of macro mutants and of test files, and it says that a test file outside the run cannot kill a macro mutant (20-H1). On the daemon, real or dry, the same line also gives the cost (20-H2). It comes from one method.
- R23. Parity. On the fixture app and on the Fizzy table of P7, each daemon verdict equals the fresh-process verdict.

### Acceptance Examples

- AE1. **Covers R1, R13.** `test/fixtures/class_macros.rb` calls `validates :name, presence: true`. With `--operators macro_removal --test-command "ruby %{files}"`, `class_macros_strong_test.rb` kills `Widget.validates(:name)`, and `class_macros_weak_test.rb` lets it survive. The survivor has the operator `macro_removal` and the token `validates :name, presence: true`.
- AE2. **Covers R2, R13.** The same fixture calls `has_many :parts, dependent: :destroy`. `macro_option_removal` gives one mutant with the token `dependent: :destroy` and the replacement `**{}`. The strong test kills it. The weak test lets it survive.
- AE3. **Covers R3.** `validates :name, presence: true` gives no `macro_option_removal` mutant and one decline. `validates :name, presence: true, allow_nil: true` gives one mutant (for `allow_nil:`) and one decline (for `presence:`). `validates_format_of :code, with: /x/, allow_nil: true` gives one mutant (for `allow_nil:`) and one decline (for `with:`).
- AE4. **Covers R11.** `mutineer run class_macros.rb --test class_macros_strong_test.rb --operators macro_removal` exits 2. stderr has `mutineer:` once and names `--test-command`. No `.mutineer` folder is made. `PARALLEL_WORKERS` keeps the caller's value.
- AE5. **Covers R7.** The calculator fixture plus one class-body `validates` gives the same ids for its method mutants with `DEFAULT_NAMES` and with `DEFAULT_NAMES` plus both macro operators.
- AE6. **Covers R10.** `JobPlan.collect_jobs` with every operator of `MutatorRegistry::ALL` on a file with macros and methods raises nothing. Each job of a macro operator has a macro subject, and each job of a def operator has a def subject.
- AE7. **Covers R13 on Rails.** In `test/fixtures/rails_app`, `--test-command "bin/rails test %{files}"` on `app/models/crate.rb`: `crate_strong_test.rb` kills the 3 mutants, and `crate_weak_test.rb` lets the 3 survive, with the same 3 ids.
- AE8. **Covers R16, R23.** On the fixture app, `--daemon --strategy full_reload` with the macro operators gives the verdicts of AE7. `--daemon` with `reload` raises `Mutineer::ConfigError`.
- AE9. **Covers R17.** `crate_weak_test.rb` and `crate_item_cascade_test.rb` are the tests of one daemon run. The cascade test is not paired with `crate.rb` and runs no line of it. The `dependent: :destroy` mutant is `killed`. With the weak test alone, the same id is `survived`. No report field names the killing test without `--matrix`, which the daemon does not support, so the two runs together are the proof.
- AE10. **Covers R19.** A daemon run with a macro operator and two test files, where only one covers a line of the source, runs both files in the combined clean check and prints no "the together check covers only" line.
- AE11. **Covers R18.** A macro mutant that survives on the daemon has the status `survived`, not `ran_at_load`, although its line ran at load.

### Scope Boundaries

**Not built, with the reason:**

- No macro mutants on `reload` or `redefine` (decision D9). Probe P3 shows the verdicts are false.
- No change to `ReloadGuards` or `ConcernBlocks`.
- No mutation of a scope's lambda body or a callback's block body (limit L1).
- No `enum`, `delegate`, `attribute`, `normalizes`, `encrypts`, attachment, `broadcasts` or `rescue_from` macros (limit L2).
- No operator that changes an option value, such as `dependent: :destroy` to `:nullify` (decision D2).
- No change to the default operators, to a status, or to the score formula.
- No new flag and no new `.mutineer.yml` key. The operator names are the switch.
- No change to the Action's inputs. `operators` and `extra-args` already pass the names and `--strategy` through.
- No fix of finding F2 in these pull requests (limit L6, decision D12).

### Changes against the prototype and the earlier plan

| Prototype (#564) or earlier plan | Now | Why |
|---|---|---|
| Base `main`. Merge or rebase. | A new branch from `integration/v2.0`, with the port of P1 as the start. #564 is closed with a link. | Decision D1, and David's handoff note of 2026-11-24. |
| `return [] if subject.def_node.nil?` in `Mutators::Base` and `Mutators::ReturnNil`. | Removed. `JobPlan.collect_jobs` gives each subject only to operators of its kind (KTD6). | Finding F1: a third operator needed the same guard and did not have it. One rule in one place covers each operator, also a later one. Group 20-E2 rewrites `Base#mutations_for`, so fewer lines there also means fewer conflicts. |
| `MutatorRegistry.check_macro_backend!` raises `ArgumentError`. | `Config#check_macro_operators!` raises `Mutineer::ConfigError`. | The library layer uses `ConfigError` for a setting that needs another setting, and 20-G adds `Config#check_full_reload!` beside it. |
| A dry run lists macro mutants on each backend and prints a note. | A dry run applies the check of a real run. | Decision D6. 20-G made the same choice for `full_reload` (its R3). |
| A macro subject has `singleton: false`, and `Subject#qualified_name` has a macro branch. | `singleton: true`. `qualified_name` does not change. | A macro is a call on the class. The existing rule then gives the `.` with no branch. |
| Macro subjects are in the list that `collect_jobs` counts. | They are left out of `subjects` and `unmutated_subjects`. | R9. Those counts are "methods" in each report (#386, #420). They did not exist on 2026-11-10. |
| `Subject` field list of 2026-11-10. | `macro_node` is added to the fields that exist at build time (`in_superclass_block`, `not_reloaded`, `calls_define_callbacks`, `makes_load_time_skip` after #592). | The struct changed. |
| The decline is `decline` with no argument. | With 20-E2 merged: build the mutation, then `decline(mutation)`. | Assumption A2. A declined candidate keeps its occurrence number (#508). |
| Earlier plan, KTD6: remove the pair and its comma. | Keep the prototype's `**{}`. | Decision D7. |
| Earlier plan, KTD6: `message` is a key that is not a validator. | Not in the list. The prototype's list is right: `if`, `unless`, `on`, `allow_blank`, `allow_nil`, `strict`, `except_on`. | Rails reads a top-level `message:` as a validator name. |
| Earlier plan, PR2: a guard test after #391. | Part of U2 (R14). | #391 is merged. |
| Earlier plan, KTD9: on the daemon, choose the tests that cover a `def` of the same class, plus the paired tests. | Each test file of the run (KTD11, decision D10). | P6: a test of another file kills 2 of 38 mutants. P8 measures the cheaper rule. |
| Earlier plan, U1 and U8 spikes. | Done as P5 to P8. | The planner ran them. |
| Docs: "the message names #389". | 20-H1 names #397. 20-H2 names `--strategy full_reload`. | #389 closes with 20-G. |

### Corrections to the issue

- **"Narrow or turn off the two reload guards before macros are mutated."** No guard changes. Under `full_reload` no guard is active (20-G, KTD8). Under `reload` no macro mutant runs (R11, R16). The guards stay correct because def operators edit only `def` bodies, and R14 tests that.
- **"`--test-command` writes the mutated file."** `Runner.run_external` writes it with `FileSwap.with`. `ExternalBackend.run` only runs the command.
- **"Done when ... on the `--test-command` backend."** 20-H1 meets it. The issue stays open for the daemon part (decision D8).
- **Not in the issue:** how a macro mutant gets an id, what the other backends do, how a user opts in, and which tests judge a macro mutant on the daemon. R6 to R12 and R16 to R22 add them.

---

## Planning Contract

### Key Technical Decisions

- KTD1. **Opt in with the operator names.** `--operators ...,macro_removal,macro_option_removal`, or the same names under `operators:` in `.mutineer.yml` or in the Action's `operators` input. Discovery adds macro subjects only when a selected operator is a macro operator. Rejected: a `--macros` flag, a second switch for one concept.
- KTD2. **Tier 3.** `MutatorRegistry::MACRO_NAMES` holds the two names. `MutatorRegistry.macro?(name)` is `MACRO_NAMES.include?(name)`, the one test for a macro operator. It takes a name, as `default?` and `tier` do. A caller that holds a class passes `ALL.key(klass)`. `tier` returns 3 for them. `--list-operators` prints `tier 3  disabled`, and the description names the backends. `CLI.tier2_hint` reads `TIER2_NAMES` only.
- KTD3. **A fixed list of macro names.** In `Project::SubjectVisitor`, as in the patch: `MACRO_CALLS` (`validates`, `validate`, `validates_with`, `validates_associated`, `has_many`, `has_one`, `belongs_to`, `has_and_belongs_to_many`, `scope`, and the four `after_*_commit` names), a name that starts with `validates_` and ends with `_of`, and `before_`, `after_` or `around_` with an event of `MACRO_CALLBACK_EVENTS` (`validation`, `save`, `create`, `update`, `destroy`, `commit`, `rollback`, `initialize`, `find`, `touch`, `action`). These are the four families of the issue title. Rejected: each call with no receiver in a class body, because `include` and `attr_accessor` would become mutants.
- KTD4. **Subject identity.** A macro subject is a `Subject` with `def_node: nil`, the new field `macro_node` (the `Prism::CallNode`), and `singleton: true`. Its `name` is `has_many(:entropies)`, or `before_save()` when the first argument is not a symbol literal. `Subject#macro?` is `!macro_node.nil?`. `Subject#node` is `def_node || macro_node`: use it only where a location is read for each kind of subject. Two calls with one name in one file get the ordinals 0 and 1 from the existing rule of `collect_jobs`, which now reads `subject.node.location`. Rejected: the line number in the name, because a line move would change the id.
- KTD5. **Ids.** `MutantId` does not change. A `macro_removal` id hashes the whole call as its token. A `macro_option_removal` id hashes the pair. Each pair of one call has its own token, so a decline never moves the id of another pair. The rule of #508 therefore has no effect here, and the format change of 20-E2 applies to macro ids as to each other id.
- KTD6. **One dispatch.** In `JobPlan.collect_jobs`, the loop over `operator_classes` skips an operator when `MutatorRegistry.macro?(MutatorRegistry::ALL.key(klass)) != subject.macro?`. With 20-E2, the same skip applies to `operator.candidates`. `collect_jobs` asks `Project.discover` for macro subjects only when one of `operator_classes` is a macro operator by the same test. No operator needs a nil check. A class outside `ALL` counts as a def operator.
- KTD7. **The edits.** `Mutators::MacroBase < Base` makes the macro node the root of the walk. `MacroRemoval#visit_call_node` and `MacroOptionRemoval#visit_call_node` act only on the root (`node.equal?(@body)`), so a call inside a scope lambda is not a second mutant. Both inherit the heredoc rule of `Base` (`drop_dangling_heredocs`), which counts as a decline. `MacroOptionRemoval` reads the last `Prism::KeywordHashNode` of the call. A hash in braces is not a keyword list and gives no mutant. `NON_VALIDATOR_KEYS` is `%i[if unless on allow_blank allow_nil strict except_on]`. A key that is not a symbol literal counts as a validator. Five `validates_*_of` forms also raise at load without their required option (the validation lens ran this on activemodel 7.2.4): `validates_format_of` needs `with:` or `without:`, `validates_inclusion_of` and `validates_exclusion_of` need `in:` or `within:`, `validates_length_of` needs one of `in:`, `within:`, `maximum:`, `minimum:`, `is:`, and `validates_comparison_of` needs one comparison key. `REQUIRED_OPTION_KEYS` maps each name to its keys, and a pair is declined when no key of its list stays. `validates_with` and `validate` have no such option. Associations have the same effect in another form (P10, 6 of 589 mutants): a pair is declined when its removal leaves a key that Rails accepts only beside it. `DEPENDENT_OPTION_KEYS` holds the cases. The validation lens ran these on activerecord 7.2.4: `through:` beside `source:`, `source_type:` or `disable_joins:`, `as:` beside `foreign_type:`, `polymorphic:` beside `foreign_type:`, and `dependent:` beside `ensuring_owner_was:`. Rails raises `ArgumentError: Unknown key` in the class body for each. Without this rule the mutant is `killed` on `--test-command` with lazy loading and `error` on the full-reload daemon, which eager loads. The table comes from a test, not from memory: see `test_no_option_mutant_raises_at_load` in U4.
- KTD8. **The backend rule has one home.** `Config#check_macro_operators!` raises `Mutineer::ConfigError` when `operators` holds a name of `MACRO_NAMES` and the backend cannot place a class-body edit. `CLI.validate!` calls it as its first step, so a dry run gets it. `Runner.execute` calls it after the three lines that set `filter_owned`, `urls_owned` and `previous_parallel_workers`, and before `RailsRunEnv.pin_process!`, so the `ensure` of that method puts `PARALLEL_WORKERS` back. `CLI.run` already turns `ConfigError` into exit 2 with the `mutineer:` prefix. 20-H1 text: `"the operators macro_removal and macro_option_removal need --test-command. They change a class body. --strategy reload loads the file again over the class that exists, so a removed macro stays in effect. --strategy redefine loads one method only, so it cannot load a class-body edit. Use --test-command \"bin/rails test %{files}\" or \"bundle exec rspec %{files}\" (without --rails, --boot or --daemon, and with no rails: or boot: key in .mutineer.yml), or remove both names from <origin>. See docs/rails-setup.md, \"Class-body macros\"."` `<origin>` is `config.origin(:operators)`, as `CLI.validate_matrix!` names a setting: it gives `--operators` or `operators in .mutineer.yml`. The text names no issue number and no backend that does not exist yet. 20-H2 changes the first sentence and the advice (U6). The order of the checks: `check_macro_operators!` stays the first step of `CLI.validate!` in both parts, and 20-G's `check_full_reload!` stays where 20-G put it (after `validate_test_command!`).
- KTD9. **Fail closed in `Subject#unplaceable?`.** Its first line returns true for a macro subject (20-H1). 20-H2 changes that line to: true unless the strategy is `"full_reload"`, and there the existing `not_reloaded == true` rule decides.
- KTD10. **No guard change, and `full_reload` only (20-H2).** Decision D9.
- KTD11. **On the daemon, a macro mutant runs each test file of the run.** A class-body line runs at load. After the reload, the capture clears the coverage from before the test, so no test covers a macro line. Coverage cannot choose. P6 shows that the paired tests are not enough. `JobPlan.macro_selection(subject, abs_tests, coverage_map)` returns `[:run, files]` or `[:verdict, Result]`. The files are `abs_tests`, without `coverage_map.failed_test_files`, without the test files that the stale-reach map of 20-G lists for `subject.file`, in this order: first the files that ran a line of the source file after the reload (the new `CoverageMap#tests_of_source(file)`, the union of `tests_for` over the lines of that file), then the other files, each group in the order of `coverage_map.order_tests` (on the daemon that is paired files first, then by path, because the tool side has no timings there). P8 shows why: the files of the first group gave each of the 26 kills. With no map, or a fallback map, it returns `[:run, abs_tests]`, as `DaemonBackend.job_result` does today. With no file left it returns `Result.uncapturable` when `failed_test_files` is not empty, else `Result.no_coverage`. "The test files of the run" is `config.tests` after `--since` and `since_paired_tests` narrowed it. Without `--test`, `CLI.autopair!` sets it to the tests paired with the sources, which is the set that P6 found too narrow. So the docs and the R22 line tell the user to pass a wide `--test` (U7, U9). On `--test-command`, `since_paired_tests` has no effect (the CLI warns), so that backend keeps the full list. Path forms: `abs_tests` and the returned files are absolute. `failed_test_files`, the stale-reach map, `tests_of_source`, `order_tests` and `timings` use project-relative paths, so `macro_selection` and `macro_timeout` convert with `ProjectPath.relative` before each lookup. Rejected: see decision D10.
- KTD12. **A macro survivor is a survivor.** `DaemonBackend.job_result` does not call `JobPlan.coverage_selection`, `JobPlan.stored_block_candidate?`, `JobPlan.load_verdict` or `JobPlan.stored_block_verdict` for a macro subject, and it sends no reach probe. Each of the first three reads `def_node`. The fork ran the class body with the mutant (20-G, "What a fork guarantees"), and each test file ran, so a pass is a real `survived`.
- KTD13. **Deadline.** For a macro mutant, when `config.daemon_timeout` is nil, the request deadline is the larger of `DaemonBackend::DEFAULT_TIMEOUT` and 3 times the summed capture seconds of its test files. On the base, the tool side of a daemon run has no timings: the coverage reply of `DaemonServer.build_coverage_map` has no such key, and `DaemonBackend.coverage_map_from_client` gives none to `CoverageMap.from_data`. So U7 adds `"timings" => cmap.timings` to the reply, and `coverage_map_from_client` keeps that Hash beside the map and gives it to `JobPlan.macro_timeout(config, files, timings)`. It does not go into `CoverageMap.from_data`: with timings there, `CoverageMap#order_tests` would start to sort by cost on the daemon, and the request of a method mutant would change. The factor 3 is the factor of `--test-command` (`Runner.execute_external`). With an explicit `daemon_timeout`, that value is used. P7: a survivor took 55 s with 108 test files, and the default is 60 s.
- KTD14. **The clean check covers each test file.** `CoverageMap#clean_check_test_paths` is the one method that chooses the files of each clean check (5 callers). A new keyword `check_every_test:` of `CoverageMap.new` makes it return `@test_paths`. `DaemonBackend.boot_config` sends `check_every_test: true` when a selected operator is a macro operator, and `DaemonServer.build_coverage_map` passes it on. The cache key does not change: the map is the same, and the clean checks run on each run (#398). Without this, 53 of 108 test files in P7 ran with a mutant and were never in a combined check.
- KTD15. **Release.** Each part adds opt-in behaviour and changes no default. Each is a minor change by `AGENTS.md`. Both go to `integration/v2.0` with the label `v2.0` (run decision D3 in `DECISIONS.md`: #389 and #397 are built for 2.0 only).

### Decisions for David

The run takes each recommendation. The builder copies the rows of its part into the pull request body. D1 to D13 here are decisions of this plan. A decision of the run is always written as "run decision".

| # | Choice | Recommendation | Why | Other option |
|---|---|---|---|---|
| D1 | Pull request #564 | Replace it. A new branch from `integration/v2.0` starts from `plans/20-H-spike.patch`. The builder comments on #564 with the link to the new pull request and closes it. The branch `feat/397-class-body-macros` stays: an agent does not delete a branch it did not create. | #564 conflicts in 20 files and is 215 commits behind. The port is done and tested (P1). David chose a port on 2026-11-24. | Retarget #564 and merge `integration/v2.0` into it. |
| D2 | Which operators | The two of the prototype: remove a call, remove an option. | They give the missing-macro bugs of the Fizzy report. P5 and P6: 26 of 38 killed, and the 12 survivors are 10 real gaps and 2 equivalents. | Add operators that change an option value. That is more mutants for each call and more equivalents. Limit L4 holds the question. |
| D3 | Which macros | Validations, associations, callbacks and `scope` (KTD3). | The four families of the issue title: 352 calls in Fizzy models. | Add `delegate`, `enum` and the rest now (60 more calls in Fizzy models). Limit L2. |
| D4 | Default or opt-in | Opt-in, tier 3. | 81% more mutants in Fizzy models, and each runs the whole test set. | In the default set of 2.0. |
| D5 | A backend that cannot place a macro mutant | Exit 2 before any work. | P3: `reload` gives false survivors and `redefine` gives errors. A user who asks for macro mutants and gets none of them run has no result. | Run the method mutants and score each macro mutant `unplaceable`, counted. |
| D6 | A dry run on such a backend | The same exit 2. | One rule for both, as 20-G chose for `full_reload`. `--dry-run --test-command "..."` lists the mutants and runs nothing. | List the mutants and print a note (the prototype). |
| D7 | The edit of `macro_option_removal` | Replace the pair by `**{}`. | No comma rule, the mutant stays on the pair's line, and the id token is the pair. Tested in the prototype. | Delete the pair and its comma (the earlier plan). The diff reads better, and each position of the pair needs its own rule. |
| D8 | When #397 closes | 20-H1 says `Refs #397`. 20-H2 says `Closes #397`. | Run decision D3 in `DECISIONS.md` (#397 is built for 2.0 only) puts the daemon part in 2.0. | 20-H1 closes it and a new issue holds the daemon part. If 20-H2 does not ship, the orchestrator does this. |
| D9 | The two reload guards of #391 | No change. Macro mutants run on `full_reload` only. | No guard is active under `full_reload`. Under `reload` a removed macro stays in effect, whatever a guard does (P3). | Narrow the guards and allow macro mutants on `reload`. |
| D10 | Which tests judge a macro mutant on the daemon | Each test file of the run (KTD11). One stderr line says so. | P6 and P7: the fresh-process verdict for 38 of 38. It is right by construction, as `--test-command` is. KTD11 uses the cheaper rule of P8 only for the order, so a kill is fast and only a survivor pays for the whole set. | Only the test files that ran a line of the mutant's source file. P8: the same 38 verdicts, several times faster. It can give a false survivor with no warning, and no run has counted how often (limit L9). |
| D11 | A test that reaches a class from before the reload | Accept limit L8 for the merge into `integration/v2.0`. It needs David's written yes on the 20-H2 pull request before that branch goes to `main`. | It is the macro form of limit L1 of 20-G, which needs the same yes. The clean check of 20-G runs each test after a reload, and P7 found no case in 38 mutants. | Hold 20-H2 until a check can find such a reference. |
| D12 | Finding F2 (`uri`) | The orchestrator files the L6 issue as soon as this plan is read, with the label `v1.11.0`, so the fix can go to `main` first and reach `integration/v2.0` with a sync. 20-H1 does not wait for it. 2.0 must not ship without it: the 20-H1 builder adds that line to the checklist issue #284. | It is an older defect of `--test-command`, for each operator. An agent cannot merge into `main`, so a hard dependency would stop 20-H1 on a merge that only David makes. Until the fix, a Rails app that locks another `uri` has no backend for macro mutants from 20-H1 alone. 20-H2 gives it one. | Make the fix a condition of the 20-H1 build, or fix it in the 20-H1 pull request. |
| D13 | Build models | 20-H1: Opus 5.5, `medium`. 20-H2: Opus 5.5, `medium`, with `high` for U7. | The port and both spikes exist. U7 decides verdicts. | Opus 5.5, `high`, for all of it. |

### Assumptions

- A1. `integration/v2.0` holds `main` up to `f998b2b3` or later when 20-H1 starts. `plans/20-H-spike.patch` applies to `1bec6cdb`. On `f998b2b3` it conflicts in `lib/mutineer/project.rb` (3 places: the third argument of `SubjectVisitor.new` is `unkept_constant_names(...)`, the `initialize` signature, and the `@not_reloaded` line) and in `lib/mutineer/subject.rb` (the field list). Keep the text of the base and add the macro lines.
- A2. If 20-E2 is merged, `Mutators::Base#mutations_for` calls a private `walk` and `decline` takes the mutation. Then `MacroBase` sets `@body` to the macro node in the way `Base` does on that base, and `MacroOptionRemoval` builds the mutation before it declines it. If 20-E2 is not merged, keep the form of the patch.
- A3. If 20-D or 20-E changed `CLI.validate!` or `Runner.execute`, apply KTD8 to the new text.
- A4. For 20-H2: the names of 20-G's "Interface for 20-H2 and 20-F" exist as written there (`Config#full_reload?`, `DaemonClient#unmanaged_sources`, `Subject#unplaceable?("full_reload")`). The reader of the stale-reach map on `CoverageMap` has the name that 20-G gave it. If 20-G shipped without the stale-reach map, R17 drops that part, and the builder says so in the pull request body.
- A5. The fixture app (Rails 7.2) has no `uri` line in its lockfile, so finding F2 does not reach U4. If the Rails test of U4 fails its clean run with `Gem::LoadError`, stop and report: L6 then blocks 20-H1.

### Places that compare reports or expect fixed text

| Place | What it expects | Effect |
|---|---|---|
| `test/docs_contract_test.rb`, `test_operator_pages_name_every_registered_operator` | Each operator name on three pages, and the counts "22 (5 by default, 17 opt-in)", "Twenty-two ways", "Five run by default. Seventeen Tier-2 operators", "22 mutation operators". | U5 changes the test and the pages: total from `ALL.size` (24), opt-in 19, and the macro names in the name list. |
| `test/browser/site.spec.js` | The operator count of the landing page. | U5 updates it. Run the website checks. |
| `test/mutator_registry_test.rb` | The names of each tier. | U2 adds `test_macro_names_are_neither_default_nor_tier2`. |
| `test/cli_test.rb`, `--list-operators` tests | One line for each operator. | Two more lines. |
| `test/integration_test.rb` (exact survivors) and `rake/fizzy_sample.json` | Counts of a default run. | Must not change. `bundle exec rake fizzy:sample` is a required check for both parts. |
| `test/daemon_backend_contract_test.rb` | The payload and the boot config keys. | U7 adds `check_every_test` to the boot config and `timings` to the coverage reply. Update the tests that compare the whole config or the whole reply. |

---

## Part 20-H1: macro mutants on `--test-command`

Commit order: U1, U2, U3, U4, U5. Each commit passes the local gate. Start: `git apply --3way plans/20-H-spike.patch` on the new branch, then change it as each unit says. The patch holds the prototype's code and unit tests. It does not hold the Rails fixture, the docs or the changes of this plan.

### U1. Discover macro subjects (#397)

**Goal:** `Project.discover(paths, only:, macros: true)` returns macro subjects with the names and ordinals of KTD4. The default call does not change.

**Requirements:** R4, R6, R7, R8, R9, R12.

**Files:**

- `lib/mutineer/subject.rb`: the field `macro_node`, `#macro?`, `#node`, the first line of `#unplaceable?` (KTD9), and the struct comment. Remove the macro branch of `qualified_name` that the patch adds.
- `lib/mutineer/project.rb`: as in the patch. `Project.discover` takes `macros: false` and returns `visitor.subjects + visitor.macro_subjects`, after `promote_module_functions!`, `exclude_ambiguous_hook_defs!` and `mark_callback_definers!`, because each of those reads `def_node`. `SubjectVisitor`: `MACRO_CALLS`, `MACRO_CALLBACK_EVENTS`, `MACRO_CALLBACK_PREFIXES`, `attr_reader :macro_subjects`, `record_macro_statements`, `statement_list`, `macro_call?`, `macro_subject`, `macro_subject_name`. Call `record_macro_statements` in `visit_class_node` before `visit(node.body)`, in `visit_module_node`, and for a concern hook block in `visit_call_node`. In `macro_subject`, set `singleton: true`.
- `lib/mutineer/job_plan.rb`, `collect_jobs`: `macros:` from KTD6, `loc = subject.node.location`, and `unless subject.macro? || subjects.key?(key)` so a macro is not in the method counts (R9).
- Tests: `test/project_test.rb`, `test/subject_test.rb`, `test/mutant_id_test.rb` (the tests of the patch, changed for `singleton: true`).

**Test scenarios:**

- `test_discover_finds_no_macro_subjects_by_default`: a model with `validates` and one `def` gives one subject.
- `test_discover_names_macro_subjects`: `Card.has_many(:entropies)` and `Card.before_save()`. `self.table_name = "x"` and `include Foo` give none.
- `test_discover_finds_macros_in_a_concern_included_block`: `Card::Closeable.has_one(:closure)`, with `owner_unknown` true.
- `test_discover_skips_macros_in_methods_singleton_bodies_and_other_blocks`: `validates` in a `def`, in `class << self`, and in a `with_options` block gives no macro subject (limit L3).
- `test_macro_name_table`: one table for `macro_call?`. Rows: each name of `MACRO_CALLS`, `validates_presence_of`, `before_action`, `around_save`, `after_initialize`, and not `validates_foo`, `before_foo`, `skip_before_action`, `enum`, `delegate`, a call with a receiver.
- `test_macro_subject_is_unplaceable_under_reload_and_redefine`. `macro?` is true. Take the `&.` out of `body_loc` and drop the patch test `test_macro_subject_has_no_body_loc`: no caller of `body_loc` gets a macro subject.
- `test_two_identical_macros_get_distinct_ids`: ordinals 0 and 1 through `collect_jobs`.
- `test_existing_ids_do_not_change_with_macro_operators` (AE5).
- `test_macro_subjects_are_not_in_the_method_counts`: `extras[:subjects]` and `extras[:unmutated_subjects]` are the same with and without the macro operators, for a file with macros and methods.

**Verification:** the three test files pass.

### U2. The two operators, the dispatch and the invariant test (#397)

**Goal:** the edits of KTD7, the registry entries of KTD2, the dispatch of KTD6 and the test of R14.

**Requirements:** R1, R2, R3, R5, R10, R14.

**Files:**

- `lib/mutineer/mutators/macro_base.rb`, `macro_removal.rb`, `macro_option_removal.rb` (new, from the patch; A2 for the form). In `MacroBase#mutations_for`, take out `return [] if subject.macro_node.nil?` and the comment sentence about a method subject: the dispatch of KTD6 makes it dead. Add `REQUIRED_OPTION_KEYS` and `DEPENDENT_OPTION_KEYS` (KTD7).
- `lib/mutineer/mutators/base.rb` and `return_nil.rb`: take out the `return [] if subject.def_node.nil?` lines of the patch. Update the class comment of `Base`: it names the def-body rule, the guards that depend on it and `test/mutators/def_body_invariant_test.rb`.
- `lib/mutineer/mutator_registry.rb`: the two requires, the `ALL` entries (after `rescue_body`), `MACRO_NAMES`, `MutatorRegistry.macro?`, `DESCRIPTIONS`, `tier`. Descriptions: `"replace a class-body macro call with nil (needs --test-command; add it to the default names)"` and `"replace one keyword option of a class-body macro call with **{} (needs --test-command; add it to the default names)"`. Do not add `check_macro_backend!` here (U3).
- `lib/mutineer.rb`: the two requires.
- `lib/mutineer/job_plan.rb`, `collect_jobs`: the skip of KTD6, in place of the `SPIKE` line of the patch.
- Tests: `test/mutators/macro_removal_test.rb`, `test/mutators/macro_option_removal_test.rb`, `test/mutators/def_body_invariant_test.rb`, `test/mutator_registry_test.rb`, `test/cli_test.rb`, `test/runner_test.rb`.

**Test scenarios:**

- `test_removes_each_listed_macro`: `validates`, `has_many`, `before_save { }` and `scope :active, -> { }` give four mutants. Each replaces the whole call and its block, and the result parses.
- `test_a_call_inside_a_scope_lambda_is_not_a_second_mutant`.
- `test_replaces_each_keyword_option`: `has_many :parts, dependent: :destroy, inverse_of: :box` gives two mutants, and each result parses and keeps the other pair.
- `test_declines_a_validates_with_no_validator_left` (AE3). The decline is in `extras[:declined]` of `collect_jobs` under `"macro_option_removal"`.
- `test_validator_key_table`: one table for the decline rule. Rows: each key of `NON_VALIDATOR_KEYS`, `presence`, `message`, a string key, `validate :check, on: :create` (no decline), `validates_presence_of :a, message: "x"` (no decline), and one row for each form of `REQUIRED_OPTION_KEYS`, with its required key alone (declined) and with a second key of its list (not declined). One row for each case of `DEPENDENT_OPTION_KEYS` (declined), and `through:` alone (a mutant).
- `test_a_hash_in_braces_gives_no_option_mutant`.
- `test_a_heredoc_in_a_macro_is_declined_not_split`.
- `test_each_operator_gets_only_subjects_of_its_kind` (AE6), in `test/runner_test.rb` beside the other `collect_jobs` tests.
- `test_no_def_operator_mutates_outside_a_def_body` (R14): for each name of `ALL` without `MACRO_NAMES`, each mutation of each def subject of the probe source lies inside a `def` body. The source is the one of the patch, with macros, an `enum`, a constant and one method. Discover with the default arguments, so no macro subject is passed. The failure text names the operator and the three guards.
- `test_macro_names_are_neither_default_nor_tier2`: no overlap, `tier("macro_removal")` is 3, and `ALL.keys` equals the three lists together.
- `test_list_operators_marks_macro_operators` and `test_tier2_hint_never_names_a_macro_operator`.

- Delete two tests of the patch that call an operator with a subject of the other kind: `test_gives_nothing_for_a_def_subject` (`test/mutators/macro_removal_test.rb`) and `test_def_operators_never_edit_a_macro_subject` (`test/mutators/macro_option_removal_test.rb`). AE6 covers R10 at the one dispatch.

**Verification:** `bundle exec rake test`. `test/mutators/` passes after those two tests are gone.

### U3. The backend rule (#397)

**Goal:** R11 and AE4.

**Requirements:** R11, R12.

**Files:**

- `lib/mutineer/config.rb`: `Config#check_macro_operators!` (KTD8). It reads `operators || MutatorRegistry::DEFAULT_NAMES` and `test_command`.
- `lib/mutineer/cli.rb`: `validate!` calls it first. Remove the dry-run note that the patch adds to `CLI.dry_run`.
- `lib/mutineer/runner.rb`: `execute` calls it at the place KTD8 names.
- Tests: `test/config_test.rb`, `test/cli_test.rb`, `test/runner_test.rb`.

**Test scenarios:**

- `test_the_macro_message_names_where_the_operators_came_from`: `operators` from the command line gives `--operators` in the text, and from the file gives `operators in .mutineer.yml`. Both texts name `rails:` and `boot:`.
- `test_check_macro_operators_raises_without_test_command` and `test_check_macro_operators_passes_with_test_command_or_without_macro_names` (the text has no `mutineer:` prefix).
- `test_macro_operator_without_test_command_is_a_usage_error` (AE4): exit 2, the prefix once, `--test-command` in the text, no `.mutineer` folder.
- `test_a_dry_run_applies_the_macro_check`: exit 2 without `--test-command`. With it, the dry run lists `[macro_removal]` lines and exits 0.
- `test_runner_execute_refuses_macro_operators_on_every_backend` (from the patch, with `ConfigError`): `strategy: "reload"`, `strategy: "redefine"` and `daemon: true`. `RailsRunEnv.pin_process!`, `DaemonBackend.execute`, `Isolation.run` and `ConcernBlocks.load_mutant` are stubbed to fail when called. `PARALLEL_WORKERS` keeps the value it had.
- `test_runs_without_macro_operators_are_unchanged`: a default run on a model with macros prints nothing new and exits as before.

**Verification:** the three test files pass.

### U4. End-to-end proof on `--test-command` (#397)

**Goal:** the done condition of #397, Rails-free in the default suite and on Rails in the daemon suite.

**Requirements:** R3, R13, R22, AE1, AE2, AE7.

**Files:**

- `test/fixtures/class_macros.rb`, `class_macros_strong_test.rb`, `class_macros_weak_test.rb`. They are `widget.rb`, `widget_strong_test.rb` and `widget_weak_test.rb` of the patch under a new name, because `test/fixtures/boot/widget*.rb` already exists. The class keeps the name `Widget`. This is the repro fixture of #397.
- `test/runner_external_test.rb`: the two tests of the patch.
- `lib/mutineer/runner.rb`, `execute_external`: one stderr line for a run that has a macro job (R22): `"[mutineer] 3 macro mutants (macro_removal, macro_option_removal): only the 2 test files of the run judge them. A test file that is not in the run cannot kill a macro mutant, so keep --test wide."` A new method builds it, `JobPlan.macro_notice(macro_jobs, test_files, cost: false)`, with the singular forms. U7 calls it with `cost: true` for the daemon text.
- From the prototype branch (`git show d9c5fc6b:<path>`): `test/fixtures/rails_app/app/models/crate.rb`, `app/models/crate_item.rb`, `bin/rails`, the two tables in `db/schema.rb`, `test/models/crate_strong_test.rb`, `test/models/crate_weak_test.rb`, and `test/rails_macro_test_command_test.rb`. Add that test to `DAEMON_TESTS` in `Rakefile`. In it, the refused daemon case expects `Mutineer::ConfigError`.

**Test scenarios:**

- `test_macro_mutants_are_killed_by_a_checking_test`: the 3 Widget mutants are killed. The test asserts each id, subject, operator and token.
- `test_macro_mutants_survive_an_unchecking_test`: the same 3 ids are in `survivors[]`, and the score is 0.0.
- `test_crate_macro_mutants_on_rails` (AE7): 3 killed with the strong test, the same 3 survive with the weak test, and the option mutant's token is `dependent: :destroy`.
- `test_no_option_mutant_raises_at_load` (R3), in `test/rails_macro_test_command_test.rb`, so it has ActiveModel: a table of real validation calls, one for each `validates_*_of` form that ActiveModel defines and three for `validates`. A second table, in the fixture app with ActiveRecord: `has_many :a, through: :b`, `has_many :a, through: :b, source: :c`, `has_one :a, through: :b, source: :c, source_type: "D"`, `belongs_to :a, polymorphic: true, optional: true`, `has_many :a, as: :b, dependent: :destroy`, and one call for each case of `DEPENDENT_OPTION_KEYS`. How the tables load: `rake test:daemon` runs on the root bundle, which has no Rails. So the test starts a probe script, `test/support/macro_option_load_probe.rb` (new), with the bundle of `test/fixtures/rails_app`, as `test/rails_callback_restore_test.rb` starts its script. The probe loads each validation row in a class that includes `ActiveModel::Validations`, and each association row in an abstract subclass of `ActiveRecord::Base`. For each call, each `macro_option_removal` mutant that was not declined is loaded in a new class that includes `ActiveModel::Validations`. The test fails when one raises. Write this test first and take `REQUIRED_OPTION_KEYS` from its result.
- `test_the_macro_notice_prints_once_on_test_command`: both counts, and the form for 1 mutant and for 1 test file. A run with no macro operator prints no such line.
- `test_a_macro_mutant_on_test_command_runs_the_whole_test_list`: with two `--test` files, the command of each macro mutant gets both files.
- `test_since_only_and_disable_line_reach_macro_mutants` (R8): `--only 'Widget.has_many(:parts)'` keeps 2 mutants. A `# mutineer:disable-line macro_removal` comment on the `validates` line moves that mutant to `ignored`. `JobPlan.filter_since` with a changed-lines map that holds only the `has_many` line keeps its 2 mutants. One more case has a `has_many` call over three lines with `dependent: :destroy` on the third: the `macro_removal` mutant has the line of the call, the `macro_option_removal` mutant has the line of the pair, and a marker on the first line hides only the first.

**Verification:** `bundle exec rake test`, `bundle exec rake test:daemon`, and `bundle exec rake fizzy:sample` (the stored counts must match: the sample uses the default operators). Then run the P5 command on the Fizzy clone with no spike switch, and write in the report if the clean run passes or fails with the `Gem::LoadError` of finding F2. A failure does not stop 20-H1 (decision D12). A pass must give the `test_command_paired_tests` verdicts of `plans/20-H-fizzy-truth.json`.

### U5. Docs, contract, CHANGELOG, follow-up issues, and #564 (#397)

**Goal:** R15, and each limit has its issue.

**Files:**

- `README.md`: the operator table and the count row. A part "Class-body macros" with these items, in this order:
  1. What the two operators do, the list of KTD3, and the name form. The name holds the first argument only: `validates :name, :email, presence: true` is `Card.validates(:name)`.
  2. One complete command and one `.mutineer.yml` block. Each has the five default names and the two macro names, because `--operators` replaces the default list.
  3. The backend rule.
  4. Which tests judge a macro mutant: the test files of the run, and no other. Without `--test`, those are the tests paired with the sources, and a test in another file that checks the macro does not run. On one real app that gave 2 false survivors in 38 macro mutants (P6). Pass a wide `--test`, such as `--test test/models`.
  5. The cost, with the numbers of this plan: 589 macro mutants in the models of one real app next to 731 default mutants, about 5 s for each mutant with 7 test files on `--test-command`, which runs one mutant at a time, and the time for a wide set (`--test test/models`), which U4 measures on Fizzy when it runs the P5 command. One sentence: a run with only the two macro operators lists each method under "No mutants", which is true and expected.
  6. "Not mutated": the body of a scope lambda or a callback block (L1), a macro that is not on the list (L2), and a listed macro inside `with_options`, a condition or `class << self` (L3). So an empty result can mean "not found".
  7. `--only` needs quotes around a name with parentheses.
- `docs/index.md`, `docs/index.html`, `docs/llms.txt`: the operator lists and counts.
- `docs/cli.md`: `--operators` names tier 3.
- `docs/rails-setup.md` and `docs/rails.md`, `docs/rails.html`: a part for macro mutants. It says that `--test-command` exits 2 when `.mutineer.yml` sets `rails: true` or `boot:`, that no flag turns `rails` off (limit L5), and gives the command with a second config or with that line taken out. It names limit L6 beside the command, with one plain sentence: when the clean run fails with `Gem::LoadError` for `uri`, no setting of Mutineer avoids it, so wait for the fix of that issue or use the daemon way of 20-H2. If the builder finds a workaround in the U4 run on Fizzy, the docs give it in place of that sentence. The same sentence goes in the pull request body and the CHANGELOG entry.
- `docs/equivalent-skips.md` and `.html`: the decline of R3, and the known equivalent: a `class_name:` that names the class Rails finds without it. Give the marker `# mutineer:disable-line macro_option_removal`, say it hides each option mutant of that line, and say to put it on the line that the report shows for the mutant. Add the case of RK2: a removal that makes the file raise at load scores `killed` on `--test-command` with lazy loading and `error` with eager loading or on the daemon, and an `ignore:` entry with a reason is the way to leave it out.
- `docs/json-schema.md`: the `subject` row gives the macro name form. No key changes, so the schema version stays.
- `STABILITY.md`: a part "Macro subject names": the form, and that two calls with one name in one file get ordinals in source order, so a new call above another changes the later id (limit L7). The id of a `macro_removal` mutant holds the text of the whole call, with its block, so an edit inside a scope lambda or a callback block changes that id. The backend rule: which backends run macro operators is not frozen in 2.0, and more backends can accept them in a minor release.
- `CHANGELOG.md`, under `## [Unreleased]`, `### Added`: one entry that names the operators, the backend rule and the issue numbers of the limits.
- `.expectation-fit/decisions/mutators-and-equivalent-skips.md`: one line for the dispatch (KTD6), one for the decline rule (R3), one for the def-body rule and its test (R14). `.expectation-fit/decisions/reload-and-redefine-strategies.md`: one line "no macro mutant runs on `reload` or `redefine`".
- `test/docs_contract_test.rb`, `test/browser/site.spec.js`: see "Places that compare reports".
- `docs/plans/2026-11-29-397-feat-macro-mutants-plan.md`: a copy of this plan (RULES, rule 14).

**Steps on GitHub:** file each issue of "Limits left open" that has "20-H1" in its row, with the four label kinds. If the L6 issue does not exist yet, file it. Add one comment to #284 (the 2.0 checklist): 2.0 must not ship before the L6 fix is in `integration/v2.0` (decision D12). Put the issue numbers in the docs, the CHANGELOG and the code comments that name a limit. Then comment on #564 with the link to the new pull request and close #564 (decision D1). Do not delete its branch.

**Verification:** `bundle exec rake site:build`, `node --test test/site_test.js`, `npm test --prefix test/browser`, `bundle exec rake test`, `bundle exec rake yard:strict`.

---

## Part 20-H2: macro mutants on the full-reload daemon

Commit order: U6, U7, U8, U9. Start from `origin/integration/v2.0` with 20-G and 20-H1 merged. `plans/20-H2-spike.patch` is the probe code of P7. It is a guide, not the final text: it has `SPIKE` marks and the selection switch `MUTINEER_SPIKE_MACRO_SEL`. Remove both.

### U6. Allow the macro operators on `full_reload` (#397)

**Goal:** R16 and R21.

**Files:**

- `lib/mutineer/config.rb`: `check_macro_operators!` also passes when `full_reload?` is true. New text: `"the operators macro_removal and macro_option_removal need --test-command, or --daemon with --strategy full_reload. They change a class body. --strategy reload loads the file again over the class that exists, so a removed macro stays in effect. --strategy redefine loads one method only, so it cannot load a class-body edit. For the daemon, add --daemon --strategy full_reload on the command line (Minitest only; strategy has no .mutineer.yml key). Or use --test-command \"bin/rails test %{files}\" or \"bundle exec rspec %{files}\" (without --rails, --boot or --daemon, and with no rails: or boot: key in .mutineer.yml). Or remove both names from <origin>. See docs/rails-setup.md, \"Class-body macros\"."` Both checks stay where they are (KTD8). `check_macro_operators!` passes on `full_reload?` alone, so the later check of 20-G gives the 20-G message for `full_reload` with no daemon. Check on the build base that `CLI.validate_daemon!` does not change the strategy before `check_macro_operators!` reads it.
- `lib/mutineer/project.rb`, `macro_subject`: copy the visitor's not-reloaded state into `not_reloaded`, as `visit_def_node` does.
- `lib/mutineer/subject.rb`: the first line of `unplaceable?` becomes `return true if macro? && strategy != "full_reload"` (KTD9).
- `lib/mutineer/mutator_registry.rb`: both descriptions end with `(needs --test-command, or --daemon --strategy full_reload; add it to the default names)`.
- Tests: `test/config_test.rb`, `test/subject_test.rb`, `test/cli_daemon_test.rb`, `test/runner_test.rb`.

**Test scenarios:**

- `test_check_macro_operators_passes_on_the_full_reload_daemon`, and one table for the refused backends: in process with `reload`, `redefine`, `daemon: true` with `reload`, RSpec with the daemon (the 20-G rejection comes first). Each text names `--strategy full_reload` and `--test-command`.
- `test_full_reload_without_the_daemon_and_with_a_macro_operator_gives_the_20_g_message`, and `test_test_command_with_full_reload_and_a_macro_operator_gives_the_20_g_message` (exit 2, the text "--test-command cannot be combined with --strategy full_reload").
- `test_a_macro_subject_is_placeable_under_full_reload_unless_not_reloaded`: three rows (`reload` true, `full_reload` false, `full_reload` with `not_reloaded` true).
- `test_discover_marks_a_macro_in_a_guarded_class_not_reloaded`: `unless defined?(Card)` around `class Card ... validates ... end`.

### U7. Selection, verdict, deadline and clean check (#397)

**Goal:** R17 to R22. Suggested effort: `high`.

**Files:**

- `lib/mutineer/job_plan.rb`: `JobPlan.macro_selection` (KTD11) and `JobPlan.macro_timeout(config, files, timings)` (KTD13). Each has a YARD comment that names #397.
- `lib/mutineer/daemon_backend.rb`:
  - `job_result`: for `subject.macro?`, `sel = JobPlan.macro_selection(...)`. The order of the existing branches stays: an invalid mutant is `skipped`, a `:verdict` is returned, then `unplaceable?` and the unmanaged-source branch of 20-G give `unplaceable`. The request gets `tests: sel[1]` and the deadline of KTD13. No `stored_block_candidate?`, no sentinel, no `load_verdict`, no `stored_block_verdict` (KTD12).
  - `boot_config`: `check_every_test: true` when a selected operator is a macro operator (KTD14).
  - One stderr line for each run that has a macro job (R22), from `JobPlan.macro_notice(macro_jobs, test_files, cost: true)`: `"[mutineer] 38 macro mutants (macro_removal, macro_option_removal): each runs every test file of the run, 108 here, because no line coverage can choose tests for a class body. A survivor takes about as long as the whole test set. A test file that is not in the run cannot kill a macro mutant, so keep --test wide. Use --only or --since to run fewer mutants."` Both numbers are counts of the run. The text has a form for one mutant ("1 macro mutant ...: it runs") and for one test file ("the one test file of the run"). Print it in the place where 20-G prints its once-for-each-run lines, and in `CLI.dry_run` for a daemon dry run, from one method. A dry run does not pair tests, so without `--test` its `config.tests` is empty: the dry-run line then leaves the count out ("each runs every test file of the run").
  - When the run has a macro job, the empty-map branch of `coverage_map_from_client` (20-G, KTD11 part 4) prints this text in place of the 20-G text: `"[mutineer] full_reload: no test ran a line of the sources after the reload, so every method mutant that did not run at load scores no_coverage. Macro mutants still run every test file."` A source with macros only, such as the fixture `crate.rb`, gives such a map. First run the AE9 run on the base with 20-G merged and read stderr, because this rests on the 20-G plan text and not on a run.
- `lib/mutineer/daemon_server.rb`, `build_coverage_map`: pass `check_every_test: @cfg["check_every_test"] == true`, and add `"timings" => cmap.timings` to the reply (KTD13). `DaemonBackend.coverage_map_from_client` reads `data["timings"]` (an empty Hash when the key is missing).
- `lib/mutineer/coverage_map.rb`: the keyword `check_every_test: false`, and `CoverageMap#tests_of_source(file)` (KTD11), which reads the map keys with `key_source`, as `clean_check_test_paths` does. `lib/mutineer/coverage_map/capture_reuse.rb`, `clean_check_test_paths`: `return @test_paths if @check_every_test`.
- Tests: `test/daemon_backend_contract_test.rb` (stubbed client; the `macro_selection` and `macro_timeout` tables go here too, beside the `job_result` tests, because no `test/job_plan_test.rb` exists), `test/coverage_map_test.rb`, `test/cli_test.rb`.
- Before the two-group order of KTD11 goes in: time the Fizzy run of U8 two times, once with `coverage_map.order_tests` alone and once with the two groups. Write both mutant-phase times in the report. Keep `CoverageMap#tests_of_source`, its test and the two groups only when the second run is clearly faster. If not, use `order_tests` alone and say so in the pull request body.

**Test scenarios:**

- `test_macro_selection_is_every_captured_test_file_with_the_covering_files_first`: 4 test files. One is paired and ran a line of the source, one only ran a line of the source, and two did not. The result holds all 4, in that order.
- `test_tests_of_source_is_the_union_over_the_lines_of_one_file`: a map with two sources. A test that ran only the other source is not in the result.
- `test_macro_selection_leaves_out_a_failed_capture_and_a_stale_reach_test`: one table. Rows: a file in `failed_test_files`, a file with stale reach for this source, a file with stale reach for another source (kept), no file left with a failed capture (`uncapturable`), no file left without one (`no_coverage`), no map (`abs_tests`), a fallback map (`abs_tests`).
- `test_a_macro_mutant_request_carries_every_test_and_no_probe`: the payload has no `reach_path`, no `hook_def`, and the `"code"` is the mutated file.
- `test_a_macro_survivor_is_survived_not_ran_at_load` (AE11): a coverage map whose `load_lines` hold the macro line.
- `test_a_macro_mutant_never_calls_the_def_selection`: `JobPlan.coverage_selection`, `stored_block_candidate?` and `load_verdict` are stubbed to fail when called.
- `test_macro_timeout_reads_the_timings_of_the_coverage_reply`: no stubbed map. A reply whose timings sum to 40 s goes through `coverage_map_from_client`, and the request of a macro mutant gets a timeout of 120. Write it first: on the build base it gives 60.
- `test_macro_timeout_table`: rows for timings that sum to 10 s (60), 40 s (120), an explicit `daemon_timeout` of 30 (30), a test file with no timing (it adds 0), and one row where the test files are absolute paths and the timings have project-relative keys (the sum must count them).
- `test_an_unmanaged_source_makes_a_macro_mutant_unplaceable_without_a_request` and `test_a_not_reloaded_macro_is_unplaceable_without_a_request`.
- `test_boot_config_asks_for_every_test_only_with_a_macro_operator`.
- `test_check_every_test_makes_each_clean_check_cover_each_test_file`: with the keyword, `clean_check_test_paths` is `@test_paths`. Without it, it is the covering files. One row for a fresh capture and one for a cache hit (`verify_cached_clean`).
- `test_the_macro_cost_line_prints_once_with_both_counts`, for a real run and for a dry run. Rows: 38 mutants and 108 files, 1 mutant, 1 test file, and a dry run with no `--test` (no count of files, and not "0").
- `test_the_empty_map_line_of_a_macro_run_does_not_say_every_mutant`.
- `test_a_run_without_macro_operators_sends_the_same_payload_and_boot_config_as_before`.

**Verification:** `bundle exec rake test`, and the Minitest 6 run, because the clean check changes.

### U8. Fixtures and daemon tests (#397)

**Goal:** R23 on the fixture app, and AE8 to AE10.

**Files:**

- `test/fixtures/rails_app`: `app/models/concerns/stamped.rb` (a concern whose `included` block calls `before_validation :stamp`), included by `Crate`. `test/models/crate_item_cascade_test.rb`: it creates a crate with an item through `CrateItem`, destroys the crate, and asserts that no item is left. It must run no line of `crate.rb`. Check that with the coverage map in the test of AE9.
- `test/rails_macro_full_reload_test.rb` (new, in `DAEMON_TESTS`).

**Test scenarios:**

- `test_crate_macro_mutants_match_the_fresh_process_by_id` (AE8): one `--test-command` run and one `--daemon --strategy full_reload` run on `app/models/crate.rb` and `app/models/concerns/stamped.rb`, with the strong test and then with the weak test. Each id has the same status in both runs.
- `test_a_test_of_another_file_kills_a_macro_mutant` (AE9): two runs. With the weak test and the cascade test the id is `killed`. With the weak test alone it is `survived`. stderr of the first run does not say "every mutant that did not run at load scores no_coverage".
- `test_a_macro_in_a_concern_hook_block_is_placed`: `Stamped.before_validation(:stamp)` is killed by a test that checks the stamp, on the daemon.
- `test_the_combined_clean_check_covers_each_test_file` (AE10).
- `test_the_daemon_with_reload_refuses_macro_operators` (AE8).

**Verification:** `bundle exec rake test:daemon`. Then the Fizzy parity check: run the P7 command (seven sample files, `--test test/models`, `--daemon --jobs 4 --strategy full_reload`, both macro operators) with the branch, and compare each mutant with `plans/20-H-fizzy-truth.json` by subject, operator, line and token (ids differ after 20-E2). Each verdict must equal `fresh_process_test_models`. Write the result table in the report. A difference with no cause in this plan stops the merge. Then `bundle exec rake fizzy:sample`.

### U9. Docs, CHANGELOG, decisions, follow-up issues (#397)

**Files:** `README.md` and `docs/rails-setup.md` (the daemon way first for a Rails app, as one complete command and one `.mutineer.yml` block with the seven operator names; a sentence that `strategy` has no config key, so each command needs `--strategy full_reload`, and a run from that file without the flag exits 2; the rule that only the test files of the run judge a macro mutant, with the advice to pass a wide `--test`; the cost line and the P7 number of 55 s for a survivor with 108 test files; the limits L8 and L9), `docs/cli.md`, `docs/index.md`, `docs/rails.md`, `docs/rails.html`, `STABILITY.md` (the backend sentence of U5 now names both backends), `CHANGELOG.md`, `.expectation-fit/decisions/coverage-and-test-selection.md` (one line: a macro mutant runs each test file, and the clean check covers each test file then), `.expectation-fit/decisions/reload-and-redefine-strategies.md` (the 20-H1 line now says "on `full_reload` only"). File the issues of "Limits left open" with "20-H2" in their row. The pull request body asks David for the written yes of decision D11.

**Verification:** the website checks, `bundle exec rake test`, `bundle exec rake yard:strict`.

---

## Verification Contract

| Command | Part | Why |
|---|---|---|
| `bundle exec rake test` | both | The zero-dependency suite, with the Rails-free proof. |
| `ruby -Ilib -e 'require "mutineer"'` | both | Load smoke. |
| `bundle exec rake yard:strict` | both | 100% documented: the three new classes, each constant, each new method. |
| `bundle exec rake test:daemon` | both | U4 and U8. It needs the bundle of `test/fixtures/rails_app`. |
| `BUNDLE_GEMFILE=gemfiles/minitest6.gemfile bundle exec rake test` | 20-H2 | The clean check changes. |
| `MUTINEER_REQUIRE_PRISM_ERRORS=1 BUNDLE_GEMFILE=gemfiles/prism2.gemfile bundle exec rake test` | 20-H1 | New Prism node reads in discovery and in the operators. |
| `bundle exec rake site:build`, `node --test test/site_test.js`, `npm test --prefix test/browser` | both | Published docs change. |
| `bundle exec rake fizzy:sample` | both | A default run on a real app gives the stored counts. |
| The Fizzy parity check of U8 | 20-H2 | Each daemon verdict equals the fresh-process verdict of P6. |
| `bundle exec bin/mutineer run lib --dry-run \| tail -1`, before and after | 20-H1 | The same total: a default run does not change. |

## Definition of Done

- Each test named in U1 to U4, and in U6 to U8, exists and passes. Each failed before its unit, except the tests that guard today's behaviour.
- AE1 to AE7 hold after 20-H1. AE8 to AE11 hold after 20-H2.
- A run with no macro operator gives the same mutants, ids, payload, boot config, score and exit code as before. `test/integration_test.rb` passes with no edit, and `rake fizzy:sample` matches.
- No `SPIKE` mark, no `MUTINEER_SPIKE_*` switch and no dead code is in a diff.
- Each limit has its issue, and the docs and code comments cite it.
- Each pull request body has What, Why, How, its rows of "Decisions for David", "Planned by" and "Built by". 20-H1 says `Refs #397`. 20-H2 says `Closes #397` and asks for the yes of D11.
- #564 is closed with a link to the 20-H1 pull request.

## Risks

| # | Risk | Handling |
|---|---|---|
| RK1 | Earlier groups (20-D, 20-E, 20-G) change `collect_jobs`, `Base#mutations_for`, `CLI.validate!`, `Runner.execute` or `job_result`. | A1 to A4. The builder applies the plan to the new text and runs the full gate. |
| RK2 | A removal makes the file raise when it loads, for example a `has_many` that a later `accepts_nested_attributes_for` needs. With lazy loading the tests fail and the mutant is `killed`. With eager loading the suite stops before its summary and the mutant is `error`, which is in `no_verdict`. The full-reload daemon eager loads, so the two backends can differ for such a mutant (`killed` against `error`). | R3 declines the forms that are known. 0 of 38 in P5 and P7. `docs/equivalent-skips.md` says how to ignore such a mutant (U5). Limit L4 measures the share on more code. |
| RK3 | Cost. A macro survivor runs the whole test set. | Opt-in. R22 and the docs say it. P7: 55 s for a survivor with 108 test files. Limit L9. |
| RK4 | The deadline rule of KTD13 is too short for a slow suite or too long for a loop. | An explicit `daemon_timeout` wins. A timeout is counted and is in `no_verdict`, so it is not silent. |
| RK5 | Finding F2 stops `--test-command` on an app that locks another `uri`, which each Rails 8 app can be. The command that the exit-2 text of KTD8 gives then fails its clean run, with a visible `Gem::LoadError`. | Limit L6, decision D12. The docs part of U5 names the failure and the issue beside the command. U4 runs the P5 command on Fizzy with no spike switch and records if it passes on the build base. The fixture app is not affected (A5). |
| RK6 | 20-G changes before it merges. | 20-H2 does not start until 20-G is merged, and A4 names the points it uses. |
| RK7 | A test of the run fails only when it runs with files that the old combined check left out. The run then stops with "the unmutated suite is not green" where it passed before. | That is the correct result with macro operators on: those files now run with a mutant. The message names the files. |

## Open Questions

None blocks a build. Each has a default above.

1. Does David accept limit L8 in writing on the 20-H2 pull request (D11)?
2. Should the two operators be in the default set of a later release (D4)? The default answer is no.

## Limits left open

The builder of the named part files one issue for each row, with a type label, a priority label, a risk label and the version label shown. Search for an existing issue first.

| # | Limit | Issue to file | Part | Labels |
|---|---|---|---|---|
| L1 | The body of a scope's lambda and of a callback's block is not mutated. `macro_removal` covers a missing scope only. | "Mutate the lambda body of a scope and the block of a callback" | 20-H1 | `enhancement`, `priority: low`, `risk: medium`, `backlog` |
| L2 | Macros that are not on the list: `delegate`, `enum`, `attribute`, `normalizes`, `encrypts`, attachments, `broadcasts`, `rescue_from`, `skip_*`. 60 calls in Fizzy models, next to 352 on the list. | "Macro operators: the next set of macros (delegate, enum, attribute, normalizes)" | 20-H1 | `enhancement`, `priority: low`, `risk: medium`, `backlog` |
| L3 | A listed macro in a block that is not a concern hook (`with_options`), in a condition, or in `class << self` is not found. 0 of 351 in Fizzy models, 4 of 86 in controllers. No count in the report says so. | "Macro operators: find a macro call inside with_options, a condition or another block" | 20-H1 | `enhancement`, `priority: low`, `risk: low`, `backlog` |
| L4 | The equivalent share and the load-error share of macro mutants are measured on 38 mutants of one app only: 2 equivalents (`class_name:`), 0 load errors. Value-changing operators wait for this number. | "Macro operators: measure equivalent and load-error mutants on whole apps, and decide on value-changing operators" | 20-H1 | `enhancement`, `priority: low`, `risk: low`, `backlog` |
| L5 | `--test-command` exits 2 when `.mutineer.yml` sets `rails: true` or `boot:`, and no flag turns them off. A Rails app with such a config needs a second config for a `--test-command` run. | "A way to leave rails: true of the config for one --test-command run" | 20-H1 | `enhancement`, `priority: low`, `risk: low`, `backlog` |
| L6 | Finding F2, an older defect on `main` since 1.9.0: the `RUBYOPT` copier of `--test-command` (#457) loads `uri` before the app's Bundler setup. An app whose lockfile has another `uri` version than the one Ruby activates fails its clean run with `Gem::LoadError`. Repro: probe P9. Rails 8 apps lock `uri`. | "--test-command: the output copier activates uri before the app's bundle, and the clean run fails with Gem::LoadError" | The orchestrator, now (D12). Else 20-H1. | `bug`, `priority: high`, `risk: medium`, `v1.11.0` |
| L7 | Two macro calls with one name in one file (`validates :name` twice, or two callbacks with a block) get ordinals in source order. A new call above another changes the later ids. 1 of 352 cases in Fizzy models. `STABILITY.md` says so. | "Macro mutant ids depend on the order of calls that share a name" | 20-H1 | `enhancement`, `priority: low`, `risk: low`, `backlog` |
| L8 | Under `full_reload`, a test that reaches a class only through a reference from before the reload runs the original macros. When the test calls no method that the source defines, the stale-reach map of 20-G does not see it, and the macro mutant can survive falsely with no warning. No case in P7. | "full_reload: a macro mutant is invisible to a test that holds the class from before the reload". Link limit L1 of 20-G. David's written yes on the pull request is needed (D11). | 20-H2 | `bug`, `priority: medium`, `risk: medium`, `v2.0` |
| L9 | On the daemon a macro mutant runs each test file of the run. No cheaper selection exists. P8 has the numbers for one. | "Macro mutants on the daemon: a cheaper test selection that keeps the fresh-process verdict" | 20-H2 | `enhancement`, `priority: medium`, `risk: high`, `backlog` |
| L10 | No macro mutants in process, on `reload`, on `redefine`, or with RSpec on the daemon. | No new issue. The limit L4 issue of 20-G ("full_reload without the daemon, and for RSpec") gets a comment that names the macro operators. | 20-H2 | none |

## Sources

- Issue #397 with its one comment. Issues #389, #479, #508, #286, #457. Pull requests #564 (draft), #391, #592.
- `docs/plans/2026-11-10-397-feat-class-body-macro-mutants-plan.md` (the earlier plan) and `wip/2026-11-24-397-class-body-macros/HANDOFF.md` (David's port decision of 2026-11-24, not in git).
- Run folder: `plans/20-G-plan.md` ("Interface for 20-H2 and 20-F", KTD7, KTD8, KTD11), `plans/20-E-plan.md` (U4, the `decline(mutation)` form), `plans/20-D-plan.md` (R4, P5).
- Code read at `origin/integration/v2.0` `1bec6cdb` and `origin/main` `f998b2b3`: `Subject`, `Project.discover`, `Project::SubjectVisitor`, `Mutators::Base`, `ReturnNil`, `CollectionMethod`, `MutatorRegistry`, `MutantId`, `JobPlan` (`collect_jobs`, `coverage_selection`, `load_verdict`, `scope_since`, `filter_since`), `Runner` (`execute`, `execute_external`, `run_external`), `ExternalBackend` (`child_env`, `spawn_capture`, `command_rubyopt`), `DaemonBackend.job_result`, `CoverageMap` (`order_tests`, `clean_check_test_paths`, `verify_combined_clean`), `ReloadGuards`, `CLI` (`run`, `validate!`, `validate_test_command!`, `list_operators`).
- Files of this plan in the run folder: `plans/20-H-spike.patch` (P1), `plans/20-H2-spike.patch` (P7), `plans/20-H-fizzy-truth.json` (P5 to P7), `plans/20-H-truth-probe.rb` (P6).

## Plan validation

- **`/fit-validate-plan`, round 1** (Expectation Fit 0.9.0, four lenses, 2026-11-29): Revise first. 22 findings: 1 P1, 7 P2, 14 P3. Report: `reports/20-H-fit-validate-plan.md` in the run folder.
- **Applied: 20 in full, 2 in part.** The P1 (the command that the exit-2 text gives fails on an app with finding F2) is applied in part: decision D12 now has its reason, the fix is a ship condition for 2.0, and the docs and U4 name the failure. A hard dependency of 20-H1 on that fix is declined, because only David merges into `main`. Other changes: the decline rule for options that Rails needs at load (R3, KTD7), the rule that only the test files of the run judge a macro mutant in each text that a user reads, both exit-2 texts, the order of the two config checks, `MutatorRegistry.macro?(name)`, the fixture name, the removed guards and their tests, the move of `not_reloaded` to U6, and the path forms of KTD11.
- **Round 2** (experience and predictability lenses on the revised text): Ready to implement. Each of the 12 prior gaps of those two lenses is closed. 9 new findings: 2 P2 and 7 P3. Applied: 8. The two P2: the deadline rule of KTD13 read timings that the tool side of the daemon does not have (U7 now adds them to the coverage reply, with a test that fails on the base), and four more association options raise at load when the option beside them goes (`DEPENDENT_OPTION_KEYS`, with a load probe under the fixture bundle). Declined: 1 P3 (name the backend that the run resolved in the exit-2 text): the text already gives the cause for each strategy.
- **The convention and simplicity lenses did not run again.** No lens read the text after the round 2 fixes.
- **No Codex second opinion.** The planner did not run one for this plan.

## Verdict

- **20-H1: go.** The prototype is ported to the 2.0 branch with no older test failing, the done condition of #397 holds on a Rails-free fixture and on 38 mutants of a real app, and each difference from the prototype has a test in this plan.
- **20-H2: go, after 20-G and 20-H1 are merged.** With the 20-G spike and 30 changed lines, the daemon gave the fresh-process verdict for 38 of 38 macro mutants of Fizzy, and the three hazards the spike showed (the deadline, the clean check, and the test selection) each have a rule and a test.
