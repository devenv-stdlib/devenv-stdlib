# Negative fixture for shell-chmod-world-writable: owner and group only.
{ pkgs }:
pkgs.writeShellScript "safe" ''
  chmod 750 /tmp/shared
''
