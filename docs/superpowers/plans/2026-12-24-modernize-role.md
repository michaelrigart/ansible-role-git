# Bring the git role up to date: implementation plan

> **For agentic workers:** the line's own session does these tasks itself, in order (`plan-run`: small and
> tightly coupled). Steps use checkbox (`- [ ]`) syntax for tracking.

**Status:** Implemented, https://github.com/michaelrigart/ansible-role-git/pull/1

**Goal:** the git role works on current systems with ansible 14.2 / ansible-core 2.21, proven by a
container test and a workflow on every PR.

**Architecture:** the role keeps its four package tasks, two configuration tasks and two templates; only
their syntax and the EL pin change. One shell script applies the role to a throwaway container and checks
the result; the workflow runs that script, the syntax check and the linter.

**Tech stack:** Ansible, Bash, Docker, GitHub Actions.

**Spec:** `docs/superpowers/specs/2026-12-24-modernize-role-design.md`. Its Design, Changes and Tests
sections hold the exact values; this plan does not repeat them.

## Global constraints

- Pins, exactly: `ansible==14.2.0`, `ansible-core==2.21.7`, `ansible-lint==26.11.1`,
  `actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1` (v7.0.1),
  `actions/setup-python@6d4fd22b20465ccc0f7354476588e8df7c9ca0e0` (v7.1.0).
- Images, exactly: `ubuntu:24.04`, `debian:13`, `almalinux:9`, `almalinux:10`, `fedora:44`.
- No change outside this repository. `LICENSE`, `tests/inventory` and the variables' names stay as they are.
- No explanatory comments in the code, except the version beside a pinned action and the one `noqa`.
- Local runs use a virtual environment outside the repository with the three Python pins. The container
  test needs the Docker socket, so it runs outside the sandbox.

## Review focus

Inputs the spec implies and `tests/apply.sh` does not exercise, most likely first. Task 1, step 6 checks
each by hand.

1. The README example, with no `git_config` and no `git_users`: succeeds, and a second run changes nothing.
2. `--tags configuration` alone: runs the two configuration tasks and no package task.
3. `git_pkg_version` as an unquoted number (`2.43`): is treated as a version, not as empty.
4. `--check` on a machine without git: succeeds and installs nothing.

---

### Task 1: the container test and the repaired role

**Depends on:** nothing.

**Files:**
- Create: `tests/apply.sh` (executable), `tests/vars.yml`, `tests/requirements.txt`
- Modify: `tests/test.yml`, `tasks/main.yml`, `tasks/package.yml`, `tasks/configuration.yml`,
  `templates/global_gitconfig.j2`, `templates/user_gitconfig.j2`, `defaults/main.yml`, `meta/main.yml`

**Produces:** `tests/apply.sh <image>`: exit 0 and a last line `PASS: <image>`, or exit 1 with
`FAIL (<image>): <reason>`. `tests/requirements.txt`: the three Python pins. Task 2 uses both.

- [x] **Step 1: write the test.** `tests/test.yml` is one named play on `all` with `become: true` and the
  role `"{{ playbook_dir }}/.."`, with `# noqa: role-name[path]` on that line. `tests/vars.yml` holds
  `color.ui: auto`, `url "https://github.com/"` with `insteadOf: "git@github.com:"`, and the user `alice`
  (group `alice`) with `user.email: alice@example.org`. `tests/apply.sh`:
  - starts the image with `sleep infinity` and removes the container on exit;
  - prepares it: `apt-get update` and `python3` on `apt` systems, `python3` where it is missing on `dnf`
    systems, and the user `alice` with a home directory;
  - runs the playbook, stderr included in the captured output, with the connection
    `community.docker.docker`, `ANSIBLE_PIPELINING=true`, `ansible_become=false` (the images have no
    `sudo`) and `tests/vars.yml`;
  - reads the versions on offer from `apt-cache madison git` or `dnf repoquery git`, sorted by version, and
    fails when there are none;
  - removes git with `apt-get purge` or `dnf remove`;
  - fails every run, case 7 included, whose output holds `DEPRECATION WARNING`;
  - runs the spec's seven cases in order; cases 2, 3, 5, 6 and 7 use `--tags package`, and case 3 also
    sets `git_pkg_state=latest`, because a given version overrides the state;
  - in case 7 requires `git=0.0.0-0` or `git-0.0.0-0` in the failed run's output;
  - prints a `FAIL` line for every way it can fail after the container has started, a failed lookup
    included.
- [x] **Step 2: see it fail.** Run `tests/apply.sh debian:13` against the unchanged role. Expected: exit 1,
  `FAIL (debian:13): the role failed`, with "The 'ansible.builtin.include' action plugin has been removed".
- [x] **Step 3: repair the role** as the spec's Design section says, file by file.
- [x] **Step 4: see it pass.** `shellcheck tests/apply.sh` prints nothing. Run `tests/apply.sh` on the five
  images in parallel. Expected: `PASS` five times.
  Then break a copy of the role outside the repository in four ways, one at a time, on `ubuntu:24.04`:
  `ansible_os_family` in one condition, the version tasks skipped when the state is `latest`, `installed`
  skipped, and `installed` treated as `latest`. Expected: `FAIL` each time, the first for a deprecation
  warning.
- [x] **Step 5: syntax and lint.** `ansible-playbook --inventory tests/inventory --syntax-check
  tests/test.yml` exits 0 without `DEPRECATION WARNING`, and `ansible-lint --strict` reports 0 failures and
  0 warnings. `rg '^git_pkg_state: present$' defaults/main.yml` finds the new default, which no run can
  tell from the old one.
- [x] **Step 6: check the review focus by hand** in one `debian:13` container (1, 3 and 4) and with
  `--list-tasks --tags configuration` (2). Expected: as listed there. For 3 the run fails, with `apt` naming
  `git=2.43`.
- [x] **Step 7: commit** as two commits: "Add a test that applies the role in a container", then "Bring the
  role up to date with ansible-core 2.21".

### Task 2: the workflow

**Depends on:** task 1 (`tests/apply.sh`, `tests/requirements.txt`).

**Files:** create `.github/workflows/ci.yml`.

- [x] **Step 1: write it.** Name `CI`, on `pull_request`, `permissions: contents: read`, and `bash` as the
  default shell, because only then does GitHub set `pipefail`. Both jobs run on `ubuntu-24.04`, check out
  with `persist-credentials: false`, set up Python 3.13 and install `tests/requirements.txt`.
  - `lint`: the syntax check, with its stdout and stderr (`2>&1`) also in `$RUNNER_TEMP/syntax.log`; the
    step fails when that file holds `DEPRECATION WARNING`. Then `ansible-lint --strict`.
  - `apply`: a matrix over the five images with `fail-fast: false`, running `tests/apply.sh` on the image.
- [x] **Step 2: check it.** `ansible-lint --strict` still reports 0 failures (it reads the workflow too). Run
  the syntax step's script locally with `bash --noprofile --norc -eo pipefail`, three times: as it is
  (exit 0), with an `ansible-playbook` in front of the real one that also prints a
  `[DEPRECATION WARNING]` line on stderr (exit 1), and with a playbook that does not parse (exit not 0).
- [x] **Step 3: commit**, "Check the role on every pull request". The real run is the one on the PR.

### Task 3: the README

**Depends on:** tasks 1 and 2, for the facts it states; it reads nothing they create.

**Files:** modify `README.md`.

- [x] **Step 1: write it.**
  - Role variables: `git_pkg_state` is `present` (default) or `latest`, and `installed` still means
    `present`; `git_pkg_version` takes `<version>` as the package manager writes it, overrides the state, and
    moves git down to an older version on EL and Fedora but not on Debian and Ubuntu.
  - Requirements: ansible-core 2.21; tested on Ubuntu 24.04, Debian 13, EL 9 and 10 (AlmaLinux) and
    Fedora 44; Fedora 45 needs a newer Ansible, because of Python 3.15.
  - Tests: how to install `tests/requirements.txt` and run the three checks.
  - Upgrading: the rows of the spec's "Changes a user can notice".
- [x] **Step 2: check it.** Every row of that table is in the README, and the commands under Tests run as
  written.
- [x] **Step 3: commit**, "Describe the supported systems and what changed".

### Finish

- [ ] The five container runs, the syntax check and the linter once more on the last code commit.
- [ ] `change-facts origin/master...HEAD` against the spec's size; `sp-architect` reviews the whole branch.
- [ ] Codex's pre-merge review of the full range, then the PR.
- [ ] Once the PR's URL is known, one commit sets the spec and this plan to `Implemented` with that URL. A
  fresh Codex review covers the full range with it.
- [ ] `gh pr checks` on that last commit: the `lint` job and all five `apply` jobs passed. A failure is fixed
  and reviewed again. The only exceptions are the spec's decisions 3 and 4, named in the PR.
