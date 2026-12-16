# Positive fixture for nix-builtins-exec: a command runs during evaluation.
_:
builtins.exec [
  "echo"
  "unsafe"
]
