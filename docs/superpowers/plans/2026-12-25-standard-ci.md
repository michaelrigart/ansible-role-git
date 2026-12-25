# Standard CI for the git role

> **For agentic workers:** the line's own session does these tasks in order; they are small and build on
> each other. Steps use checkboxes for tracking.

**Goal:** the git role runs the standard CI on its five systems and is ready to publish from a tag.

**Spec:** step 3 of
[One standard CI and Galaxy release for the 26 roles](https://github.com/michaelrigart/ansible-role-aliases/blob/main/docs/superpowers/specs/2026-12-25-standard-ci-design.md),
signed in `609a894b6ab9e0be755699931f11b58093425dab` of `michaelrigart/ansible-role-aliases`. It holds the
design, the contract in `tests/` and the publish job; this plan does not repeat them.

**Status:** Implemented on `feat/standard-ci`; the steps under "After the tasks" follow on its pull request

## What is special here

- **Five images:** `ubuntu:24.04`, `debian:13`, `almalinux:9`, `almalinux:10` and `fedora:44`. The three
  extra lines under `image:` are the only difference from the `ci.yml` of aliases.
- **No `tests/cases.sh`.** Ansible runs on the host and reaches the container through the
  `community.docker.docker` connection, so no script runs inside it. That stays: AlmaLinux 9 has Python 3.9,
  which can be managed by ansible-core 2.21 but cannot run it.
- **`ansible==14.7.0`** stays in `tests/requirements.txt`, because that connection comes from it.
- **The linter runs a second time, in `tests/run.sh debian:13`.** The shared `.ansible-lint` sets the `production`
  profile, which leaves out five default rules that run today: `args`, `complexity`, `event-query`,
  `loop-var-prefix` and `run-once`. Without that file all default rules run, as before.
  One image is enough, and a finding there does not stop the tests on the other four.
- **`tests/vars.yml` is not a playbook,** so it moves to `tests/vars/main.yml`.
- **`namespace: michaelrigart`** is already in `meta/main.yml`. Only the README's example changes.

## Global constraints

- Copied byte for byte from `origin/feat/standard-ci` of aliases, or its `main` once merged:
  `.github/workflows/ci.yml` (but for the image list), `tests/lint.sh`, `.ansible-lint`.
- Pins, exactly: `ansible==14.7.0`, `ansible-core==2.21.7`, `ansible-lint==26.11.1`,
  `cryptography==50.0.2`.
- `tasks`, `templates`, `defaults` and the cases of today's `tests/apply.sh` do not change.
- The role's tests run in GitHub's CI on the pull request, not locally: Michael's decision during the
  build. Local checks need no container. No tag is pushed.

## Review focus

1. A check that fails for an image: `tests/run.sh` exits non-zero and removes its container (Task 2).
2. A YAML file in `tests/` that is not a playbook: `tests/lint.sh` fails (Task 1).
3. An image of today that is missing from the new list (Task 3).

## Task 1: The lint contract

**Depends on:** nothing

**Files:** create `tests/lint.sh`, `.ansible-lint`; modify `tests/requirements.txt`; move `tests/vars.yml`
to `tests/vars/main.yml`; modify its path in `tests/apply.sh`

- [x] **Step 1:** Copy `tests/lint.sh` (executable) and `.ansible-lint`, and set the four pins. With
  `tests/vars.yml` still in place `tests/lint.sh` fails on it.
- [x] **Step 2:** Move the variables. `tests/lint.sh` exits 0 and reports the `production` profile.
- [x] **Step 3:** With a second playbook that has `host:` for `hosts:`, `tests/lint.sh` fails. Remove it.
- [x] **Step 4:** Commit: `Lint every test playbook with the shared settings`

## Task 2: One entry point for the tests

**Depends on:** Task 1 (the pins and the variables' path)

**Files:** rename `tests/apply.sh` to `tests/run.sh` with `git mv`

**Interfaces:** `tests/run.sh <image>`, run on the host: last line `PASS: <image>` and exit 0, or non-zero.
A check that fails prints `FAIL (<image>): <reason>` and exits 1; when Docker cannot start the container,
its own error and status stand. Without an image the script prints its usage and fails.

- [x] **Step 1:** Rename, correct the usage line and name the container `ansible-role-git-<process id>`.
  For `debian:13`, before the role's cases, run `ansible-lint --strict --offline` with `/dev/null` as its
  config file.
  Nothing else in the script changes.
- [x] **Step 2:** `shellcheck` accepts it. With a wrong argument to a module in `tasks`, `debian:13` ends
  with a `FAIL` line before the role's cases, and another image goes on to them. The same mistake passes
  `tests/lint.sh`.
- [x] **Step 3:** With mode `600` expected for `/etc/gitconfig` it exits 1 with a `FAIL` line and leaves no
  container behind (run once on `debian:13`, before the decision above). Restore it. Without an argument:
  usage, non-zero.
- [x] **Step 4:** Commit: `Give the role's tests the standard name`

## Task 3: The workflow

**Depends on:** Tasks 1 and 2 (it calls both scripts)

**Files:** modify `.github/workflows/ci.yml`

- [x] **Step 1:** Copy the file and add the three images. `diff` against the file of aliases shows those
  three lines and nothing else, and every image of the old workflow is in the list.
- [x] **Step 2:** `tests/lint.sh` passes.
- [x] **Step 3:** Commit: `Run the standard CI and publish from a version tag`

## Task 4: README

**Depends on:** Tasks 1 to 3 (it names both scripts and when they run)

**Files:** modify `README.md`

- [x] **Step 1:** Use `michaelrigart.git` in the example. The Tests section names `tests/lint.sh` and
  `tests/run.sh debian:13`, and says that the checks run on pull requests, on `main` and on version tags.
- [x] **Step 2:** `MichaelRigart.` appears nowhere in `README.md`, `meta` or `tests`, and `apply.sh`
  nowhere outside `docs`. Galaxy's importer 0.4.45, in scratch, loads the role as `git` in the namespace
  `michaelrigart` without an error.
- [x] **Step 3:** Commit: `Describe the standard checks in the README`

## After the tasks

- [ ] The copied files still equal those of aliases; `tests/lint.sh` passes on the last commit; a cold
  review of the whole branch and Codex's pre-merge review approve it.
- [ ] The PR carries the table below and a link to the spec. `lint`, the five `role` jobs and `ci` are
  green, and `publish` is skipped.
- [ ] The PR is on hold until the `publish` job of `v1.0.0` in aliases is green and the copied files equal
  those on its `main`.

## Old and new

| Today | Where it runs now |
|---|---|
| Syntax check of `tests/test.yml` | `tests/lint.sh`, every playbook in `tests/` |
| `ansible-lint --strict`, all default rules | `tests/run.sh debian:13`, the same rules, offline; `tests/lint.sh` also requires the `production` profile |
| No deprecation warning in the syntax check | `tests/lint.sh`, in the linter's output too |
| `tests/apply.sh` on `ubuntu:24.04`, `debian:13`, `almalinux:9`, `almalinux:10` and `fedora:44` | `tests/run.sh`, the same cases on the same five images |
| No deprecation warning while the role runs | `tests/run.sh`, unchanged |
| ansible 14.2.0, ansible-core 2.21.7, ansible-lint 26.11.1 | ansible 14.7.0, the others unchanged, cryptography 50.0.2 pinned |
| On pull requests | the same, and on pushes to `main` and version tags |
