Ansible Git Role
================

An ansible role for installing and configuring git.

For more information on Git, [visit the Git website](http://git-scm.com/)

Requirements
------------

ansible-core 2.21 or newer. The role is tested on:

- Ubuntu 24.04
- Debian 13
- EL 9 and 10 (AlmaLinux)
- Fedora 44

ansible-core 2.21 cannot manage Fedora 45, which has Python 3.15.

Role Variables
--------------

```yaml
git_pkg_state: indicates the package state; Allowed setting: present (default), latest. The older name installed still works and means present
git_pkg_version: specify the specific package version you wish to install, as the package manager writes it. When specifying a version, the state variable is ignored. When omitting the variable or leaving it empty it will install the package as specified by the state variable
git_config: customise the global gitconfig through the git_config dict
git_users: define all git users and customise their gitconfig
```

View the default vars - defaults/main.yml - for a more detailed example.

When a newer git is already installed, `git_pkg_version` moves it down to the given version on EL and
Fedora. On Debian and Ubuntu the role fails instead.

Example Playbook
-------------------------

```yaml
- hosts: servers
  roles:
     - { role: michaelrigart.git, become: true }
```

Tests
-----

```shell
pip install -r tests/requirements.txt
tests/lint.sh
tests/run.sh debian:13
```

The last command needs Docker. It applies the role in a new container of the given image and checks the
result. For `debian:13` it first runs `ansible-lint` with all default rules, because `.ansible-lint` leaves
some out. These checks run on every pull request, on `main` and on version tags, with the last one on every
system listed above.

Upgrading from the version for Ansible 2.2
------------------------------------------

- The role needs a current Ansible: 2.21 is the oldest version it is tested with.
- Systems with a Python older than 3.9 no longer work, because Ansible itself needs it. That includes EL 8,
  Debian 10, Ubuntu 20.04 and anything older.
- The default of `git_pkg_state` is now `present`. It does the same as `installed`, which still works.
- `git_pkg_version` now works on EL and Fedora, as `<version>` or `<version>-<release>`, and can also move
  git down to an older version.
- Task names now start with a capital letter, which matters if you use `--start-at-task`.

To stay on the old version, install commit `641cc57f271b020a32b35008bd1c00e2ff0059b7`.

License
-------

GPLv3

Author Information
------------------

Michaël Rigart <michael@netronix.be>
