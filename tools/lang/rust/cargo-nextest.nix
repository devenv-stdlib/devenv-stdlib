# cargo-nextest: the next-generation test runner for Rust. nixpkgs attr
# `cargo-nextest` ships the `cargo-nextest` binary, which cargo exposes as
# `cargo nextest`.
{
  name = "cargo-nextest";
  category = "lang.rust";
  description = "cargo-nextest, the next-generation Rust test runner (`cargo nextest`)";
  install = {
    kind = "nix";
    attr = "cargo-nextest";
  };
  # Devenv task: `devenv tasks run cargo-nextest:run`.
  tasks.run = {
    exec = "cargo nextest run";
  };
}
