---
title: Database isolation contract for daemon workers, and a copy of every SQLite database per worker - Plan
type: feat
date: 2026-11-29
issues: [337, 332]
pull_requests: [335]
group: 20-C
artifact_contract: ce-unified-plan/v1
product_contract_source: ce-plan-bootstrap
execution: code
---

# Database isolation contract for daemon workers, and a copy of every SQLite database per worker - Plan

Planned by: Fable 5.2, effort high, 2026-11-29

Suggested model and effort for the build: Opus 5.5, `medium`, for U1 to U3. Use Opus 5.5, `high`, for U4, because U4 changes run lock code and routing code.

## Goal Capsule

- **Group:** 20-C "Worker databases" of the mutineer 2.0 run.
- **Issues:** #337 (define and prove database isolation for daemon workers) and #332 (each worker gets a copy of every SQLite test database).
- **Pull requests:** one new pull request for #337, then the existing pull request #335 for #332. #337 goes first, as the issue asks.
- **Objective:** a daemon run with more than one worker never gives a `killed` or `survived` verdict that rests on a database two workers share. The run uses one worker before any mutant runs, or the mutant scores `error`.
- **What 2.0 needs:** the contract, the two checks that hold it, and the proof on SQLite, PostgreSQL and MySQL. This is required, because pull request #245 makes parallel daemon runs the default.
- **What 2.0 gets from #335:** an app whose test databases are all SQLite files runs parallel workers with no `shared_databases` entry. Fizzy, the reference app, has that shape. #335 is kept and cut down to fit the contract (KTD6).
- **PostgreSQL and MySQL:** the contract needs no new copy code there. Each worker copies the primary only. A second database means one worker.
- **Means:** four units. U1 adds the inventory rule and the tripwire. U2 proves the contract in the daemon suite and in the three CI database jobs. U3 brings #335 up to date. U4 makes #335 follow the contract and closes the run lock gap.
- **Authority:** this plan, then `AGENTS.md`, then the issue text. Where this plan differs from #337, #332, the body of #335 or `plans/20-M-merge-order-plan.md`, this plan wins (see "Corrections").
- **Leave a unit out when:** U3 and U4 can be dropped (see "Drop rule for #332"). U1 and U2 always ship.
- **Who ships:** the builder opens the new pull request and updates #335. The orchestrator merges both into `integration/v2.0`. No agent merges into `main`, tags or releases.
- **Size:** U1 is about 70 lines in `lib/`. U2 is tests and fixtures. U3 and U4 bring the 1,338 lines of #335, plus about 45 new lines in `lib/`.

---

## Product Contract

### Summary

Before any mutant runs, the first daemon lists the test databases and the database connections that a worker cannot point at its own copy.
If a worker cannot have its own copy of each of them, the run uses one worker and prints one warning.
In a run with more than one worker, each mutant fork checks which databases its tests used. A use of any database other than the worker's own copy scores `error`.
On a SQLite primary with Rails 7.1 or later, each worker copies every SQLite file database (#335).

### Problem Frame

**What exists on `origin/integration/v2.0` at `1bec6cdb`.** `RailsWorkerDb.after_fork` routes one pool, the pool of `ActiveRecord::Base`, to the worker database. Every other pool keeps its config.

| Step | SQLite file | PostgreSQL | MySQL 8 |
|---|---|---|---|
| Inventory | `RailsWorkerDb.database_names`: the non-replica test configs, hidden ones included, and the primary | same | same |
| Worker count | `DaemonBackend.worker_count_for`: more than one name outside `shared_databases` gives one worker | same | same |
| Run lock | `provision_sqlite`: `flock` on `<base>-mutineer.lock`, exclusive, then shared | `provision_postgres`: advisory lock on the maintenance database | `provision_mysql`: `GET_LOCK` names and a guard name |
| Copy | In the fork, on a slot's first use (`seed_from`, the SQLite backup API) | Before the workers start (`recreate_from_template`) | Before the workers start (`recreate_mysql_database`, `load_mysql_schema`, `copy_mysql_rows`) |
| Schema | `load_schema` over the copy when `schema_current?` is false | Comes with the template | `schema.rb` or `structure.sql`, then the rows |
| Rows written at boot (#222) | Kept: the copy is made after boot | Kept | Kept |
| Route in a fork | `ActiveRecord::Base.establish_connection(worker_db_config(worker))` | `connect(worker)` | `connect(worker)` |
| Route check | `verify_connection!` (`SELECT 1`) | same | same |
| Worker daemon restart | Role `worker`: lock only | same, no new copy | same |
| First daemon did not boot | Role `solo`: `provision(1)` | same | same |
| After `error` or `timeout` | The slot is copied again on the next fork | No new copy | No new copy |
| Cleanup | Worker files and the lock file stay | Worker databases stay | Worker databases stay |
| `shared_databases` | After each mutant of a parallel worker: `touched_shared_databases` | same | same |
| A pool that is not the `ActiveRecord::Base` pool | Not routed, not checked | same | same |
| A connection without Active Record | Not seen | same | same |

**Gap 1: a pool the inventory does not count (probe P1).** A class with an inline `establish_connection` hash is not in `config/database.yml`. The inventory lists one database, so the run starts two workers. Both workers use the same inline database. Result on the fixture app: `--jobs 1` gives 0 killed and 4 survived. `--jobs 2` gives 2 killed and 2 survived, with no warning and no error. This is a silent false kill. The gap exists for every adapter. A second class connected to the primary config, and a replica read outside a transaction, have the same effect: the pool stays on the base database.

**Gap 2: the run lock of #335 (probe P2).** #335 gives each worker a copy of each SQLite file. The run lock covers only the primary file. Two runs with different primary files and one common second file both use `<second>-0.sqlite3`. Neither run stops. Each run gives 1 killed and 3 survived. A run alone gives 0 killed and 4 survived.

**Why this is a 2.0 matter.** Pull request #245 (group 20-D) makes the daemon the default for Minitest `--rails`. Gap 1 then sits on the default path.

**Why #335 is worth keeping.** Fizzy's test environment has two SQLite databases, `primary` and `cable` (`config/database.sqlite.yml`). `rake/fizzy_sample.rb` needs `shared_databases: ["cable"]` to run four workers. A Rails 8 app that declares its Solid Cable, Solid Queue or Solid Cache database in the test environment has the same shape. With #335 such an app runs parallel workers with no setting.

### The contract

Terms. A **declared database** is a non-replica config of the test environment in `config/database.yml`. The **primary** is the config that `ActiveRecord::Base` uses. A **worker copy** is a database that only one worker uses. An **unrouted pool** is a registered pool that no worker can point at its own copy: its class is not `ActiveRecord::Base`, and its database is the primary's database or is no declared database.

| # | Case | Before any mutant | In a fork of a parallel worker | Unit |
|---|---|---|---|---|
| C1 | The primary: SQLite file, PostgreSQL or MySQL 8 | Each worker gets a copy | The fork connects to the copy | exists |
| C2 | A declared SQLite file database, SQLite primary, Rails 7.1 or later | Each worker gets a copy | Each pool is checked on its worker file | U3, U4 |
| C3 | A declared database that is not copied and not in `shared_databases` | One worker, one warning | none | exists |
| C4 | A declared database in `shared_databases` | Parallel | A use scores `error` | exists |
| C5 | An unrouted pool that is registered when the app has booted | One worker, one warning | none | U1 |
| C6 | A pool on any other database than the worker's own, first used in a test | none | A use scores `error` | U1 |
| C7 | The inventory fails | One worker, one warning | none | exists |
| C8 | The primary cannot be copied: another adapter, or SQLite in memory | Another adapter: the daemon does not boot, and no mutant runs. SQLite in memory: the daemon boots and takes no lock, and each mutant fork fails to route (`per_worker_config` raises), so each mutant scores `error`. The docs say `--daemon` does not support it. Read in the code at build time (U1, step 9). | No verdict: the route fails | exists |
| C9 | SQLite primary: a SQLite pool from an inline hash or a `file:` name | The run stops and names the pool | A late pool scores `error`, also with one worker | U3, U4 |
| C10 | One worker | No claim between workers. The primary is still a copy. After U4, on a SQLite primary with Rails 7.1 or later, each declared SQLite file is a copy too (C2). The other databases are the app's own, as under `rails test`. | No check of C4 or C6. The check of C9 still runs. | exists |
| C11 | A database reached without Active Record | Not seen | Not seen | limit F1 |

"Used" (C4, C6) means: the pool is connected when the tests end, or it ran SQL during the tests.
In C6 the cause line names the class and the database, and tells the user to run with `--jobs 1`.
C5 and C6 can give two outcomes for one app. A class that is loaded when the app has booted gives C5. The same class, first loaded by a test, gives C6. A default Rails test environment loads every class at boot only when `CI` is set (D12).

How the six items of #337 map to this plan:

| Item in #337 | Answer |
|---|---|
| 1. Inventory every test config, `database_tasks: false`, URL overrides, custom connection classes, unknown adapters | C3 (hidden configs count today), C5 (URL and hash pools, a second class on the primary), C8 (unknown adapter). Tests in U1. |
| 2. Trace provisioning, locks, routing, schema, boot rows, restart, cleanup, direct connections | The table in "Problem Frame". The builder copies this plan to `docs/plans/`. |
| 3. Tested support for PostgreSQL with SQLite in both orders, PostgreSQL with MySQL, same adapter, three or more, `mysql2`, `trilogy`, Rails versions | U2 runs four layouts in the PostgreSQL job and in both MySQL jobs. PostgreSQL with MySQL in one app is not run (D8, limit F4). |
| 4. Prove isolation or a safe fallback before mutation. A warning cannot justify an unproven parallel score | C3, C5 and C7 fall back before any mutant. C4 and C6 give `error`, never a verdict. |
| 5. Real fixtures: each worker's physical database, no rows of another worker, exact verdicts at `--jobs 1` and `--jobs 2`, failure paths | U2. The failure paths (provision, restart, lock) have tests today in `test/daemon_postgres_test.rb`, `test/daemon_mysql_test.rb` and `test/daemon_worker_db_test.rb`. |
| 6. Publish guidance. Link each accepted limit to an issue | U1 (docs), F1 to F5. |

### Probes run for this plan

All probes ran on 2026-11-29 in a scratch worktree, with the fixture app `test/fixtures/rails_app` (Rails 7.2.4, sqlite3 1.7.3). The worktree is removed. The two lib patches of the trial are in the run folder: `plans/20-C-trial-contract-lib.patch` and `plans/20-C-trial-335-lib-over-contract.patch`. They show the shape. Their message texts are trial texts. Use the texts of this plan. They do not hold the three changes that plan validation added: the `@own_database` record (KTD4), the skip in U4, step 4, and U4, step 7a.

- **P1. Gap 1 is real.** `origin/integration/v2.0` at `1bec6cdb`. An initializer registers `InlineRecord` with `establish_connection(adapter: "sqlite3", database: ".../storage/inline.sqlite3")`. A test with `use_transactional_tests = false` deletes all rows of a table in that database, inserts one row with the name of its own primary file, waits 0.4 seconds, and asserts that the table holds only its own row. The source has four mutants that no test can kill (`n + 0`, `n - 0`, `n * 1`, `n / 1`). `--jobs 1`: 4 mutants, 0 killed, 4 survived, score 0.0. `--jobs 2`: 2 killed, 2 survived, score 50.0, 0 errored, no warning. Forks of both workers wrote to the one file (3 forks on `test-0.sqlite3`, 2 on `test-1.sqlite3`).
- **P2. Gap 2 is real.** #335 merged onto `1bec6cdb` (the merge of P4). `MUTINEER_SECOND_DB=1`, the primary file name taken from an environment variable. Run A uses `alpha.sqlite3`, run B starts 7 seconds later with `beta.sqlite3`. Both use `storage/extra-0.sqlite3`. Both exit 0 with 1 killed and 3 survived (score 25.0). Control with the same primary file: the second run exits 1 with `another Mutineer run is using ...`.
- **P3. A `file:` SQLite name is not probed.** With the fixture's gems, a `file:` name does not open at all, also with plain Active Record (`SQLite3::CantOpenException`). So this plan did not run a `file:` primary. On `1bec6cdb` only the lock code handles such a name (#412).
- **P4. The merge of #335.** On the branch head `a66a4e49`: `git merge -s ours 0dcf04e7`, then `git merge origin/integration/v2.0`. Result: 6 files, 7 hunks, as `plans/20-M-merge-order-plan.md` says. One more defect has no conflict: `sqlite_file_config?` and `sqlite_file` are then defined twice in `lib/mutineer/rails_worker_db.rb`. With the two lib hunks resolved (KTD7), two SQLite databases give 0 killed and 4 survived at `--jobs 1` and at `--jobs 2`. Worker 0 uses `test-0.sqlite3` and `extra-0.sqlite3`. Worker 1 uses `test-1.sqlite3` and `extra-1.sqlite3`.
- **P5. The change of U1 on `1bec6cdb`.**

  | Run | Result |
  |---|---|
  | Inline pool registered at boot, `--jobs 2` | One warning, one worker, 0 killed, 4 survived (equal to `--jobs 1`) |
  | Inline pool first used in a test, `--jobs 2` | 4 errored. The cause line names the pool. |
  | Inline pool first used in a test, `--jobs 1` | 0 killed, 4 survived |
  | `app/models/order.rb`, no inline pool, `--jobs 2` | 8 killed, 0 errored, as before |
  | The same with `MUTINEER_MAINTAIN_SCHEMA=1` | 8 killed, 0 errored |

- **P6. The suites with the change of U1.** `bundle exec rake test:daemon` on SQLite: 86 runs, 319 assertions, 0 failures, 0 errors, 26 skips (the PostgreSQL and MySQL tests), 356 seconds. In the zero-dependency suite, only two tests need a change, both in `test/daemon_shared_databases_test.rb` (U1 names them). `test/rails_worker_db_test.rb` (88 runs) and `test/daemon_backend_contract_test.rb` (63 runs) stay green with no edit. A first try put the new list inside `RailsWorkerDb.database_names`. That broke five tests of `touched_shared_databases`, which calls `database_names`. So the list is added in `DaemonServer#databases` (KTD2).
- **P7. #335 on top of U1, with the changes of U4.** The merge has the same 6 files and 7 hunks. Results:

  | Run | Result |
  |---|---|
  | Two SQLite databases, `--jobs 1` and `--jobs 2` | 0 killed, 4 survived in both. 0 errored. Each worker on its own two files. |
  | A second class with `connects_to database: { writing: :primary }`, `--jobs 2` | Parallel, 0 errored. The second class is on `test-0.sqlite3` in worker 0 and on `test-1.sqlite3` in worker 1. |
  | Inline SQLite pool registered at boot, SQLite primary, `--jobs 2` | The warning of U1, then exit 1 with the message of #335 (`... uses an inline SQLite database ...`) |
  | Two runs, primary files `alpha` and `beta`, one common `extra` file | The second run exits 1: `another Mutineer run is using .../storage/extra.sqlite3`. The first run gives 0 killed, 4 survived. |
  | A later parallel run alone | 0 killed, 4 survived. Each worker daemon takes the shared lock of both files. |

- **P8. How often real apps hit C5 and C6.** Fizzy at the pinned sample commit: no `establish_connection` call in `app/`, `lib/` or `config/`. Its replica helper connects a replica only when a `replica` config exists, and the test environment has none. The fixture app: none. So the count is 0 of the 2 apps at hand. Estimate: rare. An app needs a class that connects with a hash or a URL, or a second class on the primary, or a replica read outside a transaction.

### Requirements

**Inventory and one-worker rule (U1)**

- R1. The database report of the first daemon has a key `unrouted`: one label, `<class> (<database>)`, for each unrouted pool.
- R2. `DaemonBackend.worker_count_for` returns 1 when `unrouted` is not empty. It warns once when more than one worker was asked for. It prints nothing when one worker was asked for.
- R3. The rule order in `worker_count_for` is: a listed primary (stop), a failed lookup, unrouted pools, unknown shared names, uncopied databases.
- R4. A report with no `unrouted` key counts as an empty list.
- R5. A failure while the daemon lists the unrouted pools gives the `error` report, so the run uses one worker.

**Tripwire (U1)**

- R6. `DaemonBackend.boot_config` sends `parallel: true` to each daemon of a run with more than one worker, and `parallel: false` to every other daemon.
- R7. In a mutant fork of a parallel worker, after the tests and after the `shared_databases` check, the mutant scores `error` when a used pool is on another database than the one `after_fork` routed that fork to.
- R8. The cause of that `error` reaches the JSON report (`no_verdict[].details`) as the cause of every `error` does today (#388). It also prints on stderr as a `[daemon-child]` line, once for each mutant (probe P5).
- R9. A parallel fork turns off the pending-migration check and records SQL for each pool in every parallel run, not only with `shared_databases`.
- R10. One worker runs neither check. The coverage forks and the clean check run neither check.
- R11. For an app whose only pools are those of `ActiveRecord::Base`, every mutant id has the same status as before, at `--jobs 1` and at `--jobs N`.
- R12. No new status. `error` stays out of the score and in `no_verdict`. The exact-survivor oracle does not move.

**Proof (U2)**

- R13. A daemon test shows, on each of SQLite, PostgreSQL and MySQL: at `--jobs 2` each worker uses its own database with the expected name, no fork sees a row of another worker, and the status of each mutant id equals `--jobs 1`.
- R14. Daemon tests show C5 and C6 with a real inline pool: the fallback with one warning, and `error` for each mutant with the cause.
- R15. In the PostgreSQL job and in both MySQL jobs, four layouts run: SQLite primary with a server database, server primary with a SQLite database, two databases on the server, and server primary with two SQLite databases. Each gives one worker and one warning. With the other databases in `shared_databases`, each runs two workers. In both cases the status of each mutant id equals `--jobs 1`.
- R16. No test in U2 is marked skip to get a green run. A test that cannot run without a server skips only when `DB` is not that server.

**#335 (U3, U4)**

- R17. After the merge, `RailsWorkerDb.provision` checks the SQLite pools and takes the run lock, on a SQLite primary. On PostgreSQL and MySQL it does what it does on `integration/v2.0`.
- R18. On a PostgreSQL or MySQL primary, #335 checks no SQLite pool. C5 and C6 cover those apps.
- R19. On a SQLite primary with Rails 7.1 or later, a pool whose config is a declared SQLite file config is not an unrouted pool, and a pool on a worker file is not a use of another database.
- R20. On a SQLite primary with Rails 7.1 or later, the run lock covers every declared SQLite file database, also one in `shared_databases` (F5). A second run that names one of those files stops with `another Mutineer run is using <file>`.
- R21. `shared_databases` and its check stay as 1.8.0 shipped them. The lock rules of #404, #461 and #555, the roles `prepare`, `worker` and `solo`, and the cause line of an errored mutant stay as they are on `integration/v2.0`.
- R22. Each limit names its issue in the code, the docs and the CHANGELOG. Each contract copy changes in the commit that makes it false.

### Acceptance Examples

Each example is a run of the fixture app. The numbers come from the probes.

- AE1. **Covers R1, R2, R14.** Inline pool registered at boot, `--jobs 2`, no SQLite copy code of #335. Then stderr has the warning once, `storage/test-1.sqlite3` is not created, and each mutant id has the status of the `--jobs 1` run.
- AE2. **Covers R7, R8, R14.** Inline pool first used in a test, `--jobs 2`. Then every mutant is `error`, and each `details` text contains `InlineRecord` and `--jobs 1`. With `--jobs 1`, no mutant is `error`. This holds before U4 on every adapter, and after U4 on a PostgreSQL or MySQL primary (C9). With `MUTINEER_EAGER_LOAD=1` the class is loaded at boot, and the run gives the result of AE1 (D12).
- AE3. **Covers R11.** `app/models/order.rb` with `test/models/order_test.rb`, `--jobs 2`. Then 8 killed, 0 errored. The same with `MUTINEER_MAINTAIN_SCHEMA=1`.
- AE4. **Covers R13.** The worker slot fixture of U2, `--jobs 2`. Then the log holds two database names, each is the name `RailsWorkerDb` gives slot 0 and slot 1, and each mutant id has the status of the `--jobs 1` run.
- AE5. **Covers R15.** `DB=postgres`, layout `server+sqlite`, `--jobs 2`. Then stderr has `Mutineer runs one worker` once, and the log holds one database name. The test pins only that part of the sentence, because #335 changes the rest. With `shared_databases: [extra]` the log holds two names and no mutant is `error`.
- AE6. **Covers R19.** After U4: two SQLite databases, `--jobs 2`. Then 0 errored, no one-worker warning, and worker 1 uses `test-1.sqlite3` and `extra-1.sqlite3`.
- AE7. **Covers R20.** After U4: a holder process has the lock file `storage/extra.sqlite3-mutineer.lock`. A run with `MUTINEER_SECOND_DB=1` exits 1, and its output contains `another Mutineer run is using` and `storage/extra.sqlite3`.
- AE8. **Covers R17, C9.** After U4: an inline SQLite pool registered at boot on a SQLite primary. Then the run exits 1 before any mutant, and the message names the class and `config/database.yml`. Stderr does not contain `Mutineer runs one worker`.

### Scope Boundaries

In scope: the checks of C5 and C6, their tests and docs, the update of #335, and the run lock for copied SQLite files.

Not in scope:

- A copy of a second PostgreSQL or MySQL database for each worker (limit F3).
- A check at one worker (limit F2).
- A change to `shared_databases`, to the lock rules of #416, or to the exit codes. Pull request #244 owns exit codes.
- A new CI job or a change to `.github/workflows/ci.yml`. The three database jobs already run `bundle exec rake test:daemon`, so the ruleset file does not change.
- A new status, a new config key, or a new CLI flag.
- RSpec. The daemon runs Minitest only.

### Corrections to the issues, the pull request and the merge plan

| Source | It says | This plan |
|---|---|---|
| #337 | Pull request #327 stays held. | #327 shipped in 1.8.0 on 2026-10-29. `shared_databases` is live. |
| #337 | A direct SQLite client wrote without detection. | True, and not fixed here. Limit F1. |
| #332 | An inline hash scores `error`, never a false verdict. | True on a SQLite primary after #335. On the other adapters U1 gives one worker, or `error` in a parallel run. |
| Body of #335 | Routing checks run under all supported primary adapters. | Only on a SQLite primary (KTD6, D6). |
| Body of #335 | The configured primary schema is tracked in #317 and pull request #325. | Both shipped in 1.8.0. `RailsWorkerDb.ruby_schema_path` reads the configured file. U4 corrects the doc text. |
| `plans/20-M-merge-order-plan.md`, "20-C", must keep 2 | Keep the checks before schema work and after tests for every adapter. | Keep them on a SQLite primary only. |
| The same, must keep 5 | PostgreSQL and MySQL behaviour does not change. | #335 changes nothing there. U1 does: C5 and C6. |
| The same, must add 1 (Decision 13) | Reproduce the lock gap first. | Reproduced (P2). Fixed in U4 (KTD8). |
| `WORKLIST.md` | #335 is +2083 and -88. | Its own change is +1338 and -86 in 18 files. GitHub counts #327 again. |

---

## Planning Contract

### Key Technical Decisions

- KTD1. **Two layers hold the contract: a count before the run, and a tripwire in each parallel fork.** The count (C5) covers pools that exist when the app has booted. The tripwire (C6) covers pools that a test opens later. The count alone misses a lazily loaded class. The tripwire alone gives `error` for every mutant when transactional tests connect a registered pool. Governs R1 to R10.
- KTD2. **The unrouted list is added in `DaemonServer#databases`, not in `RailsWorkerDb.database_names`.** `touched_shared_databases` calls `database_names` in every fork. Probe P6: the other place broke five tests. Governs R1, R5.
- KTD3. **A pool is compared by adapter and database, not by object.** `RailsWorkerDb.database_key(config)` gives `[adapter, database]`. For a SQLite file config the database is the absolute path from `sqlite_file`. After `establish_connection` with a hash, the config of the `ActiveRecord::Base` pool is a new object, so object identity cannot find it. Host and port are not compared (limit F2 names this).
- KTD4. **The tripwire rule is "any used pool that is not on the worker's own database", not "any undeclared pool".** The own database is the one `after_fork` routed `ActiveRecord::Base` to. `after_fork` records its key in `@own_database`, so a test that later connects `ActiveRecord::Base` to another database is still seen. This one rule covers an inline hash, a URL, a second class on the primary, and a replica of the primary read outside a transaction. In a transactional test Rails maps the reading role to the writing pool, so a replica is not used there. Governs R7.
- KTD5. **One flag, `parallel`, replaces "has shared names" as the switch.** Today the daemon learns that it is one of several workers only from a non-empty `shared_databases`. `boot_config` already has a `parallel:` keyword. It now also sends the value. Governs R6, R9, R10.
- KTD6. **#335 is kept and cut down by one rule: its SQLite pool checks run only when the primary is SQLite.** Workers copy SQLite files only then. On a PostgreSQL or MySQL primary the checks of #335 would stop an app for an inline SQLite pool that no worker copies, and C5 already gives that app one worker. The rest of #335 stays as reviewed: the copy of each file, physical aliases, the Rails 7.0 rule, the refusal of an inline or `file:` SQLite pool on a SQLite primary (C9). Governs R17, R18.
- KTD7. **The merge of #335, with the resolved text for each lib hunk.** No force-push (20-M, Decision 2). Steps, on the branch `feat/332-suffix-all-sqlite-databases`:

  ```sh
  git fetch origin
  git merge -s ours 0dcf04e7                 # the branch already holds #327 (trees are equal)
  git merge origin/integration/v2.0          # after the pull request of U1 and U2 is merged
  ```

  Expect 6 conflicted files and 7 hunks, plus the files that U1 and U2 changed. Start each `lib/` hunk from the `integration/v2.0` side.

  1. `RailsWorkerDb.provision`, the comment line: keep the `integration/v2.0` line ("SQLite takes the run lock and copies files on first use ...").
  2. `RailsWorkerDb.provision`, the body. The resolved text is:

     ```ruby
     count = Integer(slots)
     return if count < 1
     if sqlite_adapter?(current_adapter)
       verify_configured_pools!
       provision_sqlite
       return
     end
     ```

     The PostgreSQL and MySQL branches stay as on `integration/v2.0`.
  3. `lib/mutineer/daemon_server.rb`, the protocol comment: keep the `integration/v2.0` lines, and add `"copied":["primary"]` and `"unrouted":[]` to the `ready out` example.
  4. **No conflict, but wrong:** delete the copies of `sqlite_file_config?` and `sqlite_file` that #335 adds. Keep the two on `integration/v2.0`, with their comments about `file:` names.
  5. **No conflict, check by hand:** the fork block of `DaemonServer#run_mutant` must read, in this order: `result = run_tests(...)`, `@worker_db&.recheck_routing!`, `check_shared_databases!`, `check_outside_databases!`, `result`. The `after_fork` call keeps the `shared:` keyword of #335. `worker_count_for` has the unrouted block of U1 before the `names` line, and the `copied` lines of #335 after it.
  6. `CHANGELOG.md`: the text merge is clean and wrong. Move the entry of #335 to `## [Unreleased]`, under "Changed", and mark it breaking.
  7. The three test files and `docs/rails-setup.md`: keep both sides. Keep the lock tests of `integration/v2.0` and the 29 tests of #335, except the test that U4 replaces.
- KTD8. **The run lock covers every copied file through extra lock files.** `hold_sqlite_lock` keeps one lock file and raises for a second path. That rule and its test `test_sqlite_second_path_names_both_paths` stay, because the plan for #416 (unit U3, not built) rests on them. A new method `hold_sqlite_database_locks(primary, shared:)` opens one lock file for each other declared SQLite file and keeps them in `@sqlite_database_locks`. `provision_sqlite` takes the primary lock exclusive, then the copy locks exclusive, then the copy locks shared, then the primary lock shared. `prepare_sqlite_worker!` takes them shared. `forget_lock_connection_after_fork!` closes them in a fork and never unlocks them. Each file changes from exclusive to shared on one open file, as the primary does, so the rule "Run Lock Handoff Leaves No Free Moment" holds. The lock covers every declared SQLite file, also a file in `shared_databases`, so the method is named for the databases it locks, not for the copies. Governs R20.
- KTD9. **`breaking change` on both pull requests.** U1 can turn a verdict into `error`, and a parallel run into a one-worker run. With a threshold, that can change an exit code. #335 stops a run for an inline SQLite pool.
- KTD10. **Schema version and public keys.** No JSON report key changes. `databases.unrouted` and `parallel` are part of the daemon protocol, which is not public. `STABILITY.md` gets one sentence in the `shared_databases` paragraph (U1).

### Decisions for David

The run takes each recommendation. David can change any of them before the branch goes to `main`.

| # | Choice | Recommendation | Other option | Why |
|---|---|---|---|---|
| D1 | Is #335 part of 2.0? | Yes, cut down (KTD6). | Ship only the contract in 2.0 and move #332 to a later minor. | Fizzy and Rails 8 apps with a Solid database in test have two SQLite files. The trial gives equal verdicts at one and two workers (P4, P7). A later minor could not take the refusal of C9, because it is breaking. |
| D2 | One pull request or two? | Two: a new one for #337, then #335. | All commits on the branch of #335. | #337 asks for the contract before more code. The first one is small and can merge alone. Group 20-D can then start if #335 slips. The cost is one more review round. |
| D3 | An unrouted pool at boot (C5) | One worker with a warning. | Stop the run. | #337 asks for a safe fallback before mutation. One worker is safe and still gives a score. |
| D4 | What the tripwire counts (C6) | Any used pool on another database, a replica of the primary included. | Only pools that are not in `config/database.yml`. | A replica read outside a transaction reads the base database while the worker writes its copy. That verdict cannot be trusted. |
| D5 | A check at one worker | None. Limit F2. | `error` at one worker for a pool on the primary's base database. | With one worker no two workers share a database. The split between the copy and the base exists today. A new `error` there needs its own measurement. |
| D6 | The SQLite pool checks of #335 | Only on a SQLite primary. On a SQLite primary keep the strict rule of #335 (C9). | (a) Keep them for every adapter. (b) Narrow C9 to a pool on a file that a worker copies. | (a) stops a PostgreSQL app for a pool that no worker copies. (b) is the better end state, but it rewrites reviewed code and six tests with no trial. Limit F5 holds it. |
| D7 | The lock for copied files | Extra lock files (KTD8). | Put the primary's name in each copy name, with no lock. | The lock gives the message users know. A new file name pattern would surprise users and needs doc changes for every app. |
| D8 | PostgreSQL with MySQL in one app | Not run in CI. Limit F4. | A new CI job with both services. | The rules do not depend on the adapter pair. A new job costs CI time and a ruleset change. |
| D9 | `breaking change` on the new pull request | Yes (KTD9). | No label. | A gated run can change its exit code for an app with such a pool. |
| D10 | A `file:` SQLite name on a SQLite primary | Refused, as #335 does. | Copy the file a `file:` name opens. | It could not be probed (P3). The lock for such a name stays (#412). |
| D11 | The Fizzy sample | Run `bundle exec rake fizzy:sample` once on each pull request head when the machine has Fizzy's Ruby. A difference stops the merge. Write a skipped run in the pull request body. | No Fizzy run in this group. | It is the only real Rails 8 app at four workers. The sample keeps `shared_databases: ["cable"]`, so it proves the tripwire and the shared path, not the copy of a second file. U4 adds one run by hand for that copy. |
| D12 | One app can meet C5 or C6 | Keep both outcomes. Say it in the docs and the CHANGELOG, and test both. | Let the clean check report a used outside pool, so the run falls back to one worker before any mutant. | The other option needs a new report from the coverage forks to the tool. No real app is known to need it (P8). |

### Assumptions

- A1. On PostgreSQL and MySQL, a parallel fork of a one-database app connects no pool other than the `ActiveRecord::Base` pool. The tests `test_jobs_8_matches_jobs_1` in `test/daemon_postgres_test.rb` and `test/daemon_mysql_test.rb` fail if this is wrong. The first CI run shows it.
- A2. Rails 7.1 and later list every pool for `connection_pool_list(:all)`. Rails 7.0 lists every pool for a `nil` role. #335 uses the same rule.
- A3. A pool from `establish_connection(:name)` or `connects_to` has the adapter and database of its test config.
- A4. `0dcf04e7` is in the history of `integration/v2.0`, because that branch holds `main`.
- A5. The trial numbers are for `origin/integration/v2.0` at `1bec6cdb`. `main` is 4 commits ahead on 2026-11-29. If a sync lands first, run the trial merge again. Find each function by name.
- A6. The pre-PR-gate hook allows `gh pr create --draft` only with a gate record. The builder runs the gate first, as rule 6 of `RULES.md` says.

### Places that expect fixed text

| Place | What it pins |
|---|---|
| `test/daemon_backend_contract_test.rb`, the `worker_count_for` tests | The one-worker sentence and the order of the rules. U1 adds tests and changes none. #335 changes the sentence (its own diff). |
| `test/rails_dogfood_daemon_test.rb`, `test_several_databases_run_one_worker_and_warn_once` | The sentence `this app has 2 databases; Mutineer runs one worker.` #335 replaces this test. |
| `test/daemon_shared_databases_test.rb` | The report hash and the switch for `watch_sql`. U1 changes two tests. |
| `README.md`, the block `<!-- contract:support-matrix -->` | `bundle exec rake docs:check` compares it with `docs/fragments/contract.yml`. |
| `docs/cli.md`, the `shared_databases` row | The decision file line "Clarify Rails 7.0 Worker Limits ..." names what the row must say. |
| `.expectation-fit/decisions/daemon-and-worker-databases.md`, the line "Clarify Rails 7.0 Worker Limits ..." | Its clause "state that only the primary database is copied". U4 changes that clause. |
| `test/daemon_isolation_test.rb` (U2), the two layout tests | They pin only `Mutineer runs one worker`, because #335 changes the sentence around it. |

---

## Implementation Units

### U1. The inventory counts unrouted pools, and a parallel fork gives no verdict after a use of another database

- **Goal:** C5 and C6 of the contract.
- **Requirements:** R1 to R12, R22.
- **Dependencies:** none. Branch `feat/337-database-isolation-contract` from the latest `origin/integration/v2.0`.
- **Commit:** `feat!: a parallel worker gives no verdict when tests used a database outside its copy (Refs #337)`.
- **Files:**
  - `lib/mutineer/rails_worker_db.rb`
  - `lib/mutineer/daemon_server.rb`
  - `lib/mutineer/daemon_backend.rb`
  - `test/rails_worker_db_test.rb`
  - `test/daemon_shared_databases_test.rb`
  - `test/daemon_backend_contract_test.rb`
  - `docs/rails-setup.md`, `docs/rails.md`, `docs/rails.html`, `docs/cli.md`, `README.md`, `STABILITY.md`
  - `.expectation-fit/decisions/daemon-and-worker-databases.md`
  - `CHANGELOG.md`
  - `docs/plans/2026-11-29-337-feat-database-isolation-contract-plan.md` (the copy of this plan)
- **Approach:**
  1. **File the follow-up issues F1 to F4 first** ("Limits left open"), so the code and the docs can name them. Filed as #616, #617, #618 and #619.
  2. `lib/mutineer/rails_worker_db.rb`, after `test_configs`. Add four methods, each with a YARD comment:
     - `all_pools`: every registered pool in every role. `role = ActiveRecord.version < Gem::Version.new("7.1") ? nil : :all`, then `ActiveRecord::Base.connection_handler.connection_pool_list(role)`.
     - `database_key(config)`: `[config.adapter.to_s, database]`, where `database` is `sqlite_file(config)` for a `sqlite_file_config?` config and `config.database.to_s` for any other.
     - `unrouted_pools`: the labels for R1. Skip a pool whose `pool_owner` is `"ActiveRecord::Base"`. List a pool when its key equals the key of `primary_db_config`, or when no config of `test_configs` has its key. The label is `"#{pool_owner(pool)} (#{pool.db_config.database})"`. Return the unique labels. The comment says why a pool of `ActiveRecord::Base` in another role is not listed: `touched_outside_databases` covers it.
     - `touched_outside_databases`: the labels for R7. Return `[]` unless `available?`. `own` is `@own_database`. `after_fork` sets it as its last step in each branch, to `database_key(ActiveRecord::Base.connection_db_config)`. When it is nil, because no `after_fork` ran, read that key now. The name follows `touched_shared_databases`. `used = all_pools.select(&:connected?) | (@sql_pools&.keys || [])`. List each used pool whose key is not `own`, with the same label form. No rescue: a failed check must raise, as in `touched_shared_databases`.
  3. `pool_owner`: add a third branch for Rails 7.0, `config.connection_specification_name`, used when the pool config has neither `connection_descriptor` nor `connection_name`. Without it, the inventory of a Rails 7.0 app fails and every such app gets one worker.
  4. The label never holds a URL, a host or a password. It holds the class name and `config.database` only.
  5. `lib/mutineer/daemon_server.rb`:
     - `setup_worker_db`: after `@shared_databases`, set `@parallel = cfg["parallel"] ? true : false`. Change the comment above: every parallel worker daemon gets `parallel`, and gets the shared names when the config has them.
     - `databases`: return `@worker_db.database_names.merge("unrouted" => @worker_db.unrouted_pools)`. The existing `rescue` then covers a failure (R5).
     - `run_mutant`, the fork block: change `if @worker_db && @shared_databases&.any?` to `if @worker_db && @parallel`. After `check_shared_databases!`, add `check_outside_databases!`.
     - New private method `check_outside_databases!`: return unless `@worker_db && @parallel`. Raise when `@worker_db.touched_outside_databases` is not empty, with this text: `a test used a database that parallel workers share: <labels>. The result of this mutant is not reliable, so it scores error. Run with --jobs 1, or see https://github.com/davidteren/mutineer/blob/main/docs/rails-setup.md#more-than-one-database`.
     - The protocol comment at the top: add `"parallel":true` to `boot in`, and `"unrouted":[]` to `ready out`, with one line each.
     - The comment before `@slot_ready[worker] = true`: it says a shared-database error also exits 2 and seeds again. Add that the new check does the same.
  6. `lib/mutineer/daemon_backend.rb`:
     - `boot_config`: add `parallel: parallel` after `shared_databases:`, with a comment: a parallel worker checks the databases its tests used.
     - `worker_count_for`: after the `databases["error"]` block and before `names = ...`, add the block for R2. Warning text: `[mutineer] this app has database connections that a worker cannot point at its own copy: <labels>. Parallel workers would share them, so Mutineer runs one worker. Pass --jobs 1 to stop this message. See https://github.com/davidteren/mutineer/blob/main/docs/rails-setup.md#more-than-one-database`. Extend the method comment and the `@param databases` line with `"unrouted"`.
  7. Docs. Each of these changes in this commit:
     - `docs/rails-setup.md`, section "More than one database": after the first paragraph, add the table below. Add one paragraph for the new `error`, with its cause text. The way out is `--jobs 1`. Say that a named config in `config/database.yml` does not give a parallel run by itself: the database then counts as a second database, so the run uses one worker, unless `shared_databases` can list it. Say that the outcome depends on when the class is loaded (D12). Name F1 at the sentence about a raw driver, F2 at a new sentence about one worker, and F3 at the sentence "runs one worker".

       | Your test setup | What Mutineer does |
       |---|---|
       | One database | Each worker gets its own copy. |
       | A second database in `config/database.yml` | One worker, unless `shared_databases` lists it. |
       | A connection that is not from `config/database.yml`, open when the app has booted (an inline `establish_connection` hash or URL) | One worker. The warning names the class and the database. |
       | A second class connected to the primary database | One worker. The warning names the class. |
       | Such a connection, or a replica of the primary, first used in a test of a parallel run | The mutant scores `error`. Run with `--jobs 1`. |
       | A database reached without Active Record | Not seen. |

     - `docs/rails-setup.md`, the "Worker databases" row of the `--daemon` table: add "a connection that is not in `config/database.yml` also forces one worker".
     - `README.md`, the bullet "An app with more than one database runs one worker": add one sentence for C5 and C6 with the link. If the support matrix needs a new row, change `docs/fragments/contract.yml` too and run `bundle exec rake docs:check`.
     - `docs/rails.md` and `docs/rails.html`: one sentence each, at the text about more than one database.
     - `docs/cli.md`, the `shared_databases` row: add "A database that is not in `config/database.yml` cannot be listed. It gives one worker."
     - `STABILITY.md`, the `shared_databases` paragraph: one sentence. A parallel worker also scores a mutant `error` when its tests used any other database than the worker's copy (2.0).
     - `CHANGELOG.md`, `## [Unreleased]`, "Changed": one entry marked **Breaking**, with #337. It says what changes (C5, C6), the two outcomes of probe P1 as the reason, the estimate of P8, and the way out. It says that one app can meet C5 with eager load and C6 without it.
  8. `.expectation-fit/decisions/daemon-and-worker-databases.md`: add two lines by hand.
     - **Unrouted Pools Force One Worker.** When changing `DaemonBackend.worker_count_for` or `RailsWorkerDb.unrouted_pools`, verify that a registered pool that no worker can route gives one worker before any mutant runs, and that a failed lookup also gives one worker (#337).
     - **A Parallel Fork Uses Only Its Own Database.** When adding a database a worker copies, or a pool a worker routes, verify that `RailsWorkerDb.touched_outside_databases` treats it as the worker's own, and that every other used pool scores `error` (#337).
  9. Row C8 says what a SQLite primary in memory gives. This plan did not run it. Read `per_worker_config` and `provision_sqlite`, or run it once, and correct the row in the plan copy and the `:memory:` row of `docs/rails-setup.md` if they differ.
- **Patterns to follow:** `touched_shared_databases` and `check_shared_databases!` for the check and its raise. `with_fake_pools` in `test/rails_worker_db_test.rb` for fake pools. The existing `worker_count_for` tests for the warning tests.
- **Test scenarios (zero-dependency suite):**
  - `test/rails_worker_db_test.rb`. Extend the fake config of `with_fake_pools` with an `adapter` field (default `"sqlite3"`).
    - `unrouted_pools` is empty for the three default pools (primary, cable, queue).
    - It lists a pool of class `InlineRecord` whose database no config names, with the label `InlineRecord (storage/inline.sqlite3)`.
    - It lists a pool of class `TwinRecord` on the primary's database. It does not list a pool of `ActiveRecord::Base` on a replica config.
    - With version `7.0.8` it reads the pools through the `nil` role and uses `connection_specification_name`.
    - `touched_outside_databases` is empty when only the primary pool is connected. It lists a connected pool on another database. It lists a pool that ran SQL after `watch_sql` and is no longer connected. It does not list a pool that never connected.
    - With `@own_database` set to the worker's key, the fake changes the config of the `ActiveRecord::Base` pool to the declared primary and connects it. `touched_outside_databases` lists `ActiveRecord::Base (<base database>)`. Write this test first.
    - `database_key` gives the same key for a relative and an absolute path of one SQLite file, and different keys for one database name on two adapters.
  - `test/daemon_shared_databases_test.rb`:
    - `FakeWorkerDb` gets `unrouted_pools` (returns `[]`) and `touched_outside_databases` (returns a list the test sets, only after `watch_sql`).
    - `test_databases_reports_the_adapter_answer_or_nil_without_one`: the expected hash gets `"unrouted" => []`.
    - `test_a_parallel_fork_watches_sql_before_the_check`: set `@parallel` to true. Add `@parallel` to the list that `teardown` resets.
    - New: a parallel fork with a used outside database returns `error`, and the cause contains the label and `--jobs 1`.
    - New: the same fake with `@parallel` false returns `survived`.
    - New: `unrouted_pools` raises. Then `databases` returns the `error` hash with the primary name.
  - `test/daemon_backend_contract_test.rb`:
    - `worker_count_for` with `"unrouted" => ["InlineRecord (x)"]` and 4 workers returns 1 and warns once with the label.
    - The same with 1 worker returns 1 and prints nothing.
    - A listed primary still raises `ConfigError` when `unrouted` is not empty (R3).
    - A report with no `unrouted` key gives the old result (R4).
    - `boot_config(..., parallel: true)` has `parallel: true`. The default has `parallel: false`.
- **Verification:** `bundle exec rake test`, the load smoke, `bundle exec rake yard:strict`, `bundle exec rake test:daemon` (must stay 0 failures on SQLite, as in P6), `bundle exec rake docs:check`, the website checks.

### U2. Prove the contract with real databases

- **Goal:** R13 to R16. The proof that #337 asks for, on SQLite here and on PostgreSQL and MySQL in CI.
- **Requirements:** R13 to R16.
- **Dependencies:** U1.
- **Commit:** `test: prove the database isolation contract on SQLite, PostgreSQL and MySQL (Closes #337)`.
- **Files:**
  - `test/daemon_isolation_test.rb` (new)
  - `Rakefile` (add the new file to `DAEMON_TESTS`)
  - `test/fixtures/rails_app/config/database.yml`
  - `test/fixtures/rails_app/app/models/inline_record.rb` (new)
  - `test/fixtures/rails_app/config/initializers/inline_pool.rb` (new)
  - `test/fixtures/rails_app/app/models/worker_slot.rb` (new)
  - `test/fixtures/rails_app/test/models/worker_slot_test.rb` (new)
  - `test/fixtures/rails_app/test/models/inline_use_test.rb` (new)
- **Approach:**
  1. `app/models/worker_slot.rb`: a plain class with six methods that no test can kill, such as `def self.pad(n) = n + 0`. The comment says why: a kill then proves that workers shared a database.
  2. `test/models/worker_slot_test.rb`: `use_transactional_tests = false`. The test:
     - reads the name of its own database: the file from `pragma_database_list` on SQLite, `SELECT current_database()` on PostgreSQL, `SELECT DATABASE()` on MySQL;
     - appends that name to the file `ENV["MUTINEER_SLOT_LOG"]/slot-<pid>` when the variable is set;
     - runs `CREATE TABLE IF NOT EXISTS worker_marks (tag VARCHAR(255))` on the `ActiveRecord::Base` connection;
     - asserts that every `tag` in the table equals its own database name, then inserts its own name, then waits 0.3 seconds, so both workers take mutants;
     - asserts the six method results.
     The rows stay in the slot, so a later fork of another worker fails if the two share a database.
  3. `app/models/inline_record.rb`: an abstract class that is always defined. It calls `establish_connection(adapter: "sqlite3", database: Rails.root.join("storage/inline.sqlite3").to_s, timeout: 5000)` only when `ENV["MUTINEER_INLINE_POOL"]` is set. The class must exist without the variable, because the eager-load tests load every model file.
  4. `config/initializers/inline_pool.rb`: when `ENV["MUTINEER_INLINE_POOL"] == "boot"`, name `InlineRecord` in an `after_initialize` block, so the pool is registered when the app has booted. With the value `lazy`, the pool is registered when a test first names the class.
  5. `test/models/inline_use_test.rb`: `use_transactional_tests = false`. It runs one statement on `InlineRecord.connection` and asserts the six results of `WorkerSlot`.
  6. `config/database.yml`: add one new first branch for `ENV["MUTINEER_TOPOLOGY"]`. Leave the four existing branches as they are, so the existing tests and the fixture change of #335 are not affected. The value is a list joined with `+`. The first entry is `primary`, the next entries are `extra` and `extra2`. `sqlite` means a file `storage/<name>.sqlite3` (the primary keeps `storage/test.sqlite3`). `server` means the server of `ENV["DB"]`: the base database for the primary, and `<base>_extra` for a second entry on that server. Build each entry from one Ruby hash for each kind and print it with `to_yaml`, so the PostgreSQL and MySQL settings are written once. The comment at the top of the file names the variable and the four layouts. `MUTINEER_SECOND_DB=1` stays the switch for two SQLite files, because 13 places in the tests use it. `MUTINEER_TOPOLOGY` is only for a layout with a server database.
  7. `test/daemon_isolation_test.rb`, class `DaemonIsolationTest`. Follow `test/daemon_postgres_test.rb` for `config_for`, `statuses`, `fixture_ruby` and the connect helpers. Use `Mutineer::Runner.execute` and `capture_subprocess_io`. Each test deletes `storage/test-1.sqlite3` first when it checks that no second worker started, as `test/rails_dogfood_daemon_test.rb` does. Reset every environment variable in `ensure`.
     - `test_each_worker_uses_its_own_database` (AE4, every adapter): run at `--jobs 1`, then at `--jobs 2` with `MUTINEER_SLOT_LOG`. Assert equal statuses by id, 0 errored, and that the logged names are exactly the names of slot 0 and slot 1 (`worker_database_path`, `postgres_worker_database` or `mysql_worker_database` of the base).
     - `test_a_boot_time_inline_pool_runs_one_worker` (AE1): `MUTINEER_INLINE_POOL=boot`, `--jobs 2`. Assert the warning once, with `InlineRecord`, no slot 1, and statuses equal to `--jobs 1`.
     - `test_an_inline_pool_opened_in_a_test_errors_each_parallel_mutant` (AE2): `MUTINEER_INLINE_POOL=lazy`, source `worker_slot.rb`, test `inline_use_test.rb`, `--jobs 2`. Assert that every result is `error` and each `details` contains `InlineRecord` and `--jobs 1`.
     - `test_an_inline_pool_opened_in_a_test_is_fine_with_one_worker` (AE2): the same at `--jobs 1`. Assert 0 errored.
     - `test_an_eager_loaded_inline_pool_runs_one_worker` (D12): `MUTINEER_INLINE_POOL=lazy` with `MUTINEER_EAGER_LOAD=1`, `--jobs 2`. Assert the result of AE1. The two outcomes for one app are then both pinned.
     - `test_a_second_database_runs_one_worker_on_each_layout` (AE5): skip unless `DB` is `postgres` or `mysql`. For each of `sqlite+server`, `server+sqlite`, `server+server`, `server+sqlite+sqlite`: create `<base>_extra` first when the layout needs it (`CREATE DATABASE` through `fixture_ruby`, and ignore "already exists"). Run at `--jobs 1` and `--jobs 2`. Assert `Mutineer runs one worker` once, one logged database name, and equal statuses. Do not pin the rest of the sentence (AE5).
     - `test_shared_second_databases_run_two_workers_on_each_layout` (AE5): the same layouts with `shared_databases` set to the other names. Assert no one-worker warning, two logged names, 0 errored, and equal statuses.
  8. `test_each_worker_uses_its_own_database` is the test that fails on PostgreSQL or MySQL if assumption A1 is wrong. If CI shows `error` there, read the cause line. It names the pool. Fix the rule for the own database. Do not narrow the check to pools outside `config/database.yml` without a new entry under "Decisions for David" in the pull request body.
- **PostgreSQL and MySQL run only in CI.** The builder cannot run the two layout tests on this machine. Plan one or two CI rounds for them. Write them from the helpers that already pass in CI. After the pull request is ready for review, read the three database jobs with `gh run view --log-failed`. Fix all failures of one round in one push.
- **Verification:** `bundle exec rake test:daemon` on this machine (SQLite: the four tests that need no server pass, the two layout tests skip). CI: the jobs `rails daemon postgres 16`, `rails daemon mysql 8 (mysql2)` and `rails daemon mysql 8 (trilogy)` are green, and their logs show the two layout tests as run, not skipped.

**Pull request for U1 and U2.** Base `integration/v2.0`. Title: `feat!: a parallel worker gives no verdict when tests used a database outside its copy (#337)`. Labels: `enhancement`, `v2.0`, `breaking change`, `priority: medium`, `risk: high`. Body in What, Why, How form, with `Closes #337`, the table of #337 items from this plan, probes P1 and P5, "Decisions for David" D2 to D5, D8, D9, D11 and D12, the limits F1 to F4, and the lines "Planned by" and "Built by". After it is merged, update the 20-C row of `WORKLIST.md`, then start U3.

### U3. Bring pull request #335 up to date

- **Goal:** the branch of #335 holds `integration/v2.0`, with U1 and U2, and its own change.
- **Requirements:** R17, R21.
- **Dependencies:** the pull request of U1 and U2 is merged into `integration/v2.0`.
- **Commits:** two merge commits, as KTD7 gives them. Message of the second: `chore: merge integration/v2.0 into feat/332-suffix-all-sqlite-databases (Refs #332)`.
- **Files:** the 18 files of #335. Conflicts are expected in `lib/mutineer/rails_worker_db.rb`, `lib/mutineer/daemon_server.rb`, `docs/rails-setup.md`, `test/daemon_coverage_test.rb`, `test/daemon_worker_db_test.rb`, `test/rails_worker_db_test.rb`, and in the header comment of `test/fixtures/rails_app/config/database.yml`.
- **Approach:**
  1. Use a fresh worktree on the branch `feat/332-suffix-all-sqlite-databases`. Run the three commands of KTD7.
  2. Resolve each hunk as KTD7 says. `plans/20-C-trial-335-lib-over-contract.patch` shows the `lib/` result of the trial.
  3. In `test/fixtures/rails_app/config/database.yml`, keep the `MUTINEER_TOPOLOGY` branch of U2 and the header text of both sides.
  4. In the tests of `test/daemon_shared_databases_test.rb`, the fake of U1 and the `recheck_routing!` line of #335 both stay.
  5. The merge commit must load: `ruby -Ilib -e 'require "mutineer"'`. The tests can still fail at this commit. U4 makes them green.
- **Verification:** `git grep -n "def self.sqlite_file" -- lib` prints two lines (`sqlite_file_config?` and `sqlite_file`). `git diff origin/integration/v2.0...HEAD --stat` shows only the files of #335 and of U4.

### U4. The SQLite copies follow the contract, and the run lock covers every copied file

- **Goal:** C2 and C9 on the current code, with gap 2 closed.
- **Requirements:** R17 to R22.
- **Dependencies:** U3.
- **Commit:** `fix: SQLite worker copies follow the isolation contract, and the run lock covers each copied file (Refs #332)`.
- **Files:**
  - `lib/mutineer/rails_worker_db.rb`
  - `test/rails_worker_db_test.rb`
  - `test/daemon_worker_db_test.rb`
  - `test/daemon_isolation_test.rb`
  - `test/daemon_coverage_test.rb`
  - `test/rails_dogfood_daemon_test.rb`
  - `test/fixtures/rails_app/config/database.yml`
  - `docs/rails-setup.md`, `docs/rails.md`, `docs/rails.html`, `README.md`, `docs/fragments/contract.yml` when the matrix changes
  - `.expectation-fit/decisions/daemon-and-worker-databases.md`
  - `CHANGELOG.md`
- **Approach:**
  1. **File the follow-up issue F5 first.** Until it exists, #332 tracks it.
  2. New predicate `RailsWorkerDb.copies_every_sqlite_file?`: `sqlite_adapter?(current_adapter) && ActiveRecord.version >= Gem::Version.new("7.1")`. Use it in `database_names` for the `copied` list, in place of the condition #335 wrote there.
  3. `after_fork`, the PostgreSQL and MySQL branch: delete the two lines that #335 added, the `@routing = [[], ...]` line and `verify_routing!(*@routing)`. The branch is then `connect(worker)`, `verify_connection!`, `return`, as on `integration/v2.0`. Correct the comments of `after_fork`, `recheck_routing!` and `verify_configured_pools!`: they check SQLite pools on a SQLite primary only (KTD6).
  4. `unrouted_pools` (from U1): after the `ActiveRecord::Base` line, skip a pool when `copies_every_sqlite_file?` is true, its config is a `sqlite_file_config?`, and `test_configs.include?(pool.db_config)`. `route_sqlite_configs` rewrites such a config in place, so its pools follow the worker file (probe P7, second row). On a SQLite primary, also skip a pool that `verify_configured_pools!` refuses: a SQLite pool whose config is not in `test_configs`, and a SQLite pool with a `file:` name. The run then prints only the stop message of C9. Without this skip it prints the one-worker warning first and then stops (probe P7, third row).
  5. `touched_outside_databases` (from U1): skip a pool whose config is a `sqlite_file_config?` and whose `sqlite_file` is in `Array(@routing&.first)`, the worker files of this fork.
  6. The run lock (KTD8):
     - New method `hold_sqlite_database_locks(primary, shared:)`. Return unless `copies_every_sqlite_file?`. The files are `sqlite_file(config)` of each `sqlite_file_config?` config in `test_configs`, unique, without `primary`. For each, open `"#{file}#{SQLITE_LOCK_SUFFIX}"` once with `File::RDONLY | File::CREAT, 0o644`, keep it in `@sqlite_database_locks`, and call `flock` with `LOCK_NB`. Raise `"another Mutineer run is using #{file}"` when the lock is held.
     - `provision_sqlite`: primary exclusive, copy locks exclusive, copy locks shared, primary shared.
     - `prepare_sqlite_worker!`: after the primary lock, `hold_sqlite_database_locks(base, shared: true)`.
     - `forget_lock_connection_after_fork!`: close each file of `@sqlite_database_locks` and set the variable to nil. Never unlock.
     - `hold_sqlite_lock` does not change.
     - The lock also covers a SQLite file in `shared_databases`, because the first daemon does not get the shared names. Say so in the comment, with F5.
  7. In the two messages of `verify_routing!` for an inline pool and a `file:` pool, name the class with `pool_owner(pool)`, not `config.name`. An inline config has the name `primary` (probe P7 shows the misleading text).
  7a. Use the helpers of U1 in the code of #335, so one idea has one place: `verify_routing!` reads `all_pools` and loses its own `role` lines. `after_fork` passes `copy_all: copies_every_sqlite_file?`. In `touched_shared_databases`, rename the local lambda `database_key` of #335, for example to `shared_key`, so it does not hide the new method. After each of these three edits run `test/rails_worker_db_test.rb`. Take an edit back if a test turns red.
  8. Tests:
     - `test/rails_worker_db_test.rb`: replace `test_server_adapters_check_inline_sqlite_pools_and_keep_declared_files` with a test that a PostgreSQL and a MySQL `after_fork` call `connect` and `verify_connection!` and never `verify_routing!`. Add tests for `hold_sqlite_database_locks` with `sqlite_lock_probe`: both files are held shared after `provision(2)`; a second process that holds the second file stops `provision` with that file in the message; a fork that calls `forget_lock_connection_after_fork!` leaves the parent's locks held; Rails 7.0 takes no copy lock. Add the cases of steps 4 and 5 to the tests of U1.
     - `test/daemon_worker_db_test.rb`: AE7, by the pattern of `test_a_second_sqlite_run_stops_while_the_first_holds_the_lock`, with a holder on `storage/extra.sqlite3-mutineer.lock`.
     - `test/daemon_isolation_test.rb`: on a SQLite primary the three inline pool tests of U2 now meet C9. Give each test two branches. With `DB` unset: the boot case exits before any mutant with the message of #335 (AE8), and the lazy case scores `error` at `--jobs 1` and `--jobs 2`. With `DB` set to `postgres` or `mysql`: the expectations of U2 stay.
     - `test/rails_dogfood_daemon_test.rb`: the test of #335 `test_two_sqlite_databases_run_parallel_workers_and_match_one_worker` compares counts. Change it to compare the status of each mutant id, and keep its other asserts (AE6).
     - Check that `.gitignore` of the fixture app covers `storage/extra.sqlite3-mutineer.lock`.
  9. Docs:
     - `docs/rails-setup.md`: in the table of U1, add the row for C2 and the row for C9. Correct the sentence of #335 about #317 and #325 (see "Corrections"). In the "Concurrent runs" row, say that on a SQLite primary the lock covers every SQLite file database of the test environment, also one in `shared_databases` (F5), and that each such file gets a `<file>-mutineer.lock` beside it.
     - `README.md`, `docs/rails.md`, `docs/rails.html`: the texts of #335 for more than one SQLite database, checked against C2 and C9.
     - `CHANGELOG.md`: the entry of #335 under `## [Unreleased]`, "Changed", marked **Breaking**. Add the lock and the rule of KTD6. Name F5.
     - `.expectation-fit/decisions/daemon-and-worker-databases.md`: one new line. **The Run Lock Covers Each SQLite File Database.** When changing which SQLite files a worker copies (`route_sqlite_configs`), verify that `hold_sqlite_database_locks` locks at least those files (#332). Also correct the existing line "Clarify Rails 7.0 Worker Limits ...": its clause "state that only the primary database is copied" must say that a SQLite primary on Rails 7.1 or later also copies every declared SQLite file.
- **Patterns to follow:** `provision_sqlite` and `hold_sqlite_lock` for the lock. `test_sqlite_provision_takes_the_lock` and `sqlite_lock_probe` for lock tests.
- **Verification:** the full local gate, with `bundle exec rake test:daemon`. `bundle exec rake fizzy:sample` when the machine has Fizzy's Ruby (D11). Then one run by hand in the Fizzy clone, at four workers with no `shared_databases` key: compare the status of each mutant id with the report of the sample, and put the result in the body of #335. Do not change `rake/fizzy_sample.rb`. Write a skipped run in the body too. CI green on all jobs.

**Pull request #335 after U3 and U4.** Keep it. Base `integration/v2.0`. Title stays `feat!: copy every SQLite database per daemon worker`. Labels: `enhancement`, `v2.0`, `breaking change`, and add `priority: medium` and `risk: medium`. Write the body again in What, Why, How form, with `Closes #332`, probes P2, P4 and P7, "Decisions for David" D1, D6, D7, D10 and D11, the limit F5, and the lines "Planned by" and "Built by".

### Drop rule for #332

Drop U3 and U4, and leave #335 open and untouched, when one of these is true after one honest try:

- The merge of U3 needs a change in lock, score or exit-code logic that KTD7 does not name.
- AE6 fails: the two-database run at `--jobs 2` does not give the status of `--jobs 1` for each mutant id.
- AE7 fails and the fix needs a change to `hold_sqlite_lock`.

Then report "20-C done without #332", set the group to `merged` for #337, and write the reason in `reports/20-C.md`. Group 20-D can start, because it needs the contract, not the SQLite copies. Label #332 `needs decision`. Do not close #335.

---

## Verification Contract

Set `LANG=en_US.UTF-8` and `LC_ALL=en_US.UTF-8` for every command. Run each check on the head commit, before each push.

| Check | Command | Proves |
|---|---|---|
| Zero-dependency suite | `bundle exec rake test` | R1 to R12, the unit tests of U1 and U4 |
| Load smoke | `ruby -Ilib -e 'require "mutineer"'` | The gem loads |
| Docs coverage | `bundle exec rake yard:strict` | Each new method has a comment |
| Daemon tests | `bundle exec rake test:daemon` | R11, R13, R14 on SQLite. R19, R20 after U4. |
| Generated docs | `bundle exec rake docs:check` | The contract copies are not stale |
| Website checks | The commands in `AGENTS.md`, "Website checks" | `docs/rails-setup.md`, `docs/rails.md` and `docs/rails.html` build |
| Server databases | CI: `rails daemon postgres 16`, both `rails daemon mysql 8` jobs | R13 and R15 on PostgreSQL, `mysql2` and `trilogy`. Check in the log that the layout tests ran. |
| Fizzy | `bundle exec rake fizzy:sample` (D11) | A Rails 8 app at four workers, with `cable` in `shared_databases`, gives the recorded counts with the tripwire and the new lock on |
| No duplicate method | `git grep -n "def self.sqlite_file" -- lib` | Two lines after U3 |
| Only planned files | `git diff origin/integration/v2.0...HEAD --stat` | The diff holds only the files this plan names, and the plan copy in `docs/plans/` |
| The oracle | `test/integration_test.rb` is green with no edit | The exact-survivor oracle does not move |
| No version change | `git diff origin/integration/v2.0...HEAD -- lib/mutineer/version.rb` prints nothing | `RULES.md`, rule 13 |
| No workflow change | `git diff origin/integration/v2.0...HEAD -- .github` prints nothing | The ruleset file needs no update |

Not needed: the Minitest 6 run and the Prism 2 run. No Minitest integration code and no parsing code changes.

Then the pre-PR gate of `RULES.md`, rule 6, for each pull request: the author self-check skill, `/ce-code-review`, `/fit-review`, and `/cubic-loop` in local mode against `integration/v2.0`.

## Definition of Done

- The new pull request holds U1 and U2 as two commits. It is merged into `integration/v2.0` before U3 starts.
- #335 holds the two merge commits of U3 and the commit of U4, or the drop rule is recorded.
- AE1 to AE5 hold after U2. AE6 to AE8 hold after U4. Each has its test.
- Each pull request has its labels, its body in What, Why, How form with "Decisions for David", and the attribution line.
- F1 to F4 exist with four labels each before U1 is pushed. F5 exists before U4 is pushed.
- The plan is copied to `docs/plans/` in the first pull request, with the repository's file name pattern.
- CI is green on each head commit. Each review thread has a reply that starts with `**Claude:**`.
- `reports/20-C.md` in the run folder has the details, and `runs.jsonl` has the builder's line.

## Risks

| Risk | What to do |
|---|---|
| Assumption A1 is wrong on PostgreSQL or MySQL: a parallel fork connects a second pool, and every mutant scores `error`. | The first CI run shows it in `test_jobs_8_matches_jobs_1` and in `test_each_worker_uses_its_own_database`. The cause line names the pool. Fix the own-database rule (U2, step 8). |
| A real app keeps a replica of the primary and reads it outside a transaction. Its parallel mutants now score `error`. | This is D4. The cause line names `--jobs 1`. The CHANGELOG entry says it. |
| A sync of `main` changes `daemon_server.rb` or `daemon_backend.rb` before the build. | Find each function by name. `main` is 4 commits ahead on 2026-11-29, and those commits do not change `rails_worker_db.rb`. |
| The plan for #416, unit U3 (the early SQLite lock), is built later on `main`. | It rests on `hold_sqlite_lock` and one lock file. KTD8 leaves both as they are. The sync then adds the early lock for the primary. File a note on #416: the locks of the other SQLite files are taken at `provision`, and when that unit is decided the two lock holders become one store of open lock files. |
| Pull request #244 (20-D) turns warnings into errors. | The two one-worker warnings are not "silent pass" warnings. See "What group 20-D reads". |
| The layout tests fail in CI for a fixture reason, not a product reason. | They are test code. Fix them. Never skip them to get green (R16). |
| The second review round of two pull requests costs time. | D2. The first pull request is small. #335 gets an incremental cubic review of the new lines only. |

## Open Questions

- Q1. Does David want C9 narrowed before 2.0 ships (D6, option b)? The run keeps the strict rule and files F5.
- Q2. Does an app on Rails 8 with PostgreSQL behave as the Rails 7.2 fixture does? Group 20-I (#284) runs a reference app on PostgreSQL. F4 holds the CI part.
- Q3. Codex gives the second opinion on each plan of this run. This planner did not start it. The orchestrator decides.

## Limits left open

Each limit gets a follow-up issue. The builder files F1 to F4 in U1, step 1 (#616 to #619), and F5 in U4, step 1 (tracked by #332 until then). None blocks 2.0.

**F1. A database reached without Active Record is not seen.** Filed as #616. Labels: `enhancement`, `priority: low`, `risk: medium`, `backlog`.

- **What:** the checks read Active Record pools. A raw driver connection, a second process, Redis, or a file that parallel workers share is not seen. #337 reports a direct SQLite client that wrote with no detection.
- **Why:** such a use can give a false verdict in a parallel run, with no warning.
- **How:** not chosen. One option is a list of paths or hosts the user declares as shared, with the same `error` rule.

**F2. One worker runs no check, so a pool that passes by the primary's worker copy is not seen.** Filed as #617. Labels: `bug`, `priority: low`, `risk: medium`, `backlog`.

- **What:** with one worker, `ActiveRecord::Base` uses the worker copy. An inline pool on the primary's database, a second class on the primary config (PostgreSQL and MySQL), or a replica read outside a transaction still reads the base database. The check also compares the adapter and the database name only, not the host.
- **Why:** the test then reads other rows than it wrote. No user report exists. In most cases the clean check fails first.
- **How:** an `error` for a used pool on the primary's base database, at any worker count. Measure first on a real app with a replica.

**F3. A second PostgreSQL or MySQL database forces one worker.** Filed as #618. Labels: `enhancement`, `priority: low`, `risk: medium`, `backlog`.

- **What:** each worker copies only the primary on PostgreSQL and MySQL. An app that uses two server databases in its tests runs one worker.
- **Why:** such apps get no parallel speed.
- **How:** copy each declared database of the primary's adapter at `provision`, and route each pool, as #335 does for SQLite.

**F4. Two layouts are not run on real servers.** Filed as #619. Labels: `enhancement`, `priority: low`, `risk: low`, `backlog`.

- **What:** no CI job has PostgreSQL and MySQL together, and the fixture app runs Rails 7.2 only. Rails 7.0 is covered by stub tests only.
- **Why:** the contract rules do not depend on the adapter pair, but no run proves it.
- **How:** one CI job with both services, and a second fixture bundle pinned to Rails 8. Each new job needs the ruleset file updated.

**F5. On a SQLite primary the rules are stricter than the contract needs.** Labels: `enhancement`, `priority: low`, `risk: low`, `backlog`.

- **What:** (1) An inline SQLite pool on a file that no worker copies stops the run. One worker would be safe. (2) A `file:` SQLite name is refused. (3) The run lock also covers a SQLite file in `shared_databases`, so two runs with different primary files and one shared file cannot run together. (4) On Rails 7.0 a SQLite primary with a second SQLite file still runs one worker.
- **Why:** an app with such a pool cannot use the daemon until it declares the database in `config/database.yml`.
- **How:** refuse only a second connection to a file that a worker copies (compare `database_file_identity`), and send every other pool to C5 and C6.

Not a limit of this plan, and not filed:

- The run lock gaps of #416 keep their issue.
- Rows that a test commits outside a transaction stay in the worker database. The README says so today.

## What group 20-D reads from this plan

- The default daemon of #245 cannot serve an app in two cases: C8 (the primary cannot be copied) and C9 (a SQLite primary with an inline or `file:` SQLite pool). In every other case it serves the app, with one worker when the contract says so.
- The warnings of C3, C5 and C7 report a safe fallback. They must not become errors or exit 3 in #244.
- A mutant of C4 or C6 is `error` and is in `no_verdict`. The gate of #244 for runs it cannot trust applies to them as to every `error`.
- `databases.unrouted` and `parallel` are new protocol keys. #244 and #245 change `daemon_server.rb` and must keep them.

## Sources

- Issues #337 and #332 with all comments. Pull request #335, head `a66a4e49`: body, comments, reviews, and `git diff 0dcf04e7 a66a4e49`. Issue #416 and `docs/plans/2026-11-22-416-fix-run-lock-gaps-plan.md`.
- `plans/20-M-merge-order-plan.md` in the run folder: "How to bring a branch up to date", "20-C: #335", Decisions 2, 12 and 13. `RULES.md`, `WORKLIST.md`, `DECISIONS.md`.
- The older plans `docs/plans/2026-10-08-004-feat-postgres-worker-databases-plan.md` and `docs/plans/2026-10-08-006-feat-mysql-worker-databases-plan.md`. Both shipped in 1.8. They set the rule "more than one database gives one worker".
- Code read on `origin/integration/v2.0` at `1bec6cdb`: `lib/mutineer/rails_worker_db.rb` (`provision`, `provision_sqlite`, `prepare_sqlite_worker!`, `database_names`, `test_configs`, `after_fork`, `seed_from`, `watch_sql`, `skip_schema_check!`, `touched_shared_databases`, `pool_owner`, `sqlite_file_config?`, `sqlite_file`, `sqlite_lock_base`, `hold_sqlite_lock`, `forget_lock_connection_after_fork!`), `lib/mutineer/daemon_server.rb` (`boot!`, `setup_worker_db`, `databases`, `check_shared_databases!`, `run_mutant`), `lib/mutineer/daemon_backend.rb` (`execute`, `prepare_run`, `worker_count_for`, `run_parallel`, `boot_config`), `.github/workflows/ci.yml`, `Rakefile`, `rake/fizzy_sample.rb`, the fixture app.
- Rules: `AGENTS.md`, `.expectation-fit/ways-of-working.yaml` ("Track every limitation", "Cover the siblings", "Count what you exclude", "Estimate exclusion frequency", "Assert the mechanism"), `.expectation-fit/decisions/daemon-and-worker-databases.md`.
- Fizzy at the pinned sample commit, in `~/.cache/mutineer/fizzy-sample/fizzy`: `config/database.sqlite.yml`, `config/database.mysql.yml`, `lib/rails_ext/active_record_replica_support.rb`.
- Source freshness: every source above is current (checked on 2026-11-29). #337 and the body of #335 are from 2026-10-25 and describe the code before 1.8.0. "Corrections" lists what changed.
- Probes P1 to P8: a scratch worktree, created and removed by the planner on 2026-11-29.

## Second opinion and plan validation

- **Codex:** not run by this planner (Q3).
- **`/fit-validate-plan`:** four lenses, on 2026-11-29. Report: `reports/20-C-fit-validate-plan.md` in the run folder. Verdict on the first draft: "Ready to implement", with no P0 and no P1. It gave 10 findings at P2 and 12 at P3. Two of the 22 describe one defect. 19 are applied in this text. The main ones:
  1. On a SQLite primary the run printed the one-worker warning and then stopped for the same pool. U4, step 4 now skips such a pool in the inventory, and AE8 checks it.
  2. One app can get one worker with eager load and `error` for each mutant without it. D12, the contract text, the docs, the CHANGELOG and one more test now state both outcomes.
  3. AE5 pinned a sentence that #335 replaces. The layout tests pin only `Mutineer runs one worker`.
  4. The Fizzy row claimed more than the sample runs. D11 and the verification table say what it proves, and U4 adds one run by hand with no `shared_databases` key.
  5. The tripwire read the own database after the tests. `after_fork` now records it (KTD4), with a test that is written first.
  6. The lock method and the warning used the word "copy" for things that are not copies. The method is `hold_sqlite_database_locks`, and the warning says "cannot point at its own copy".
  7. Rows C8 and C10 and AE2 did not match the tool on every primary. They are corrected, and U1, step 9 checks C8.
  8. An existing decision line becomes false after U4. U4, step 9 corrects it.
  9. The C5 warning gave no next step, and the docs offered a named config as a way to a parallel run. The warning names `--jobs 1`, and the docs say what a named config gives.
  Not applied: a next step in the lock message (the docs row has it, and the text is the one users know from 1.9), a merge of `MUTINEER_TOPOLOGY` with `MUTINEER_SECOND_DB` (13 test uses, and the fixture change of #335), and a new stderr line for C6 (the cause already prints as a `[daemon-child]` line, probe P5).

## Verdict

**Go.** The contract is settled and both gaps are reproduced. The change of U1 passed the SQLite daemon suite in the trial, and #335 on top of it gave equal verdicts at one and two workers. U3 and U4 have a drop rule, so the group can end as "go without #332" at build time with no new plan.
