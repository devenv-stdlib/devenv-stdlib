# cargo-binstall: install Cargo binaries from prebuilt artifacts instead of
# compiling them from source.
{
  name = "cargo-binstall";
  category = "lang.rust";
  description = "cargo-binstall, install Cargo binaries from prebuilt artifacts (`cargo binstall`)";
  install = {
    kind = "nix";
    attr = "cargo-binstall";
  };
}
