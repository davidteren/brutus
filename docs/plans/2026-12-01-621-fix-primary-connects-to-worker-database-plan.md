---
title: A connects_to in the primary class keeps each daemon fork on its worker database - Plan
type: fix
date: 2026-12-01
issues: [621]
pull_requests: []
group: 20-K
artifact_contract: ce-unified-plan/v1
product_contract_source: ce-plan-bootstrap
execution: code
---

# A connects_to in the primary class keeps each daemon fork on its worker database - Plan

Planned by: Fable 5.2, effort high, 2026-12-01
Built by: Opus 5.5, effort medium

Suggested model and effort for the build: Opus 5.5, `medium`. The plan gives the code of the change, the code of each test and the text of each doc line. Four files in the run folder hold what the planner ran: `plans/20-K-trial-lib.patch` (the change), `plans/20-K-trial-unit-tests.patch` (the unit tests), `plans/20-K-probe.patch` (the fixtures and two probe tests) and `plans/20-K-second-class-probe.rb` (probe P10).

**Verdict: go. Build after group 20-C2 (pull request #335) is merged or dropped, and before group 20-D2 (pull request #245) starts.**

## Goal Capsule

- **Group:** 20-K "Lazy `connects_to` in ApplicationRecord" of the mutineer 2.0 run.
- **Issue:** #621. An app whose `ApplicationRecord` calls `connects_to` runs its daemon mutants on the base test database, when that class loads after the fork, or when the mutant is in that file.
- **Objective:** each daemon fork stays on its own worker database when such a `connects_to` runs after the fork was routed. This holds on SQLite, PostgreSQL and MySQL, with one worker and with more.
- **Cause, in one sentence:** the fork connects `ActiveRecord::Base` from a new config hash, and Rails replaces that pool when a later `connects_to` in the primary class resolves to the config object from `config/database.yml`.
- **Fix, in one sentence:** the fork changes the database name of that config object in place and connects from the object, as Rails does for its own parallel tests.
- **Means:** one new pull request with two commits. U1 holds the fix, its tests, its fixtures and its docs. U2 holds the plan copy.
- **Authority:** this plan, then `AGENTS.md`, then the issue text.
- **Depends on 20-C2 (#335):** build after it. 9 of the files of this plan are also in #335 (see "Overlap with pull request #335"). The build of 20-C2 already fixes #621 for a SQLite primary (probe P6). This plan then changes only the PostgreSQL and MySQL route, and adds the tests for all three adapters. If 20-C2 is dropped, this plan also changes the SQLite route (U1, step 5b).
- **Needed before 20-D2 (#245):** yes. #245 makes a parallel daemon run the default for Minitest `--rails`. Its parity check (20-D2 U5) must run on the final routing code. If 20-K merges after 20-D2, run steps 1 to 3 of 20-D2 U5 again on the merged head.
- **Breaking change:** no. No flag, config key, JSON key, exit code rule or Action input changes. See KTD9.
- **Execution profile:** one new pull request, base `integration/v2.0`, branch `fix/621-primary-connects-to-worker-database`. Open it as a draft and mark it ready when the pre-PR gate passes (`RULES.md`, builder rule 7).
- **Labels:** `bug`, `v2.0`, `priority: high`, `risk: medium`. All four exist.
- **Who ships:** the builder opens the pull request. The orchestrator merges it into `integration/v2.0` (squash, title `fix:`). No agent merges into `main`, tags or releases.
- **Size:** small. In `lib/`: about 17 lines of code and 15 comment lines in one method, and one message. About 190 lines of tests and fixtures, and doc lines in 3 files.

---

## Product Contract

### Summary

A daemon fork gets its own copy of the primary database. `RailsWorkerDb.after_fork` connects `ActiveRecord::Base` to that copy. An app with `connects_to` in `ApplicationRecord` undoes that connection when the class body runs in the fork. The class body runs in the fork in two cases: a test loads the class first (eager load is off), or the mutant is in that file and the daemon reloads it. The fork then uses the base test database. This plan makes the route survive that call.

### Problem Frame

What the user sees today on `integration/v2.0` (probes P2 to P4):

| Run | Eager load | Result |
|---|---|---|
| `--rails --daemon --jobs 2`, source `app/models/order.rb` | off | Each mutant scores `error`: "a test used a database that parallel workers share: ActiveRecord::Base (storage/test.sqlite3)". |
| The same, `--jobs 1` | off | 8 killed, with no warning. Each fork used the base file `storage/test.sqlite3`, not the copy `storage/test-0.sqlite3` (probe P4 logged the file). |
| The same, `--jobs 1` and `--jobs 2` | on | 8 killed, on the worker copies. |
| `--jobs 2`, source `app/models/application_record.rb` | on and off | Each mutant scores `error`. Eager load does not help. |
| The same, `--jobs 1` | on and off | 4 killed. One worker runs no check. The probe did not log the database for this row. |

Why it matters:

- Rails 7.1 and later generate `config.eager_load = ENV["CI"].present?`. A developer machine has eager load off, so the lazy case is the normal case there.
- Pull request #245 makes a parallel daemon run the default for Minitest `--rails` in 2.0. This shape is then on the default path, and each mutant of such an app scores `error`.
- With one worker the run gives verdicts, but on the base database. The worker copy is not used, and `schema.rb` is loaded into the copy while the tests read the base file. On a base file with no tables, the clean check fails with "Could not find table" (probe P1).
- A database config with a replica is a common reason for `connects_to` in `ApplicationRecord`: `connects_to database: { writing: :primary, reading: :primary_replica }`.

The cause, in Rails (read in `activerecord` 7.2.3.1, 8.0.5 and 8.1.4.1):

1. `after_fork` calls `ActiveRecord::Base.establish_connection(hash)`. Rails builds a new config object from the hash. The pool of `ActiveRecord::Base` now holds that new object.
2. `connects_to` in the primary abstract class registers its pools under the owner name `ActiveRecord::Base` (`resolve_config_for_connection`). It resolves `:primary` to the config object that `ActiveRecord::Base.configurations` holds. That object still names the base database.
3. `ConnectionHandler#establish_connection` keeps the existing pool only when `existing_pool_config.db_config == db_config`. A config object has no `==` of its own, so this compares the two objects. They differ, so Rails removes the worker pool and connects the base database.

Rails solves the same problem for `parallelize` in `ActiveRecord::TestDatabases.create_and_load_schema`: it changes each config object in place with `db_config._database = ...`. Each later lookup then resolves to the worker database.

### Probes run for this plan

All probes ran on 2026-12-01 in scratch worktrees of `origin/integration/v2.0` at `6ce7a7f0`, with the fixture app `test/fixtures/rails_app` (Rails 7.2.3.1, sqlite3 1.7.3). The worktrees are removed. "Trial" means `plans/20-K-trial-lib.patch` (1 file, 34 lines added, 6 removed). It holds the code of U1, step 5, parts a and b. "Probe fixtures" means `plans/20-K-probe.patch`: an env switch `MUTINEER_CONNECTS_TO` in `application_record.rb` (`writing` or `replica`), a replica config in `database.yml`, four small methods in `ApplicationRecord`, one test file for them, and two probe tests.

- **P1. A base file with no tables.** Fresh checkout, eager load off, `connects_to` on: the run stops in the clean check with `ActiveRecord::StatementInvalid: Could not find table 'orders'`. The fixture's test helper loads `schema.rb` into the worker copy, and the first test then reads the base file.
- **P2. The lazy case (the issue).** Source `app/models/order.rb`, test `order_test.rb`, base file with tables. Eager load off: `--jobs 2` gives 8 `error`, `--jobs 1` gives 8 killed. Eager load on: 8 killed at both. Same numbers for `writing` and `replica`. This matches `reports/20-C1.md`.
- **P3. The mutated file.** Source `app/models/application_record.rb` (4 mutants), test `application_record_test.rb`. `--jobs 2`: 4 `error`, with eager load on and off. `--jobs 1`: 4 killed. A run with 1 mutant uses one worker and runs no check, so a test of this case needs 2 mutants or more.
- **P4. Which database each fork used.** Source `worker_slot.rb`, test `worker_slot_test.rb` with `MUTINEER_SLOT_LOG`, eager load off, `connects_to` on. Without the trial: `--jobs 1` logs `test.sqlite3` 6 times (the base file), and `--jobs 2` gives 6 `error`, all on `test.sqlite3`. With the trial: `--jobs 1` logs `test-0.sqlite3` 6 times, and `--jobs 2` logs `test-0.sqlite3` and `test-1.sqlite3` 3 times each, with 6 survived.
- **P5. The trial.** All 16 cases of P2 and P3 (2 sources, `writing` and `replica`, eager load on and off, 1 and 2 jobs): 0 `error`, 8 killed and 4 killed.
- **P6. The build of 20-C2.** The same 20 cases (P2, P3, P4) on the 20-C2 build commit `da354df0`, with no trial: 0 `error`, and each fork logs its worker file. `route_sqlite_configs` of #335 already changes each SQLite config in place. Its PostgreSQL and MySQL branch still calls `connect`, which connects from a hash.
- **P7. The suites with the trial**, on `6ce7a7f0` with no probe fixtures. The trial and the five unit tests of U1, step 4 (`plans/20-K-trial-unit-tests.patch`). `bundle exec rake test`: 2741 runs, 28762 assertions, 0 failures, 0 errors, 6 skips. `bundle exec rake test:daemon` on SQLite: 96 runs, 388 assertions, 0 failures, 0 errors, 28 skips (the PostgreSQL and MySQL tests). `bundle exec rake yard:strict`: 100% documented. The load smoke passes. No existing test needs a change for the lib change.
- **P8. Rails 8.1.** The fixture app with `rails` 8.1.4.1 and `sqlite3` 2.10.2 (a scratch Gemfile, from installed gems). Without the trial, the lazy case and the mutated file at `--jobs 2`: 8 `error` and 4 `error`. With the trial, the 20 cases of P2 to P4: 0 `error`, and each fork logs its worker file.
- **P9. A URL config.** Rails 7.2.3.1, `DATABASE_URL=sqlite3:storage/test.sqlite3`. The primary's config is then an `ActiveRecord::DatabaseConfigurations::UrlConfig`. With the trial, the lazy case and the mutated file at 1 and 2 jobs: 0 `error`, and the forks log `test-0.sqlite3` and `test-1.sqlite3`.
- **P10. A second class on the primary's config.** `plans/20-K-second-class-probe.rb`, with the trial. One class calls `connects_to database: { writing: :primary }` before the fork, and one calls it in the fork after `after_fork(1, nil, seed: true)`. In the fork, `ActiveRecord::Base` and both classes read `test-1.sqlite3`, `touched_outside_databases` is empty, and the config names `storage/test-1.sqlite3`. In the parent, the config still names `storage/test.sqlite3` after the fork, and `unrouted_pools` lists the first class. Same result on Rails 7.2.3.1 and on Rails 8.1.4.1.
- **P11. Rails 7.0, read only.** The `7-0-stable` branch on GitHub, read on 2026-12-01: `HashConfig#_database=` and `HashConfig#replica?` exist, `remove_connection(name = nil)` takes no argument, and `ConnectionHandler#establish_connection` always removes an existing pool of the same owner. A later `connects_to` then builds a new pool from the same changed object, so it is on the worker database too.

Not run: PostgreSQL and MySQL. No server is installed on this machine. The CI jobs "rails daemon postgres 16" and "rails daemon mysql 8" (mysql2 and trilogy) run `bundle exec rake test:daemon` with `DB` set, so they run the two new daemon tests (assumption A1).

### Requirements

- R1. A daemon fork points the declared config of the primary database at its worker database, in place, and connects `ActiveRecord::Base` from that config object.
- R2. A `connects_to` in the primary class that runs after the route leaves `ActiveRecord::Base` on the worker database. This holds when a test loads the class first, and when a mutant of that file is reloaded.
- R3. R2 holds for a SQLite, a PostgreSQL and a MySQL primary (`mysql2` and `trilogy`), with one worker and with more.
- R4. With one worker, the tests of such an app run on the worker copy (slot 0), not on the base database.
- R5. The daemon process keeps the base name. Only the fork's copy of the config changes.
- R6. The fork changes one config only: the one `ActiveRecord::Base` uses. A replica config, and a second config of the same database, keep the base name (KTD2, KTD7).
- R7. A primary that no test config declares, or a config that is not a `HashConfig`, connects from the hash, as today. A later move still scores `error` in a parallel run (the check of #337).
- R8. The cause line for a moved primary states the cause, names a way out, and names no closed issue.
- R9. `docs/rails-setup.md`, `CHANGELOG.md` and the decisions file say what the code does. No text still says that eager load is the way out for #621.
- R10. No JSON key, flag, config key or exit code rule changes. The score model does not change: no new status, no new exclusion.

### Acceptance Examples

- AE1. Fixture app, `MUTINEER_CONNECTS_TO=writing`, eager load off, source `worker_slot.rb`: `--jobs 2` gives 0 `error` and 0 killed, two worker daemons log one database each, and the two are slot 0 and slot 1. `--jobs 1` logs slot 0 only. (R2, R3, R4, R5)
- AE2. The same with `MUTINEER_CONNECTS_TO=replica` on the SQLite default layout. (R2)
- AE3. Source `application_record.rb`, `MUTINEER_CONNECTS_TO=writing`, `--jobs 2`, eager load on and off: 0 `error`, each mutant killed, and each mutant id has the status of `--jobs 1`. (R2)
- AE4. AE1 and AE3 hold in the CI jobs for PostgreSQL and for MySQL with `mysql2` and `trilogy`. (R3)
- AE5. Unit: after `connect`, the declared config of the primary names the worker database, `remove_connection` ran first, and `establish_connection` got the declared object. A second config and a replica of the same database, and a config of another database, keep their names. (R1, R6)
- AE6. Unit: when the pool holds a copy of the declared config with another name, `connect` finds the declared config by its database. (R1, KTD2)
- AE7. Unit: with no declared config for the primary, or with a config that is not a `HashConfig`, `connect` connects from the hash and changes no config. (R7)
- AE8. Unit: the cause line for a moved primary holds "left its worker database" and "turn on eager load", and no "#621". (R8)

### Scope Boundaries

In scope: the route of the primary in a daemon fork, its tests, the fixture switch, and the doc lines that name #621 or that the change makes false.

Out of scope:

- A replica of the primary on PostgreSQL and MySQL (limit L2).
- A `connects_to` in the primary class that names another database than the one `ActiveRecord::Base` uses when the app has booted (limit L1).
- More than one worker for an app with a second class on the primary's config (limit L3).
- A load of `ApplicationRecord` at daemon boot (D1, the other option).
- The in-process path (`--rails` with no daemon). It has no worker database, so nothing is routed there.
- A backport to 1.x (D9).
- The code of the checks of #337 (`touched_outside_databases`, `unrouted_pools`, `touched_shared_databases`). No line of them changes.

### Corrections to the issue

| Text in #621 | Correction |
|---|---|
| "One option: route `ActiveRecord::Base` to the worker copy again after the tests are loaded and before they run." | That does not cover the lazy case. The class can load when the first test starts: `setup_fixtures` loads the fixtures, and that loads the model classes (probe P4). See D1. |
| "Another: have the first daemon load the primary abstract class at boot." | That does not cover a mutant of that file (the comment on the issue), and the primary class can have another name. See D1. |
| "At `--jobs 1` the one worker also runs on the base database (the split of #617)." | True today. With this plan the one worker runs on its copy (probe P4). #617 stays open for its other cases. |

---

## Planning Contract

### Key Technical Decisions

- KTD1. **`RailsWorkerDb.connect` changes the config object in place, and connects from it.** No new method. `connect(slot)` sets `_database=` on the declared config of the primary database, then connects `ActiveRecord::Base` from that object. A later `connects_to` resolves to the same object, and Rails keeps the pool. On Rails 7.0, Rails makes a new pool there, from the same object, so it is on the worker database too (probe P11). Governs R1, R2.
- KTD2. **Which config: one. Among the test configs that are a `HashConfig`, are not a replica, and have the `database_key` of the primary, take the one with the primary's name, else the first.** Find it by key, not by object. In the first MySQL daemon, `load_mysql_schema` leaves `ActiveRecord::Base` on a config built from a hash: the object differs from the declared one, and its name is always `primary`. Change only that one config (R6). A second config of the same database keeps the base name: a user can list it in `shared_databases`, and a renamed one would make `touched_shared_databases` report the worker's own database as shared (finding 1 of the plan validation). `UrlConfig` is a `HashConfig` (probe P9). The `is_a?` test keeps an app with its own config class on today's path: the base class `DatabaseConfig#_database=` raises `NotImplementedError` in Rails 7.2 and later. Governs R1, R6, R7.
- KTD3. **`remove_connection`, then `establish_connection(target)`.** With the same config object, `establish_connection` alone keeps the old pool (read in Rails 7.2, 8.0 and 8.1). In the SQLite branch that pool holds an open connection to the base file (the `pragma_database_list` query of `after_fork`). Read the primary's name before `remove_connection`: no pool exists between the two calls, and `primary_database_name` then raises `ConnectionNotEstablished`. The first version of the trial had that defect. A unit test pins the order.
- KTD4. **No declared config: connect from the hash, as today.** This is R7. The check of #337 still scores a later move as `error` in a parallel run, so no false verdict comes from it. The case is limit L1.
- KTD5. **The fix goes in `connect`. The SQLite branch of `after_fork` calls `connect` only if #335 is not merged.** After #335, the SQLite branch calls `route_sqlite_configs`, which changes each SQLite config in place and already holds R2 (probe P6). Do not change that branch. Without #335, the SQLite branch builds `config` and calls `ActiveRecord::Base.establish_connection(config)`: replace those with `connect(worker)` (the trial does this).
- KTD6. **`primary_moved?` and the hint stay, with new words and a way out.** After the fix the primary can still leave its worker database: a test calls `establish_connection` on `ActiveRecord::Base`, a mutant changes the name in `connects_to`, or the case of L1. The hint no longer names #621, which is closed by this pull request. It names eager load, which is the way out for the case of L1. The full message is in "Places that expect fixed text".
- KTD7. **A replica config keeps its database.** This plan does not rename it. In a transactional test Rails shares the writing pool with the reading role, so the replica pool is not used (probe P5, `replica`). A replica read outside a transaction still scores `error` in a parallel run on PostgreSQL and MySQL, as `docs/rails-setup.md` says. After #335, a SQLite replica on the primary's file gets the worker file from `route_sqlite_configs`. Limit L2 tracks the difference.
- KTD8. **Each pool that Rails builds from the changed config object follows the worker copy.** That is how the fix works for `ActiveRecord::Base`. It also holds for a second class whose `connects_to` names the same config (probe P10). `unrouted_pools` still lists such a class when the app has booted, so the run still uses one worker. That one worker now reads its copy through both classes. Before, the second class read the base database. The docs say so (U1, step 8). Limit L3 tracks the parallel case.
- KTD9. **Not a breaking change.** The change repairs a route. An app of this shape gets verdicts where it got `error` (since #337, not released) or shared the base database (1.x). One side effect is visible to app code: in a daemon fork, the primary's entry in `ActiveRecord::Base.configurations` names the worker database. `ActiveRecord::Base.connection_db_config` already did. Rails' own `parallelize` does the same. `STABILITY.md` makes no promise about it. The docs get one paragraph (U1, step 8).
- KTD10. **The fixture test `worker_slot_test.rb` must not read the base name from `configurations`.** Its helper `base_database` reads `ActiveRecord::Base.configurations.configs_for(env_name: "test", name: "primary").database`, to take the base database's rows out of the check. After the route that entry names the worker database (KTD9), so the helper returns the worker's own name, and the subtraction does nothing. The test stays green as long as the base database holds no rows of `worker_marks`, so the defect is silent. Read the base name from the environment that `config/database.yml` reads:

  ```ruby
    # The base database, from the environment that config/database.yml reads.
    # In a worker, ActiveRecord::Base.configurations names the worker's copy
    # for the primary (#621), so the name cannot come from there.
    def base_database(conn)
      return Rails.root.join("storage/test.sqlite3").to_s if conn.adapter_name.match?(/sqlite/i)

      ENV.fetch(conn.adapter_name.match?(/postg/i) ? "PGDATABASE" : "MYSQL_DATABASE", "mutineer_rails_test")
    end
  ```

  Only the fixture file changes. `base_database` in `test/daemon_isolation_test.rb` already reads the environment, and it needs no change. After #335 the entry of a SQLite primary is already renamed in a fork, so the fixture change is needed in both build orders.

### Decisions for David

The run takes each recommendation and does not ask. The builder copies this table into the pull request body.

| # | Choice | Recommended | Other option | Why |
|---|---|---|---|---|
| D1 | How to keep the fork on its database | Change the declared config in place (KTD1). | Route again after the tests load, or load `ApplicationRecord` when the daemon boots. | The class can load in the middle of the first test, and a mutant of that file reloads it later. Only the in-place change covers each time the call can run. |
| D2 | The Rails call for the in-place change | `db_config._database=`. Rails marks it `:nodoc:`, and uses it for its own parallel tests in 7.0, 7.2, 8.0 and 8.1. | Build a new `HashConfig` and put it in `ActiveRecord::Base.configurations`. | The other option needs more code and also writes to internal state. The build of #335 (`da354df0`) already uses `_database=`. |
| D3 | A replica config of the primary on PostgreSQL and MySQL | Leave it (KTD7), and file limit L2. | Rename it too, so a replica read uses the worker copy. | The other option changes a rule that #337 documents and tests. It is a new behaviour, not the fix of #621. |
| D4 | Build order | After 20-C2 (#335), before 20-D2 (#245). | Build now, before #335 merges. | #335 changes 9 of the same files and rewrites the SQLite branch of `after_fork`. A build now gives the 20-C2 builder a conflict in routing code. |
| D5 | The label `breaking change` | No (KTD9). | Yes, because `configurations` shows the worker name in a fork. | No public contract changes. Rails' own parallel tests show the same name. |
| D6 | The hint for a moved primary | Keep it, with new words and eager load as the way out (KTD6). | Remove `primary_moved?` and the hint. | The case can still happen (L1, or a test that reconnects the primary). The hint tells the user where to look. |
| D7 | `Closes #621` or `Refs #621` | `Closes #621`. | `Refs #621`, and close it by hand when 2.0 is in `main`. | Both cases of the issue are fixed. L1 to L3 are new issues. GitHub closes #621 only when the commit reaches `main`. |
| D8 | The replica case in the fixture | On the SQLite default layout only. | Add a replica config to the PostgreSQL, MySQL and `MUTINEER_TOPOLOGY` branches of `database.yml`. | The replica pool is Rails code that does not depend on the adapter. The `writing` case runs on each adapter. |
| D9 | 1.x | No backport. | Cherry-pick the change of `connect` to `main` for a 1.x patch release. | In 1.x the daemon is an opt-in flag, and the run's base is `integration/v2.0`. A backport is a release decision for David. |
| D10 | How many configs the fork renames | One: the config `ActiveRecord::Base` uses (KTD2). | Each non-replica config of the primary's database. | A second config of that database can be in `shared_databases`. Renamed, it would make each parallel mutant score `error` with a wrong cause. |
| D11 | A second class on the primary's config (KTD8) | Accept that it follows the worker copy, say it in the docs, and file limit L3. | Keep it on the base database with more code. | It follows from the fix, and it is the safe side: one worker then uses one database. |

### Assumptions

- A1. PostgreSQL and MySQL are proven only in CI. The unit tests and the SQLite probes cover `connect` itself. If a CI job for a server fails in one of the two new daemon tests, read "Risks", row 1.
- A2. 20-C2 is merged, or dropped, when the build starts. The builder reads `after_fork` to see which (U1, step 5).
- A3. Rails 7.0 and 7.1 were not run. Rails 7.0 was read (probe P11). The fixture app needs Rails 7.1 or later, and CI resolves it to 7.2.
- A4. Line numbers are not used. Find each function by name.
- A5. KTD8 was run on SQLite only (probe P10). On PostgreSQL and MySQL it rests on Rails code that does not depend on the adapter: a pool reads `db_config.configuration_hash` when it opens a connection, and Rails discards each pool after a fork. No server test pins it. L3 asks for that test.

### Overlap with pull request #335

Files that both #335 (build commit `da354df0`) and this plan change:

`lib/mutineer/rails_worker_db.rb`, `lib/mutineer/daemon_server.rb`, `test/rails_worker_db_test.rb`, `test/daemon_shared_databases_test.rb`, `test/daemon_isolation_test.rb`, `test/fixtures/rails_app/config/database.yml`, `docs/rails-setup.md`, `CHANGELOG.md`, `.expectation-fit/decisions/daemon-and-worker-databases.md`.

What #335 does that this plan relies on, or must not undo:

- `after_fork`, SQLite branch: `route_sqlite_configs` changes each SQLite file config in place and does not call `establish_connection`. Leave it as it is.
- `after_fork`, PostgreSQL and MySQL branch: `connect(worker)`, `verify_connection!`, `@own_database = ...`, `return`. This plan changes `connect` only.
- `docs/rails-setup.md` keeps the row for #621 with its old text. This plan rewrites that row.

A note for the builder of 20-C2, not work of this plan: `route_sqlite_configs` at `da354df0` calls `config._database = file` with no `is_a?(HashConfig)` test, so an app with its own config class raises `NotImplementedError` there on Rails 7.2 and later. The planner did not run that shape.

### Places that expect fixed text

| Place | Text today | After U1 |
|---|---|---|
| `lib/mutineer/daemon_server.rb`, `check_outside_databases!`: the part of the message that is added when `primary_moved?` is true | ". A connects_to that runs in the fork (a class a test loads, or a mutated file) points ActiveRecord::Base back at the base database, see #621" | ". ActiveRecord::Base left its worker database: a connects_to or an establish_connection that ran in the fork named another database. If a class that a test loads first did this, turn on eager load" |
| The full message in that case | | "a test used a database that parallel workers share: ActiveRecord::Base (storage/other.sqlite3). The result of this mutant is not reliable, so it scores error. Run with --jobs 1. ActiveRecord::Base left its worker database: a connects_to or an establish_connection that ran in the fork named another database. If a class that a test loads first did this, turn on eager load. See https://github.com/davidteren/mutineer/blob/main/docs/rails-setup.md#more-than-one-database" |
| `test/daemon_shared_databases_test.rb`, `test_the_connects_to_hint_names_only_the_primary_class_case` | asserts `"#621"` twice | new name `test_the_moved_primary_hint_names_only_the_primary_class_case`. It asserts "left its worker database" and "turn on eager load" for the primary class, refutes "#621", and refutes "left its worker database" for another class |
| `test/daemon_shared_databases_test.rb`, comment of `FakeWorkerDb.primary_moved?` and of that test | name #621 | name the cause, not the issue |
| `test/rails_worker_db_test.rb`, `test_a_primary_pool_moved_off_the_worker_file_is_an_outside_use` and the comment of `test_a_used_primary_replica_is_outside_but_does_not_move_the_primary` | "(#621)", "no #621 cause" | "the primary class is off its copy", "no moved-primary cause" |
| `lib/mutineer/rails_worker_db.rb`, comment of `primary_moved?` | "a `connects_to` ran in this fork (#621)" | the text of U1, step 6 |
| `docs/rails-setup.md`, the table row that starts with "`connects_to` in `ApplicationRecord`" | "... each mutant scores `error`. Turn on eager load to run in parallel (#621)." | the two rows of U1, step 8 |
| `docs/rails-setup.md`, the sentence "The cause reads `a test used a database that parallel workers share: <class> (<database>)`, and it names `--jobs 1` as the way out." | | one more sentence after it (U1, step 8) |
| `docs/rails-setup.md`, the row "A second class connected to the primary database", and the sentence "such a connection still reads the base test database (#617)" | | one more sentence each (U1, step 8) |
| `CHANGELOG.md`, the entry of #337 under `## [Unreleased]` | "...; a `connects_to` in `ApplicationRecord` that a test loads first points `ActiveRecord::Base` back at the base database, so each parallel mutant scores `error` until eager load is on (#621); ..." | that clause is removed |

---

## Implementation Units

### U1. The fork routes the primary through its declared config (#621)

- **Goal:** R1 to R10.
- **Requirements:** R1 to R10.
- **Dependencies:** 20-C2 merged or dropped.
- **Commit:** `fix: a connects_to in the primary class keeps a daemon fork on its worker database (#621)`.
- **Files:**
  - `lib/mutineer/rails_worker_db.rb`
  - `lib/mutineer/daemon_server.rb`
  - `test/rails_worker_db_test.rb`
  - `test/daemon_shared_databases_test.rb`
  - `test/daemon_isolation_test.rb`
  - `test/fixtures/rails_app/app/models/application_record.rb`
  - `test/fixtures/rails_app/config/database.yml`
  - `test/fixtures/rails_app/test/models/application_record_test.rb` (new)
  - `test/fixtures/rails_app/test/models/worker_slot_test.rb`
  - `docs/rails-setup.md`
  - `CHANGELOG.md`
  - `.expectation-fit/decisions/daemon-and-worker-databases.md`
- **Approach:** write the tests of steps 3 and 4 before the change of step 5, run them, and record the result ("Verification Contract", "Red first").

  1. **File the follow-up issues L1, L2 and L3 first** (see "Limits left open"), with four labels each. Their numbers go into the code comment of step 5, the doc rows of step 8 and the CHANGELOG entry.

  2. **Fixtures.** `plans/20-K-probe.patch` holds each fixture edit as the planner ran it. Apply them by hand on the current files:
     - `app/models/application_record.rb`: after `primary_abstract_class`, add

       ```ruby
         # MUTINEER_CONNECTS_TO gives the primary class a `connects_to`, as an
         # app with a replica has (#621). `writing` names the primary only.
         # `replica` adds a reading role: SQLite default layout only, see
         # config/database.yml.
         case ENV["MUTINEER_CONNECTS_TO"]
         when "writing" then connects_to database: { writing: :primary }
         when "replica" then connects_to database: { writing: :primary, reading: :primary_replica }
         end

         # Four methods to mutate, so that a mutant reloads this file in a fork.
         def self.page_size = 20 + 5
         def self.max_pages = 10 * 4
         def self.min_pages = 3 - 1
         def self.half = 8 / 2
       ```

     - `config/database.yml`: a new branch before the last `<% else %>`, and one sentence for it in the comment at the top of the file:

       ```yaml
       <% elsif ENV["MUTINEER_CONNECTS_TO"] == "replica" %>
       test:
         primary:
           adapter: sqlite3
           database: storage/test.sqlite3
           pool: 5
           timeout: 5000
         primary_replica:
           adapter: sqlite3
           database: storage/test.sqlite3
           pool: 5
           timeout: 5000
           replica: true
       ```

     - New file `test/models/application_record_test.rb`: one test that asserts `Order.count` is 5 (the fixture `orders.yml` has 5 rows), then `25`, `40`, `2` and `4` for the four methods. The query makes the fork use its primary pool. Give the file a comment that names #621.
     - `test/models/worker_slot_test.rb`: the change of KTD10.

  3. **The two daemon tests** in `test/daemon_isolation_test.rb`. Add `MUTINEER_CONNECTS_TO` to `ENV_KEYS`. Add the constants `APP_RECORD` and `APP_RECORD_TEST`. Give `run_app` a keyword `sources: [SLOT]`.

     ```ruby
     # #621: a connects_to in the primary class, first loaded by a test, keeps
     # each fork on its worker database, with one worker and with two.
     def test_a_lazy_connects_to_in_the_primary_class_keeps_each_worker_database
       ENV.delete("MUTINEER_EAGER_LOAD")
       (sqlite_primary? ? %w[writing replica] : %w[writing]).each do |kind|
         ENV["MUTINEER_CONNECTS_TO"] = kind
         serial_logged, serial = with_slot_log { run_app(1) }
         logged, parallel = with_slot_log { run_app(2) }

         assert_equal 0, parallel.errored_count, kind
         assert_equal 0, parallel.killed_count, "#{kind}: a kill means two workers shared a database"
         assert_equal statuses(serial), statuses(parallel), kind
         assert_equal [[worker_databases.first]], by_worker(serial_logged).values, "#{kind}: one worker uses slot 0, not the base database"
         by_daemon = by_worker(logged)
         assert_equal 2, by_daemon.size, "#{kind}: both worker daemons ran mutants"
         assert by_daemon.values.all? { |names| names.size == 1 }, "#{kind}: each worker uses one database: #{by_daemon}"
         assert_equal worker_databases.sort, by_daemon.values.flatten.sort, "#{kind}: the two workers use slot 0 and slot 1"
       end
     end

     # #621: a mutant of the file that holds the connects_to reloads the class
     # body in the fork, after the route. A parallel fork scores error when a
     # used pool is not on its own database, so 0 errors proves the route held.
     def test_a_mutant_of_the_file_with_the_connects_to_gets_a_verdict_in_parallel
       ENV["MUTINEER_CONNECTS_TO"] = "writing"
       [nil, "1"].each do |eager|
         eager ? ENV["MUTINEER_EAGER_LOAD"] = eager : ENV.delete("MUTINEER_EAGER_LOAD")
         serial = run_app(1, sources: [APP_RECORD], tests: [APP_RECORD_TEST])
         parallel = run_app(2, sources: [APP_RECORD], tests: [APP_RECORD_TEST])

         assert_operator parallel.results.size, :>=, 2, "one mutant runs one worker, and one worker runs no check"
         assert_equal 0, parallel.errored_count, "eager load #{eager.inspect}"
         assert_equal parallel.results.size, parallel.killed_count
         assert_equal statuses(serial), statuses(parallel)
       end
     end
     ```

     The `replica` case runs only when `sqlite_primary?` is true and `MUTINEER_TOPOLOGY` is not set (D8). `MUTINEER_TOPOLOGY` is not set in these two tests. The planner ran these cases with the two probe tests of `plans/20-K-probe.patch`. It did not run the two tests in this exact form.

  4. **Unit tests** in `test/rails_worker_db_test.rb`. `plans/20-K-trial-unit-tests.patch` holds them as the planner ran them on `6ce7a7f0`. After #335 the file has changed, so apply the patch by hand.
     - Extend `with_fake_pools`: give the config struct `def _database=(value)` that sets `database`, and define `ActiveRecord::DatabaseConfigurations::HashConfig` as that struct class in the fake module.
     - New helper `connect_worker(db, database, pool_config: nil)`. It defines `remove_connection` and `establish_connection` on the fake `ActiveRecord::Base` and records the calls in order (`:remove`, then the argument). It makes `connection_db_config` raise between the two calls, as Rails does. It stubs `worker_db_config` to return `{ adapter: "sqlite3", database: database }`, calls `db.connect(1)` and returns the calls.
     - `test_connect_changes_the_declared_config_in_place`: the calls are `[:remove, <the declared primary object>]` (use `assert_same` for the object), its `database` is `storage/test-1.sqlite3`, and the `cable` and `queue` configs keep their names.
     - `test_connect_changes_no_other_config_of_the_primary_database`: a declared config `primary_twin` and a declared `primary_replica`, both on `storage/test.sqlite3`. After the call the primary names the worker file, and the twin and the replica name `storage/test.sqlite3`.
     - `test_connect_finds_the_declared_config_by_its_database`: the declared config has the name `main`. The pool holds an undeclared copy with the name `primary` on the same file. `establish_connection` gets the declared object, and that object names the worker file. This is the shape of the first MySQL daemon (KTD2).
     - `test_connect_uses_the_hash_when_no_config_declares_the_primary`: the pool's config is undeclared, on `storage/other.sqlite3`. The calls are `[<the hash>]` only, with no `:remove`, and no declared config changed.
     - `test_connect_uses_the_hash_for_a_config_class_that_is_not_a_hash_config`: the primary's declared config is an object of another struct class. The same asserts as the test before.
     - Change the two "(#621)" texts named in "Places that expect fixed text".

     The planner checked four wrong forms of the change against these tests. Each one fails at least one test: the name read after `remove_connection`, each config of the database renamed, no `is_a?` test, and no `remove_connection`.

  5. **`lib/mutineer/rails_worker_db.rb`.**

     a. `connect(slot)`, with its comment:

     ```ruby
         # Point `ActiveRecord::Base` at one worker database, in a fork. Postgres
         # and MySQL only connect: the slot was copied at {provision}.
         #
         # The test config of the primary's database is changed in place
         # (`_database=`), as Rails does for its own parallel tests, and the pool
         # is built from that object. A `connects_to` in the primary class that
         # runs later in this fork (a class a test loads, or a mutated file)
         # resolves to the same object, so it keeps the worker database (#621).
         # Only the fork's copy of the config changes: the daemon keeps the base name.
         #
         # A primary that no test config declares (an inline hash or URL), or a
         # config class that is not a HashConfig, connects from a new hash.
         # shortcut: a later `connects_to` then leaves the worker database, and the
         # mutant scores `error` in a parallel run, #627.
         #
         # @param slot [Integer] the worker slot index.
         # @return [void]
         def self.connect(slot)
           config = worker_db_config(slot)
           base = database_key(primary_db_config)
           # Read the name here: no pool exists between the two calls at the end.
           name = primary_database_name
           declared = test_configs.select do |c|
             c.is_a?(ActiveRecord::DatabaseConfigurations::HashConfig) && !c.replica? && database_key(c) == base
           end
           target = declared.find { |c| c.name == name } || declared.first
           unless target
             ActiveRecord::Base.establish_connection(config)
             return
           end

           target._database = config.fetch(:database)
           # Remove first: with the same config object, Rails keeps the old pool.
           ActiveRecord::Base.remove_connection
           ActiveRecord::Base.establish_connection(target)
           nil
         end
     ```

     b. **Only if #335 is not in the tree** (the SQLite branch of `after_fork` still has the lines `config = worker_db_config(worker)` and `ActiveRecord::Base.establish_connection(config)`): remove the first line, and replace the second with `connect(worker)`. The `pragma_database_list` query stays before it. If the branch calls `route_sqlite_configs`, change nothing there (KTD5).

  6. **Comments.** `after_fork`: add one sentence, "The route changes the declared config of the primary in place, so a later `connects_to` in the primary class keeps the worker database (#621)." `primary_moved?`: no code change. New first sentence: "True when `ActiveRecord::Base` is no longer on the database {after_fork} routed it to: code in this fork connected it to another database (a test that calls `establish_connection`, or a `connects_to` that names another database, #627)." Keep the last two sentences of that comment.

  7. **`lib/mutineer/daemon_server.rb`, `check_outside_databases!`**: the new hint text of "Places that expect fixed text". The leading ". " and the `if primary` stay. Update the one-line comment above `primary = @worker_db.primary_moved?`. Change the test and the two comments in `test/daemon_shared_databases_test.rb` as that table says.

  8. **Docs.** After #335 some of these lines have more words. Find each one by its first words, and keep what #335 added.
     - `docs/rails-setup.md`: replace the table row that starts with "`connects_to` in `ApplicationRecord`" with these two rows:

       ```markdown
       | `connects_to` in `ApplicationRecord` (the primary class) that names the database `ActiveRecord::Base` already uses (by default the first one under `test:` in `config/database.yml`) | Each worker keeps its own copy, also when a test loads the class first, and for a mutant of that file. |
       | `connects_to` in `ApplicationRecord` that names another database than that one, first loaded in a test of a parallel run | The mutant scores `error`, and the cause says that `ActiveRecord::Base` left its worker database. Turn on eager load (#627). |
       ```

     - `docs/rails-setup.md`: directly after that table, add this paragraph:

       ```markdown
       In a worker, the entry of the primary database in `ActiveRecord::Base.configurations` names the worker's copy, as it does under Rails' own parallel tests.
       A second class that uses the same config with `connects_to` reads the copy too.
       If your code needs the name of the base database, read it from the environment, not from `configurations`.
       A mutant that changes the name in the `connects_to` of `ApplicationRecord` scores `error` in a parallel run. Eager load does not change that.
       An app that registers its own database config class (not a hash or URL config) gets `error` for a `connects_to` in `ApplicationRecord` that runs in a parallel worker (#627).
       ```

     - `docs/rails-setup.md`: in the row "A second class connected to the primary database", add at the end of the second cell: "On PostgreSQL and MySQL a class that uses the primary's config with `connects_to` still gives one worker (#629)."
     - `docs/rails-setup.md`: after the sentence "The cause reads `a test used a database that parallel workers share: <class> (<database>)`, and it names `--jobs 1` as the way out.", add: "When the class is `ActiveRecord::Base`, the cause also says that it left its worker database, and it names eager load."
     - `docs/rails-setup.md`: in the sentence "That covers ... and a replica of the primary read outside a transaction.", add "(#628)" after "a replica of the primary read outside a transaction", when the sentence still has those words after #335.
     - `docs/rails-setup.md`: after the sentence "`ActiveRecord::Base` then uses the worker copy, but such a connection still reads the base test database (#617).", add: "A class that uses the primary's config with `connects_to` reads the worker copy."
     - Search for a copy of the old text: `git grep -n "#621" -- docs README.md STABILITY.md CHANGELOG.md skills action.yml lib test ':!docs/plans'`. On `6ce7a7f0` the hits are the places in "Places that expect fixed text", and no other file.
     - `CHANGELOG.md`, `## [Unreleased]`, under "Fixed":

       ```markdown
       - **A `connects_to` in `ApplicationRecord` no longer moves a `--rails --daemon`
         fork off its worker database (#621).** A fork connected
         `ActiveRecord::Base` to its worker copy from a new config. A `connects_to`
         in the primary class that ran later, because a test loaded the class
         first or the mutant was in that file, then connected the base test
         database again. In 1.x the tests of such an app ran on the base database,
         and parallel workers shared it. Since #337 (also unreleased) each parallel
         mutant scored `error`. A fork now points the primary's own database config
         at the worker copy, as Rails does for its parallel tests, so a later
         `connects_to` keeps the copy.
         In a worker, `ActiveRecord::Base.configurations` now names the copy for
         the primary. Read the name of the base database from the environment.
         Limits: a `connects_to` in `ApplicationRecord` that names another database
         than the one `ActiveRecord::Base` uses when the app has booted still scores
         `error` in a parallel run until eager load is on (#627); a replica of the
         primary read outside a transaction still scores `error` on PostgreSQL and
         MySQL (#628); a second class on the primary's config still gives one
         worker on PostgreSQL and MySQL (#629).
       ```

     - `CHANGELOG.md`, the entry of #337: remove the clause about #621 from its "Limits" sentence (see "Places that expect fixed text").
     - `.expectation-fit/decisions/daemon-and-worker-databases.md`: add one line at the end:

       ```markdown
       - **Route the Primary Through Its Declared Config.** When changing how a daemon fork connects `ActiveRecord::Base` to its worker database (`RailsWorkerDb.connect`, `after_fork`), verify that the fork changes the declared config object in place and connects from that object, never from a new hash: Rails resolves a later `connects_to` in the primary class to the declared object, and a pool on any other object is replaced by the base database (#621).
       ```

     - `STABILITY.md`: no change. It makes no promise that this plan touches.

  9. **Gate.** The "Verification Contract".

- **Test scenarios:** AE1 to AE8. Step 3 covers AE1 to AE4. Step 4 covers AE5 to AE7. Step 7 covers AE8.
- **Verification:** see "Verification Contract".

### U2. The plan copy

- **Goal:** `RULES.md`, builder rule 14.
- **Commit:** `docs: plan for #621 (the primary's declared config follows the worker database)`.
- **Files:** `docs/plans/2026-12-01-621-fix-primary-connects-to-worker-database-plan.md`.
- **Approach:** copy this file. Replace `#627`, `#628` and `#629` with the issue numbers. Keep the line "Planned by" and add "Built by: <model>, effort <effort>" under it.

---

## Verification Contract

Run each check on the head commit, before each push.

| Check | Command | Proves |
|---|---|---|
| Zero-dependency suite | `bundle exec rake test` | AE5 to AE8, and no other unit test moved |
| Load smoke | `ruby -Ilib -e 'require "mutineer"'` | The gem loads |
| Docs coverage | `bundle exec rake yard:strict` | Each method still has its comment |
| Daemon suite, SQLite | `bundle exec rake test:daemon` | AE1 to AE3 on SQLite, and each older daemon test |
| Generated docs | `bundle exec rake docs:check` | The contract copies are not stale |
| Website checks | The commands in `AGENTS.md`, "Website checks" | `docs/rails-setup.md` builds |
| Only planned files | `git diff origin/integration/v2.0...HEAD --stat` | The diff holds only the files this plan names |
| `connect` passes no new hash for a declared primary | `git grep -n "establish_connection(worker_db_config" -- lib` prints nothing | `connect` no longer connects from the hash in one line. The hash route of R7 stays, inside `connect` |
| No stale limit text | `git grep -n "#621" -- docs README.md STABILITY.md CHANGELOG.md skills action.yml lib test ':!docs/plans'` | Each hit states the fix, not a limit |
| CI, PostgreSQL and MySQL | The jobs "rails daemon postgres 16" and "rails daemon mysql 8" (both adapters) are green on the head commit | AE4 |

Red first. State the result of each line in `reports/20-K.md`:

- The first three unit tests of step 4 fail before step 5 (5 runs, 3 failures on `6ce7a7f0`). The two tests of the hash route pass before and after: they pin the route that stays (R7).
- Without #335 in the tree: the two daemon tests of step 3 fail before step 5, with the cause "a test used a database that parallel workers share" (probes P2 to P4).
- With #335 in the tree: the two daemon tests already pass on SQLite before step 5 (probe P6). They are then regression tests for SQLite, and CI is the proof for PostgreSQL and MySQL.

Not needed: the Minitest 6 run and the Prism 2 run. No Minitest integration or parsing code changes.

Score-model check: this plan adds no status, no exclusion and no count. A mutant that scored `error` for this cause now gets `killed` or `survived`.

Then the pre-PR gate of `RULES.md`, builder rule 6: the author self-check skill, `/ce-code-review`, `/fit-review`, and `/cubic-loop` in local mode against `integration/v2.0`.

## Definition of Done

- U1 and U2 are in the pull request, as two commits.
- AE1 to AE8 hold, and each one has its test.
- The pull request body is in What, Why, How form, has "Decisions for David" with D1 to D11, has "Planned by" and "Built by", names L1 to L3 with their numbers, holds `Closes #621`, and ends with the attribution line.
- The pull request has the base `integration/v2.0` and the labels `bug`, `v2.0`, `priority: high`, `risk: medium`.
- L1, L2 and L3 exist with four labels each.
- CI is green on the head commit, with the PostgreSQL job and both MySQL jobs. Each review thread has a reply that starts with `**Claude:**`.
- `reports/20-K.md` in the run folder has the details, and `runs.jsonl` has the builder's line.

## Risks

| Risk | What to do |
|---|---|
| A server job fails in one of the two new daemon tests. The planner could not run PostgreSQL or MySQL. | Read the cause line of the failing mutant. If it is "a test used a database that parallel workers share: ActiveRecord::Base", `target` was nil: compare `database_key(primary_db_config)` with `database_key` of each test config in that job (host, port and socket are compared as text). In the first MySQL daemon the primary's config comes from `@mysql_base_config`. Fix the comparison, not the test. If the build needs more than one push for this, use effort `high`. |
| App or test code reads the base database name from `ActiveRecord::Base.configurations` in a fork. | It now gets the worker name. Rails' own `parallelize` does the same. The docs and the CHANGELOG say it, with the way out (step 8). |
| A later Rails removes `_database=`. | Each fork then raises `NoMethodError` in `after_fork`, so each mutant scores `error` with that cause. It is loud, and no verdict is wrong. Rails uses the method for its own parallel tests, so a removal comes with a replacement. |
| Rails 7.0 was read, not run (probe P11). | The three calls exist there. No CI job runs Rails 7.0 today, for this change or for any other. |
| #335 changes `after_fork` again in review. | Find the two branches by their content (KTD5). The rule is: the SQLite branch of #335 is left as it is, and the change is in `connect`. |
| The fixture methods in `ApplicationRecord` change a count in another test. | No test and no step of the fixture's `bin/dogfood` runs the whole `app/models` folder, or names `application_record.rb` (read on `6ce7a7f0`). Each run names its sources. |
| 20-D1 (#244) and 20-D2 (#245) also change `lib/mutineer/daemon_server.rb`. | This plan changes one message in `check_outside_databases!`. Merges are one at a time, and each builder starts from the new `origin/integration/v2.0`. |

## Open Questions

- Q1. Does David want the fix in a 1.x patch release (D9)? The run does not backport.
- Q2. Should a replica of the primary use the worker copy on PostgreSQL and MySQL (D3, L2)? The run leaves the rule of #337.
- Q3. Should the 20-C2 builder add the `is_a?(HashConfig)` test to `route_sqlite_configs` (see "Overlap with pull request #335")? This plan does not change that method.

## Limits left open

The builder files each issue in U1, step 1.

**L1. A `connects_to` in the primary class that names another database than the one the app booted with still scores `error` in a parallel daemon run.** Labels: `bug`, `priority: low`, `risk: low`, `backlog`.

- **What:** the daemon learns the primary database when the app has booted. With eager load off, `ApplicationRecord` is not loaded then, so the primary is the first test config. If its `connects_to` names another config, the class moves `ActiveRecord::Base` to a database that the worker did not copy. The same happens when the app connected `ActiveRecord::Base` from an inline hash or URL, and when the app's config is not a Rails hash or URL config.
- **Why:** each parallel mutant scores `error`, with the cause "ActiveRecord::Base left its worker database". With one worker the tests run on that other database, with no copy (the case of #617). The user sees the error. Eager load is the way out for a class that a test loads first. It is no way out for an app with its own config class.
- **How:** not chosen. One option: the first daemon loads the primary abstract class before it reads the primary database. Estimate of how often: rare. The app must name a writing database in `ApplicationRecord` that is not its first test config, or register its own config class.

**L2. A replica config of the primary stays on the base database in a PostgreSQL or MySQL worker.** Labels: `enhancement`, `priority: low`, `risk: medium`, `backlog`.

- **What:** a worker changes the database of the primary's config only. A replica config with the same database keeps the base name. After #335, a SQLite worker gives a replica on the primary's file the worker file.
- **Why:** a replica read outside a transaction scores `error` in a parallel run on PostgreSQL and MySQL (the rule of #337, in `docs/rails-setup.md`). On SQLite the same test gets a verdict. In a transactional test Rails shares the writing pool, so most apps do not meet this.
- **How:** in `RailsWorkerDb.connect`, also change a replica config that has the primary's `database_key`. A pool made before the fork is discarded by Rails in the fork and connects again from the changed config. Needs a test on PostgreSQL and MySQL, and new words for the replica rule in the docs.

**L3. A second class on the primary's config still gives one worker on PostgreSQL and MySQL.** Labels: `enhancement`, `priority: low`, `risk: medium`, `backlog`.

- **What:** a second class that calls `connects_to` with the primary's config is in `RailsWorkerDb.unrouted_pools` when the app has booted, so the run uses one worker. Since #621, its pool follows the worker copy in a fork (probe P10 of the plan, on SQLite). After #335, a SQLite primary already runs such an app in parallel.
- **Why:** the app could run in parallel on PostgreSQL and MySQL too, and the warning says that no worker can point the class at its copy, which is no longer true for this shape.
- **How:** in `unrouted_pools`, skip a pool whose config is the declared config that `connect` renames. First pin the behaviour with a test in the PostgreSQL and MySQL CI jobs: no server run has shown it yet.

Already tracked, and not changed by this plan:

- #616: a database reached without Active Record is not seen.
- #617: one worker runs no check.
- #618: a second PostgreSQL or MySQL database forces one worker.
- #619: PostgreSQL with MySQL in one app, and Rails 8, are not run in CI.
- #625: a `--daemon --boot` run without `--rails` routes no database.

## Sources

- Issue #621 with its one comment, read on 2026-12-01. Issues #337, #617 and #245 as it names them.
- `reports/20-C1.md`, `plans/20-C-plan.md` (the contract, KTD4, KTD6, U4), `plans/20-D-plan.md` (20-D2: R1 to R17, U5) and `WORKLIST.md` in the run folder.
- Code read on `origin/integration/v2.0` at `6ce7a7f0`: `lib/mutineer/rails_worker_db.rb` (`after_fork`, `connect`, `worker_db_config`, `routing_config_hash`, `per_worker_config`, `database_key`, `test_configs`, `primary_db_config`, `primary_moved?`, `touched_outside_databases`, `touched_shared_databases`, `unrouted_pools`, `provision_mysql`, `load_mysql_schema`, `prepare_worker!`, `disconnect_app!`), `lib/mutineer/daemon_server.rb` (`boot!`, `setup_worker_db`, `run_mutant`, `apply_payload`, `run_tests`, `check_outside_databases!`, `coverage_after_fork`), `lib/mutineer/reload_guards.rb` (`during_load`), `lib/mutineer/runner.rb` (`reconnect_active_record`), `test/daemon_isolation_test.rb`, `test/rails_worker_db_test.rb` (`with_fake_pools`), `test/daemon_shared_databases_test.rb`, the fixture app, `Rakefile` (`DAEMON_TESTS`) and `.github/workflows/ci.yml`.
- Code read on the 20-C2 build commit `da354df0` (branch `feat/332-suffix-all-sqlite-databases`, local, not pushed): `after_fork`, `connect`, `route_sqlite_configs`, `docs/rails-setup.md`, and the file list of its diff against `6ce7a7f0`.
- Rails source, `activerecord` 7.2.3.1, 8.0.5 and 8.1.4.1 (installed gems): `ConnectionHandler#establish_connection`, `ConnectionHandling#connects_to`, `resolve_config_for_connection` and `remove_connection`, `HashConfig#_database=`, `DatabaseConfig#_database=`, `TestDatabases.create_and_load_schema`, `TestFixtures#setup_fixtures`. Rails `7-0-stable` on GitHub for probe P11.
- Rules: `AGENTS.md`, `.expectation-fit/ways-of-working.yaml` ("Track every limitation", "Cover the siblings", "Assert the mechanism", "Repro becomes fixture", "Estimate exclusion frequency"), `.expectation-fit/decisions/daemon-and-worker-databases.md`.
- Siblings checked ("Cover the siblings"): the coverage fork and the clean check use the same `after_fork`. A reload first loads the original file and then the mutant (`ReloadGuards.during_load`), both after the route. The `redefine` payload does not run the class body again, and the lazy case does not depend on the strategy. The in-process path has no worker database. RSpec is not on the daemon path. `touched_shared_databases` compares database names of shared configs, which this plan does not rename (KTD2).
- Source freshness: every source above is current (read or run on 2026-12-01).

## Second opinion and plan validation

- **Codex:** not run by the planner. `WORKLIST.md` gives the second opinion on each plan to Codex. The orchestrator starts it.
- **`/fit-validate-plan`:** four lenses, on 2026-12-01. Report: `reports/20-K-fit-validate-plan.md` in the run folder. Verdict: "Ready to implement", with no P0 and no P1. It gave 15 findings (5 at P2, 10 at P3). All 15 are applied in this text, two of them in part, each with its reason in the report. The main changes after the validation:
  1. The fork renames one config, not each config of the primary's database (KTD2, D10). A second config in `shared_databases` would have made each parallel mutant score `error`.
  2. The change is in `connect`, with no new method (KTD1).
  3. The hint for a moved primary names eager load, and the plan gives the full message (KTD6).
  4. A second class on the primary's config follows the worker copy. The plan now says so, with probe P10, the doc sentences and limit L3 (KTD8, D11).
  5. Rails 7.0 was read (probe P11).
  6. The unit tests pin the order of the two Rails calls and the lookup by database, and the first daemon test asserts one database for each worker daemon.
  The planner ran the probes, the unit tests and the suites again on the final form of the change. The lenses did not read the final text.

## Verdict

**Go.** Both cases of #621 are reproduced, the cause is one Rails rule (a pool is kept only for the same config object), and a change of one method fixes all 20 probe cases on SQLite. Build after 20-C2 and before 20-D2. PostgreSQL and MySQL are proven in CI only.
