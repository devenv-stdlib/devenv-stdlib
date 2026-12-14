# mold is a fast ELF linker. Upstream devenv owns the wiring:
# languages.rust.mold.enable installs mold and points the host target's linker
# at clang with -fuse-ld=mold. This preset exposes that as rust.mold.
# Opt-in and Linux only: mold does not link Mach-O, so macOS keeps it off.
_: {
  path = [
    "rust"
    "mold"
  ];
  description = "mold linker for Rust builds on Linux.";
  # A module, not a project payload: the option name never depends on the
  # preset decision or on config values, only its value does, so reading the
  # realized decision cannot recurse through the definition being read. The
  # framework pins devenv 2.4.0 (require_version), which declares
  # languages.rust.mold.enable.
  module =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      # Priority 1250 is weaker than any definition (plain 100, mkDefault
      # 1000) and stronger than the option default (1500), so a consumer can
      # still opt out by setting languages.rust.mold.enable directly.
      languages.rust.mold.enable = lib.mkOverride 1250 (
        (config.presets.rust.mold.result.applied or false) && (pkgs.stdenv.hostPlatform.isLinux or false)
      );
    };
}
