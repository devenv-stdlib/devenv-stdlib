# Positive fixture for nix-readfile-derivation: reading a derivation output
# forces a build during evaluation.
{ pkgs }: builtins.readFile (pkgs.runCommand "generated" { } "echo hi > $out")
