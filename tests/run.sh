#!/usr/bin/env bash
set -euo pipefail

image=${1:?usage: tests/run.sh <image>}
tests=$(cd "$(dirname "$0")" && pwd)
container=$(docker run --detach --rm --name "ansible-role-git-$$" "$image" sleep infinity)
trap 'docker rm --force "$container" >/dev/null' EXIT

in_container() { docker exec "$container" "$@"; }

fail() {
  echo "FAIL ($image): $1"
  exit 1
}

remove_git() { in_container "${remove[@]}" >/dev/null 2>&1 || fail "git could not be removed"; }

prepare() { in_container sh -c "$1" || fail "the container could not be prepared"; }

play() {
  ANSIBLE_PIPELINING=true ansible-playbook --inventory "$container," --connection community.docker.docker \
    --extra-vars ansible_become=false --extra-vars "@$tests/vars/main.yml" "$@" "$tests/test.yml" 2>&1
}

run() {
  local status=0
  echo "== ${*:-defaults}"
  output=$(play "$@") || status=$?
  echo "$output"
  if grep --quiet 'DEPRECATION WARNING' <<<"$output"; then fail "deprecation warning"; fi
  return "$status"
}

apply() {
  run "$@" || fail "the role failed"
}

apply_unchanged() {
  apply "$@"
  grep --quiet 'changed=0 ' <<<"$output" || fail "a repeated run changed something"
}

expect() {
  local expected=$1 actual
  shift
  actual=$(in_container "$@") || true
  [[ $actual == "$expected" ]] || fail "'$*' gave '$actual', expected '$expected'"
}

if [[ $image == debian:13 ]]; then
  (cd "$tests/.." && ansible-lint --strict --offline --config-file /dev/null) || fail "the default lint rules found a problem"
fi

if in_container sh -c 'command -v apt-get' >/dev/null; then
  manager=apt
  remove=(apt-get purge -y git)
  prepare 'apt-get update -qq && apt-get install -y -qq python3 >/dev/null'
  installed=(dpkg-query --show --showformat "\${Version}" git)
  offered=$(in_container apt-cache madison git | awk '{print $3}') || fail "no list of git versions"
else
  manager=dnf
  remove=(dnf remove -y git)
  prepare 'command -v python3 >/dev/null || dnf install -y -q python3'
  installed=(rpm --query --queryformat '%{VERSION}-%{RELEASE}' git)
  offered=$(in_container dnf --quiet repoquery --queryformat '%{version}-%{release}\n' git) || fail "no list of git versions"
fi
offered=$(sed '/^$/d' <<<"$offered" | sort --version-sort --unique)
oldest=$(head -n 1 <<<"$offered")
newest=$(tail -n 1 <<<"$offered")
[[ -n $newest ]] || fail "no git version on offer"
echo "git on offer: $oldest to $newest"
prepare 'useradd --create-home alice'

apply
expect "$newest" "${installed[@]}"
expect auto git config --system --get color.ui
expect git@github.com: git config --system --get url.https://github.com/.insteadOf
expect alice@example.org git config --file /home/alice/.gitconfig --get user.email
expect "root root 644" stat --format '%U %G %a' /etc/gitconfig
expect "alice alice 644" stat --format '%U %G %a' /home/alice/.gitconfig

remove_git
apply --tags package --extra-vars git_pkg_state=installed
expect "$newest" "${installed[@]}"

remove_git
apply --tags package --extra-vars "git_pkg_version=$oldest" --extra-vars git_pkg_state=latest
expect "$oldest" "${installed[@]}"
apply_unchanged --tags package --extra-vars "git_pkg_version=$oldest" --extra-vars git_pkg_state=latest

apply_unchanged
apply_unchanged --extra-vars git_pkg_state=installed

apply --tags package --extra-vars git_pkg_state=latest
expect "$newest" "${installed[@]}"

if [[ $manager == dnf ]]; then
  apply --tags package --extra-vars "git_pkg_version=$oldest"
  expect "$oldest" "${installed[@]}"
fi

apply --tags configuration --extra-vars '{"git_config": {"color": {"ui": "never"}}}'
expect never git config --system --get color.ui

if run --tags package --extra-vars git_pkg_version=0.0.0-0; then
  fail "a version that does not exist was accepted"
fi
grep --quiet 'git[=-]0\.0\.0-0' <<<"$output" || fail "the run failed for another reason than the version"
echo "PASS: $image"
