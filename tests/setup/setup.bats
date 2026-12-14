#!/usr/bin/env bats
# shellcheck disable=SC2016,SC2030,SC2031
# ^ SC2016: stub bodies are written into files and expand when the stub runs.
# ^ SC2030/SC2031: each @test looks like a subshell, so SETUP_* exports are
# reported as leaking or getting lost; they are deliberately per-test.
#
# Unit tests for setup.sh. Nothing here touches the real /nix, network, or sudo:
# setup.sh is sourced (its main guard keeps it inert) and the host paths it looks
# at are redirected through the SETUP_* variables.

setup() {
  REPO_DIR="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  SETUP_SH="$REPO_DIR/setup.sh"
  STUB_DIR="$BATS_TEST_TMPDIR/stub-bin"
  mkdir -p "$STUB_DIR"
}

# Create a fake executable earlier on PATH than the real one.
stub() {
  local name=$1
  shift
  {
    printf '#!/usr/bin/env bash\n'
    printf '%s\n' "$@"
  } >"$STUB_DIR/$name"
  chmod +x "$STUB_DIR/$name"
}

# Expose a real tool inside the stub directory, for tests that replace PATH
# entirely to prove setup.sh notices a missing dependency.
link_real() {
  local name
  for name in "$@"; do
    ln -sf "$(command -v "$name")" "$STUB_DIR/$name"
  done
}

# Source setup.sh in a subshell and evaluate a snippet against its functions.
in_setup() {
  run env PATH="$STUB_DIR:$PATH" bash -c "source '$SETUP_SH' >/dev/null; $1" </dev/null
}

@test "setup.sh is executable and runs under bash" {
  [ -x "$SETUP_SH" ]
  run head -1 "$SETUP_SH"
  [ "$status" -eq 0 ]
  [[ $output == *bash* ]]
}

@test "setup.sh passes shellcheck" {
  command -v shellcheck >/dev/null || skip "shellcheck not installed"
  run shellcheck "$SETUP_SH"
  [ "$status" -eq 0 ]
}

@test "sourcing setup.sh installs nothing" {
  stub curl "touch '$BATS_TEST_TMPDIR/curl-ran'"
  stub sudo "touch '$BATS_TEST_TMPDIR/sudo-ran'"
  stub devenv "touch '$BATS_TEST_TMPDIR/devenv-ran'"

  in_setup "true"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  [ ! -e "$BATS_TEST_TMPDIR/curl-ran" ]
  [ ! -e "$BATS_TEST_TMPDIR/sudo-ran" ]
  [ ! -e "$BATS_TEST_TMPDIR/devenv-ran" ]
}

# --- reporting helpers -------------------------------------------------------

@test "ok reports success in green with a checkmark" {
  in_setup 'ok "all good"'
  [ "$status" -eq 0 ]
  [[ $output == *"✓ all good"* ]]
  [[ $output == *$'\033[0;32m'* ]]
}

@test "fail reports failure in red with an X and exits non-zero" {
  in_setup 'fail "broken thing"'
  [ "$status" -eq 1 ]
  [[ $output == *"✗ broken thing"* ]]
  [[ $output == *$'\033[0;31m'* ]]
}

@test "fail writes to stderr" {
  run env PATH="$STUB_DIR:$PATH" bash -c "source '$SETUP_SH'; fail oops 2>/dev/null" </dev/null
  [ "$status" -eq 1 ]
  [ -z "$output" ]
}

@test "step announces, runs, and confirms the command" {
  in_setup 'step "do the thing" true'
  [ "$status" -eq 0 ]
  [[ $output == *"→ do the thing"* ]]
  [[ $output == *"✓ do the thing"* ]]
}

@test "step aborts with an X when the command fails" {
  in_setup 'step "do the thing" false; echo NOT_REACHED'
  [ "$status" -eq 1 ]
  [[ $output == *"✗ do the thing"* ]]
  [[ $output != *NOT_REACHED* ]]
}

@test "step forwards command output instead of capturing it" {
  in_setup 'step "noisy" bash -c "echo to-stdout; echo to-stderr >&2"'
  [ "$status" -eq 0 ]
  [[ $output == *to-stdout* ]]
  [[ $output == *to-stderr* ]]
}

# --- version comparison ------------------------------------------------------

@test "nix_semver extracts the version from nix --version output" {
  in_setup 'nix_semver "nix (Nix) 2.35.1"'
  [ "$status" -eq 0 ]
  [ "$output" = "2.35.1" ]
}

@test "nix_semver yields nothing when there is no version" {
  in_setup 'nix_semver "command not found"'
  [ -z "$output" ]
}

@test "semver_gt accepts a strictly newer candidate" {
  in_setup 'semver_gt 2.36.0 2.35.1'
  [ "$status" -eq 0 ]
}

@test "semver_gt rejects an equal version" {
  in_setup 'semver_gt 2.35.1 2.35.1'
  [ "$status" -ne 0 ]
}

@test "semver_gt rejects an older candidate (the 2.35.1 to 2.34.8 downgrade)" {
  in_setup 'semver_gt 2.34.8 2.35.1'
  [ "$status" -ne 0 ]
}

@test "semver_gt compares numerically, not lexically" {
  in_setup 'semver_gt 2.9.0 2.35.1'
  [ "$status" -ne 0 ]
  in_setup 'semver_gt 2.35.1 2.9.0'
  [ "$status" -eq 0 ]
}

@test "semver_gt rejects missing versions" {
  in_setup 'semver_gt "" 2.35.1'
  [ "$status" -ne 0 ]
  in_setup 'semver_gt 2.35.1 ""'
  [ "$status" -ne 0 ]
}

# --- host detection ----------------------------------------------------------

@test "systemd_available is false without a systemd runtime directory" {
  export SETUP_SYSTEMD_DIR="$BATS_TEST_TMPDIR/no-systemd"
  in_setup 'systemd_available'
  [ "$status" -ne 0 ]
}

@test "systemd_available is true with a systemd runtime directory and systemctl" {
  export SETUP_SYSTEMD_DIR="$BATS_TEST_TMPDIR/systemd"
  mkdir -p "$SETUP_SYSTEMD_DIR"
  stub systemctl "exit 0"
  in_setup 'systemd_available'
  [ "$status" -eq 0 ]
}

@test "nix_installer_args skips the daemon when systemd is absent" {
  export SETUP_SYSTEMD_DIR="$BATS_TEST_TMPDIR/no-systemd"
  in_setup 'nix_installer_args | tr "\n" " "'
  [ "$status" -eq 0 ]
  [[ $output == *"install linux --no-confirm --init none"* ]]
}

@test "nix_installer_args keeps the daemon when systemd is present" {
  export SETUP_SYSTEMD_DIR="$BATS_TEST_TMPDIR/systemd"
  mkdir -p "$SETUP_SYSTEMD_DIR"
  stub systemctl "exit 0"
  in_setup 'nix_installer_args | tr "\n" " "'
  [ "$status" -eq 0 ]
  [[ $output != *"--init none"* ]]
}

@test "nix_daemon_socket requires a socket, not a regular file" {
  export SETUP_NIX_ROOT="$BATS_TEST_TMPDIR/nix"
  mkdir -p "$SETUP_NIX_ROOT/var/nix/daemon-socket"
  touch "$SETUP_NIX_ROOT/var/nix/daemon-socket/socket"
  in_setup 'nix_daemon_socket'
  [ "$status" -ne 0 ]
}

@test "running_in_docker detects the .dockerenv marker" {
  export SETUP_DOCKERENV="$BATS_TEST_TMPDIR/.dockerenv"
  export SETUP_CONTAINERENV="$BATS_TEST_TMPDIR/absent-containerenv"
  export SETUP_PROC_CGROUP="$BATS_TEST_TMPDIR/absent-cgroup"
  touch "$SETUP_DOCKERENV"
  in_setup 'running_in_docker'
  [ "$status" -eq 0 ]
}

@test "running_in_docker detects a container cgroup" {
  export SETUP_DOCKERENV="$BATS_TEST_TMPDIR/absent-dockerenv"
  export SETUP_CONTAINERENV="$BATS_TEST_TMPDIR/absent-containerenv"
  export SETUP_PROC_CGROUP="$BATS_TEST_TMPDIR/cgroup"
  echo "0::/kubepods/besteffort/pod123" >"$SETUP_PROC_CGROUP"
  in_setup 'running_in_docker'
  [ "$status" -eq 0 ]
}

@test "running_in_docker is false on a plain host" {
  export SETUP_DOCKERENV="$BATS_TEST_TMPDIR/absent-dockerenv"
  export SETUP_CONTAINERENV="$BATS_TEST_TMPDIR/absent-containerenv"
  export SETUP_PROC_CGROUP="$BATS_TEST_TMPDIR/cgroup"
  echo "0::/user.slice/user-1000.slice" >"$SETUP_PROC_CGROUP"
  in_setup 'running_in_docker'
  [ "$status" -ne 0 ]
}

# --- next-step guidance ------------------------------------------------------

@test "host guidance tells the user to enter devenv shell" {
  in_setup 'print_host_next_steps'
  [ "$status" -eq 0 ]
  [[ $output == *"devenv shell"* ]]
  [[ $output == *"$REPO_DIR"* ]]
}

@test "print_rootless_docker_hint explains a missing socket" {
  export XDG_RUNTIME_DIR="$BATS_TEST_TMPDIR/xdg-run"
  mkdir -p "$XDG_RUNTIME_DIR"
  export SETUP_DOCKERENV="$BATS_TEST_TMPDIR/absent-dockerenv"
  in_setup 'print_rootless_docker_hint'
  [ "$status" -eq 0 ]
  [[ $output == *"dockerd-rootless-setuptool.sh"* ]]
  [[ $output == *"$XDG_RUNTIME_DIR/docker.sock"* ]]
}

@test "print_rootless_docker_hint is silent inside a container" {
  export SETUP_DOCKERENV="$BATS_TEST_TMPDIR/.dockerenv"
  touch "$SETUP_DOCKERENV"
  in_setup 'print_rootless_docker_hint'
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "container guidance points at an entrypoint instead of an interactive shell" {
  in_setup 'print_docker_next_steps'
  [ "$status" -eq 0 ]
  [[ $output == *"docker-entrypoint.sh"* ]]
  [[ $output == *"ENTRYPOINT"* ]]
  [[ $output == *"Do not start day-to-day work with an interactive"* ]]
}

@test "print_next_steps chooses container guidance inside a container" {
  export SETUP_DOCKERENV="$BATS_TEST_TMPDIR/.dockerenv"
  touch "$SETUP_DOCKERENV"
  in_setup 'print_next_steps'
  [ "$status" -eq 0 ]
  [[ $output == *"docker-entrypoint.sh"* ]]
}

# --- store ownership ---------------------------------------------------------

# Pretend to be another user, so every file the test created looks foreign.
stub_other_uid() {
  stub id 'case "${1:-}" in -u|-g) echo 4242 ;; *) exec /usr/bin/id "$@" ;; esac'
}

make_nix_root() {
  export SETUP_NIX_ROOT="$BATS_TEST_TMPDIR/nix"
  mkdir -p "$SETUP_NIX_ROOT/store/abc-nix-2.35.6" "$SETUP_NIX_ROOT/var/nix/db"
  touch "$SETUP_NIX_ROOT/store/abc-nix-2.35.6.lock"
}

@test "nix_path_not_owned_by_user is empty for a store the user owns" {
  make_nix_root
  in_setup 'nix_path_not_owned_by_user'
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "nix_path_not_owned_by_user reports a foreign path" {
  make_nix_root
  stub_other_uid
  in_setup 'nix_path_not_owned_by_user'
  [ "$status" -eq 0 ]
  [[ $output == "$SETUP_NIX_ROOT"* ]]
  [ "$(printf '%s\n' "$output" | wc -l)" -eq 1 ]
}

@test "nix_path_not_owned_by_user checks store locks and var, not store path contents" {
  make_nix_root
  mkdir -p "$SETUP_NIX_ROOT/store/abc-nix-2.35.6/bin"
  in_setup 'find() { printf "%s\n" "$*" >>"'"$BATS_TEST_TMPDIR"'/find-args"; }; nix_path_not_owned_by_user'
  [ "$status" -eq 0 ]
  run cat "$BATS_TEST_TMPDIR/find-args"
  [[ $output == *"$SETUP_NIX_ROOT/store -maxdepth 1 "* ]]
  [[ $output == *"$SETUP_NIX_ROOT/var ! -user"* ]]
}

@test "ensure_nix_store_writable leaves a user-owned store alone" {
  [ "$(id -u)" -ne 0 ] || skip "running as root, which short-circuits this path"
  make_nix_root
  stub sudo "touch '$BATS_TEST_TMPDIR/sudo-ran'; exit 0"
  in_setup 'SUDO=(sudo); ensure_nix_store_writable'
  [ "$status" -eq 0 ]
  [[ $output == *"Nix store is owned by"* ]]
  [ ! -e "$BATS_TEST_TMPDIR/sudo-ran" ]
}

@test "ensure_nix_store_writable chowns a store with root-owned paths" {
  [ "$(id -u)" -ne 0 ] || skip "running as root, which short-circuits this path"
  make_nix_root
  stub_other_uid
  stub sudo "printf '%s\n' \"\$*\" >'$BATS_TEST_TMPDIR/sudo-args'; exit 0"
  in_setup 'SUDO=(sudo); ensure_nix_store_writable'
  [ "$status" -eq 0 ]
  run cat "$BATS_TEST_TMPDIR/sudo-args"
  [[ $output == "chown -R 4242:4242 $SETUP_NIX_ROOT" ]]
}

@test "ensure_nix_store_writable never chowns a daemon install" {
  make_nix_root
  stub_other_uid
  stub sudo "touch '$BATS_TEST_TMPDIR/sudo-ran'; exit 0"
  in_setup 'SUDO=(sudo); nix_daemon_socket() { return 0; }; ensure_nix_store_writable'
  [ "$status" -eq 0 ]
  [ ! -e "$BATS_TEST_TMPDIR/sudo-ran" ]
}

@test "ensure_nix re-owns the store after upgrading Nix as root" {
  in_setup 'have_nix() { return 0; }
            current_nix_semver() { echo 2.35.4; }
            nixpkgs_nix_semver() { echo 2.35.6; }
            ensure_nix_store_writable() { echo CHECK_OWNER; }
            sudo_with_nix() { echo UPGRADE; }
            ensure_nix'
  [ "$status" -eq 0 ]
  run grep -E '^(CHECK_OWNER|UPGRADE)$' <<<"$output"
  [ "$output" = $'CHECK_OWNER\nUPGRADE\nCHECK_OWNER' ]
}

# --- sudo handling -----------------------------------------------------------

@test "ensure_sudo does nothing when already root" {
  stub sudo "touch '$BATS_TEST_TMPDIR/sudo-ran'; exit 0"
  in_setup 'SUDO=(); ensure_sudo'
  [ "$status" -eq 0 ]
  [ ! -e "$BATS_TEST_TMPDIR/sudo-ran" ]
}

@test "ensure_sudo accepts passwordless sudo without prompting" {
  stub sudo "exit 0"
  in_setup 'SUDO=(sudo); ensure_sudo'
  [ "$status" -eq 0 ]
  [[ $output == *"without a password prompt"* ]]
}

@test "ensure_sudo explains the missing TTY instead of hanging on a password" {
  stub sudo "exit 1"
  in_setup 'SUDO=(sudo); ensure_sudo'
  [ "$status" -eq 1 ]
  [[ $output == *"no terminal"* ]]
  [[ $output == *"docker run -it"* ]]
}

@test "ensure_sudo fails when sudo is missing entirely" {
  link_real bash
  run env PATH="$STUB_DIR" bash -c "source '$SETUP_SH'; SUDO=(sudo); ensure_sudo" </dev/null
  [ "$status" -eq 1 ]
  [[ $output == *"sudo is required"* ]]
}

@test "sudo_with_nix keeps the Nix profile on PATH for root commands" {
  stub sudo 'exec "$@"'
  in_setup 'SUDO=(sudo); sudo_with_nix printenv PATH'
  [ "$status" -eq 0 ]
  [[ $output == /nix/var/nix/profiles/default/bin:* ]]
}

# --- profile packages --------------------------------------------------------

@test "ensure_profile_pkg installs cachix when it is missing" {
  link_real bash
  stub nix 'printf "%s\n" "$*" >"$NIX_ARGS"
            printf "#!/usr/bin/env bash\nexit 0\n" >"$STUB_DIR/cachix"
            chmod +x "$STUB_DIR/cachix"'
  NIX_ARGS="$BATS_TEST_TMPDIR/nix-args"
  export NIX_ARGS STUB_DIR
  # Keep coreutils, but drop the devenv profile so its cachix is hidden.
  run env PATH="$STUB_DIR:/usr/bin:/bin" bash -c "source '$SETUP_SH' >/dev/null; load_nix() { :; }; profile_has() { return 1; }; ensure_profile_pkg cachix" </dev/null
  [ "$status" -eq 0 ]
  [[ $output == *"install cachix into the user Nix profile"* ]]
  run cat "$NIX_ARGS"
  [[ $output == *"profile add nixpkgs#cachix"* ]]
}

@test "ensure_profile_pkg upgrades cachix when it is already present" {
  stub cachix "exit 0"
  stub nix 'printf "%s\n" "$*" >"$NIX_ARGS"'
  NIX_ARGS="$BATS_TEST_TMPDIR/nix-args"
  export NIX_ARGS
  in_setup 'load_nix() { :; }; ensure_profile_pkg cachix'
  [ "$status" -eq 0 ]
  [[ $output == *"upgrade cachix to the latest nixpkgs version"* ]]
  run cat "$NIX_ARGS"
  [[ $output == *"profile upgrade cachix"* ]]
}

@test "configure_devenv_cache runs cachix use devenv as root" {
  export SETUP_SYSTEMD_DIR="$BATS_TEST_TMPDIR/no-systemd"
  stub cachix "exit 0"
  stub sudo 'printf "%s\n" "$*" >>"$SUDO_ARGS"'
  SUDO_ARGS="$BATS_TEST_TMPDIR/sudo-args"
  export SUDO_ARGS
  in_setup 'SUDO=(sudo); ensure_profile_pkg() { :; }; configure_devenv_cache'
  [ "$status" -eq 0 ]
  run cat "$SUDO_ARGS"
  [[ $output == *"$STUB_DIR/cachix use devenv"* ]]
  [[ $output != *"systemctl"* ]]
}

@test "configure_devenv_cache restarts the daemon under systemd" {
  export SETUP_SYSTEMD_DIR="$BATS_TEST_TMPDIR/systemd"
  mkdir -p "$SETUP_SYSTEMD_DIR"
  stub systemctl "exit 0"
  stub cachix "exit 0"
  stub sudo 'printf "%s\n" "$*" >>"$SUDO_ARGS"'
  SUDO_ARGS="$BATS_TEST_TMPDIR/sudo-args"
  export SUDO_ARGS
  in_setup 'SUDO=(sudo); ensure_profile_pkg() { :; }; configure_devenv_cache'
  [ "$status" -eq 0 ]
  run cat "$SUDO_ARGS"
  [ "${lines[1]}" = "systemctl restart nix-daemon.service" ]
}

# systemd is running, but Nix is a single-user install with no daemon unit.
stub_systemd_without_nix_daemon() {
  export SETUP_SYSTEMD_DIR="$BATS_TEST_TMPDIR/systemd"
  mkdir -p "$SETUP_SYSTEMD_DIR"
  stub systemctl 'case "${1:-}" in
                    cat) echo "No files found for nix-daemon.service." >&2; exit 1 ;;
                    restart) echo "Unit nix-daemon.service not found." >&2; exit 5 ;;
                  esac'
}

@test "nix_daemon_unit_available is false on systemd without nix-daemon.service" {
  stub_systemd_without_nix_daemon
  in_setup 'nix_daemon_unit_available'
  [ "$status" -ne 0 ]
}

@test "configure_devenv_cache skips the restart on systemd without nix-daemon.service" {
  stub_systemd_without_nix_daemon
  stub cachix "exit 0"
  stub sudo 'printf "%s\n" "$*" >>"$SUDO_ARGS"; [[ ${1:-} == systemctl ]] && exec "$@"; exit 0'
  SUDO_ARGS="$BATS_TEST_TMPDIR/sudo-args"
  export SUDO_ARGS
  in_setup 'SUDO=(sudo); ensure_profile_pkg() { :; }; configure_devenv_cache; echo REACHED'
  [ "$status" -eq 0 ]
  [[ $output == *REACHED* ]]
  [[ $output != *"restart nix-daemon"* ]]
  run cat "$SUDO_ARGS"
  [[ $output != *systemctl* ]]
}

@test "ensure_flakes skips the restart on systemd without nix-daemon.service" {
  stub_systemd_without_nix_daemon
  stub sudo 'printf "%s\n" "$*" >>"$SUDO_ARGS"; cat >/dev/null; exit 0'
  SUDO_ARGS="$BATS_TEST_TMPDIR/sudo-args"
  export SUDO_ARGS
  in_setup 'SUDO=(sudo); have_flakes() { return 1; }; ensure_flakes'
  [ "$status" -eq 0 ]
  [[ $output == *"enabled Nix flakes"* ]]
  run cat "$SUDO_ARGS"
  [[ $output == *"tee -a /etc/nix/nix.custom.conf"* ]]
  [[ $output != *systemctl* ]]
}

@test "ensure_flakes restarts nix-daemon.service when the unit exists" {
  export SETUP_SYSTEMD_DIR="$BATS_TEST_TMPDIR/systemd"
  mkdir -p "$SETUP_SYSTEMD_DIR"
  stub systemctl "exit 0"
  stub sudo 'printf "%s\n" "$*" >>"$SUDO_ARGS"; cat >/dev/null; exit 0'
  SUDO_ARGS="$BATS_TEST_TMPDIR/sudo-args"
  export SUDO_ARGS
  in_setup 'SUDO=(sudo); have_flakes() { return 1; }; ensure_flakes'
  [ "$status" -eq 0 ]
  run cat "$SUDO_ARGS"
  [ "${lines[1]}" = "systemctl restart nix-daemon.service" ]
}

@test "ensure_devenv installs from the locked devenv rev" {
  link_real bash jq
  stub nix 'printf "%s\n" "$*" >"$NIX_ARGS"
            printf "#!/usr/bin/env bash\nexit 0\n" >"$STUB_DIR/devenv"
            chmod +x "$STUB_DIR/devenv"'
  NIX_ARGS="$BATS_TEST_TMPDIR/nix-args"
  export NIX_ARGS STUB_DIR
  rev=$(jq -r '.nodes.devenv.locked.rev' "$REPO_DIR/devenv.lock")
  run env PATH="$STUB_DIR:/usr/bin:/bin" bash -c "source '$SETUP_SH' >/dev/null; load_nix() { :; }; profile_has() { return 1; }; ensure_devenv" </dev/null
  [ "$status" -eq 0 ]
  [[ $output == *"install devenv from locked rev"* ]]
  run cat "$NIX_ARGS"
  [[ $output == *"profile add github:cachix/devenv/${rev}"* ]]
}

@test "ensure_devenv ensures jq before reading the lock" {
  link_real bash jq
  stub nix 'printf "%s\n" "$*" >"$NIX_ARGS"
            printf "#!/usr/bin/env bash\nexit 0\n" >"$STUB_DIR/devenv"
            chmod +x "$STUB_DIR/devenv"'
  NIX_ARGS="$BATS_TEST_TMPDIR/nix-args"
  CALLS="$BATS_TEST_TMPDIR/calls"
  export NIX_ARGS STUB_DIR CALLS
  # Record what ensure_devenv asks for first; the lock read needs jq on PATH.
  run env PATH="$STUB_DIR:/usr/bin:/bin" bash -c "source '$SETUP_SH' >/dev/null; load_nix() { :; }; profile_has() { return 1; }; ensure_profile_pkg() { printf '%s\n' \"\$1\" >>\"\$CALLS\"; }; ensure_devenv" </dev/null
  [ "$status" -eq 0 ]
  [ "$(head -1 "$CALLS")" = jq ]
}

@test "print_notice does not promise Home Manager" {
  in_setup 'print_notice'
  [ "$status" -eq 0 ]
  [[ $output != *"Home Manager"* ]]
  [[ $output == *"will not be added to Nix trusted-users"* ]]
}

@test "print_notice mentions rootless Docker" {
  in_setup 'print_notice'
  [ "$status" -eq 0 ]
  [[ $output == *"rootless Docker"* ]]
}

# --- entrypoint --------------------------------------------------------------

@test "main refuses to run on a non-Linux host" {
  stub uname "echo Darwin"
  run env PATH="$STUB_DIR:$PATH" bash "$SETUP_SH" </dev/null
  [ "$status" -eq 1 ]
  [[ $output == *"supports Linux only"* ]]
}

@test "main accepts a non-x86_64 Linux host" {
  stub uname 'case "${1:-}" in -m) echo aarch64 ;; *) echo Linux ;; esac'
  stub sudo "exit 0"
  link_real bash cat
  run env PATH="$STUB_DIR" bash "$SETUP_SH" </dev/null
  [[ $output != *"Unsupported architecture"* ]]
  [[ $output == *"curl is required"* ]]
}

@test "main configures the devenv cache before installing devenv" {
  stub uname "echo Linux"
  stub curl "exit 0"
  stub git "exit 0"
  stub devenv "exit 0"
  in_setup 'ensure_sudo() { :; }; ensure_nix() { :; }; ensure_nix_store_writable() { :; }
            load_nix() { :; }; ensure_flakes() { :; }
            configure_devenv_cache() { echo CACHE; }; ensure_devenv() { echo DEVENV; }
            step() { echo "STEP $1"; }; print_next_steps() { :; }
            main'
  [ "$status" -eq 0 ]
  run grep -E '^(CACHE|DEVENV)$' <<<"$output"
  [ "$output" = $'CACHE\nDEVENV' ]
}

@test "main requires curl before touching the network" {
  stub uname "echo Linux"
  stub sudo "exit 0"
  link_real bash cat
  run env PATH="$STUB_DIR" bash "$SETUP_SH" </dev/null
  [ "$status" -eq 1 ]
  [[ $output == *"curl is required"* ]]
}
