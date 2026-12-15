# when inherits nix category policy (languages.nix.enable or override).
_: {
  path = [
    "nix"
    "debtmap"
  ];
  description = "debtmap nix language id when Nix is available.";
  project.stdlib.lang.nix.debtmap = [ "nix" ];
}
