# Bring the git role up to date with current Ansible

**Status:** In progress
**Sign-off:** pending
**Size:** about 210 lines of non-test code (added plus deleted), plus about 80 lines of tests. It rests
on a scratch version of the role that passes the linter and the test script below, and one workflow of
about 50 lines.

## Summary

- **Goal.** The git role works on current systems with ansible 14.2 / ansible-core 2.21, and its
  variables and behaviour stay as they are.
- **Done when.** It installs and configures git on Ubuntu 24.04 and Debian 13, passes the syntax check
  and `ansible-lint` without deprecation warnings, and a GitHub Actions workflow checks this on every PR.
- **EL 9, EL 10 and Fedora stay supported.** Version pinning there starts to work.
- **CI also applies the role** in containers of five systems, beyond the two checks asked for.
- **Fedora is tested on 44, not 45.** Fedora 45 has Python 3.15, which ansible-core 2.21 cannot run on.
- **Four pinned dependencies and five system images,** in CI only.
- **No tag and no Galaxy release.** The merge reaches everyone who installs from `master`.

## Mandate

- **Goal.** Make the role correct on current systems with ansible 14.2 / ansible-core 2.21, keeping its
  public variables and behaviour except where Ansible or the system forces a change.
- **Done when.**
  1. `tests/apply.sh` passes on `ubuntu:24.04`, `debian:13`, `almalinux:9`, `almalinux:10` and
     `fedora:44`: every case under Tests.
  2. `ansible-playbook --syntax-check` on `tests/test.yml` and `ansible-lint --strict` exit 0, and
     Ansible prints no `[DEPRECATION WARNING]`. The Python notice under Risks is not one of these.
  3. A GitHub Actions workflow runs 1 and 2 on every pull request and is green on this PR.
  4. The README names each forced change and the supported systems.
- **May touch.** Only the repository `michaelrigart/ansible-role-git`, on `feat/modernize`. Not
  `master`, not the forge's settings, not the sibling role repositories.
- **Increments.** One.
- **Dependencies.** CI only; the role itself gains none. Each was looked up at its registry, is the
  intended project and is more than seven days old:
  - `ansible` 14.2.0, https://pypi.org/project/ansible/ (brings the Docker connection plugin)
  - `ansible-core` 2.21.7, https://pypi.org/project/ansible-core/
  - `ansible-lint` 26.11.1, https://pypi.org/project/ansible-lint/
  - `actions/checkout` v7.0.1 (`3d3c42e5aac5ba805825da76410c181273ba90b1`),
    https://github.com/actions/checkout
  - `actions/setup-python` v7.1.0 (`6d4fd22b20465ccc0f7354476588e8df7c9ca0e0`),
    https://github.com/actions/setup-python
  - Docker Hub images `ubuntu:24.04`, `debian:13`, `almalinux:9`, `almalinux:10` and `fedora:44`, with
    packages from their own archives. These follow the tag, not a digest.
- **Pre-authorised actions.** None.
- **Decisions I expect to make without you.**
  1. The linter reports something new: I change the code. I silence a rule only where it is wrong for
     this role, on that one line, with the reason in the PR.
  2. CI behaves differently from the local run: I change the workflow or the test script, never what
     the role does.
  3. A system image or its package archive is broken on the day: I retry; if it stays broken I leave
     that system out of the matrix only if it is not Ubuntu 24.04 or Debian 13, and name it in the PR.
  4. GitHub Actions is disabled for the repository: I park the switch for you and open the PR with CI
     marked as not run.

## What is there now

Checked on 2026-12-24 in containers with ansible-core 2.21.7.

- The role does not parse: `include:` is gone.
- With that fixed, the first task fails: an empty `git_pkg_version` is `None`, and a condition must
  now be a boolean.
- With that fixed, both templates fail: they call `iteritems()`, which Python 3 does not have.
- `apt` no longer accepts `state: installed`, which is the role's default.
- `git_pkg_version` never worked on EL: `git=<version>` is not a package there, `git-<version>` is.
- `ansible_os_family` works but is deprecated and goes in ansible-core 2.24.
- `ansible-lint` and the syntax check do not see the second and third fault. A copy of the role with
  both put back passed the two checks.
- `tests/test.yml` names the role `../../ansible-role-git`. In a checkout with another folder name that
  is another copy of the role, or none.
- There is no CI.

## Design

**Role files**

- `tasks/main.yml`: two named `ansible.builtin.import_tasks`, with the tags `package` and
  `configuration` as today. Not `include_tasks`: the tag would then apply to the include alone, and
  `--tags package` would run nothing in the file.
- `tasks/package.yml`: the same four tasks.
  - `ansible.builtin.apt`, and `ansible.builtin.dnf` in place of `yum`, which is now only a redirect to it.
  - Conditions use `ansible_facts['os_family']` and `git_pkg_version is truthy` / `is falsy`, which
    accept an omitted, empty or null version as before.
  - `apt` gets `present` when `git_pkg_state` is `installed`; any other value passes unchanged. `dnf`
    still accepts `installed` itself.
  - The EL task asks for `git-{{ git_pkg_version }}`.
- `tasks/configuration.yml`: `ansible.builtin.template`, mode `"0644"`, `loop` over `git_users`.
- `templates/*.j2`: `items()` in place of `iteritems()`; the rendered files stay the same.
- `defaults/main.yml`: `git_pkg_state: present`.
- `meta/main.yml`: `galaxy_tags` in place of `categories`; `min_ansible_version: "2.21"`; platforms
  Ubuntu `noble`, Debian `trixie`, EL `9` and `10`, Fedora `all`; `role_name: git`, the name Galaxy
  already derives, because the linter otherwise takes it from the folder and fails in a worktree.

**Workflow** `.github/workflows/ci.yml`, on `pull_request`, with read-only `contents` permission and
both actions pinned to the commit ids above

- Job `lint`: the syntax check, failing on a printed `DEPRECATION WARNING`, then
  `ansible-lint --strict`.
- Job `apply`: `tests/apply.sh <image>`, one job per image, each finishing when another fails.
- Both install `tests/requirements.txt`, which holds the three Python pins.

**README:** the accepted values of the variables, the supported systems, how to run the checks, and the
changes below.

## Changes a user can notice

| Change | Forced by |
|---|---|
| ansible-core 2.21 is the oldest version tested and named; Ansible 2.2 no longer works | `include:` removed |
| The default of `git_pkg_state` is `present`; `installed` still works and means the same | `apt` |
| Systems with a Python older than 3.9 no longer work: EL 8, Debian 10, Ubuntu 20.04 and older | ansible-core 2.21 |
| `git_pkg_version` works on EL and Fedora, as `<version>` or `<version>-<release>` | it never did |
| Task names start with a capital letter | `ansible-lint` |

## Tests

`tests/test.yml` applies the role from the checkout it sits in. `tests/apply.sh <image>` starts a
container, installs Python, creates a user, and applies the role with `tests/vars.yml` (a global
section, a `[url "…"]` section, one user). It fails on any `DEPRECATION WARNING`. Cases:

1. A first run on a system without git succeeds.
2. A second run changes nothing.
3. A run with `git_pkg_state=installed` succeeds and changes nothing.
4. A run with `git_pkg_version` set to the installed version succeeds and changes nothing.
5. `git config` reads back the global value, the `url` value and the user's value.
6. The user's file belongs to that user and group, mode 644.

In the scratch version all six pass on the five images. Putting back `iteritems()`, the bare
`git_pkg_version` condition or `git=<version>` on EL each makes the script fail.

## Rejected alternatives

- Syntax check and lint only: they pass on a role that cannot run.
- Molecule: a new framework with its own dependencies, for what one short script does.
- Ubuntu and Debian only: the EL and Fedora part needs little, and dropping it breaks its users.
- A new option for a home directory outside `/home`: not asked for. `git_users` keeps writing to
  `/home/<username>/.gitconfig`.

## Risks

- **People on old Ansible or an old system who install from `master`** break at the merge. The README says so,
  and the last commit before the change stays available by its id.
- **ansible-core's own notice.** With the newest `cryptography`, Python prints a
  `CryptographyDeprecationWarning` from ansible-core's code. It is not about the role and not in
  Ansible's `[DEPRECATION WARNING]` form, so the checks ignore it.
- **Pins age.** A Fedora release leaves support after about a year, and its job then fails until the tag
  is raised together with Ansible.
