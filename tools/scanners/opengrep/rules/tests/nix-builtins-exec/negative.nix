# Negative fixture for nix-builtins-exec: a derivation runs the command in the
# sandbox instead of during evaluation.
{ pkgs, ... }: pkgs.runCommand "hello" { } "echo hello > $out"
