# Positive fixture for nix-getenv-interpolation: the evaluating host's
# environment is spliced into a string.
_: "token=${builtins.getEnv "TOKEN"}"
