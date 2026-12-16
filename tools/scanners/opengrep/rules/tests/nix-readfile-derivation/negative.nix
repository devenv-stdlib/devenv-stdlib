# Negative fixture for nix-readfile-derivation: reading a source file is not
# import-from-derivation.
_: builtins.readFile ./negative-data.txt
