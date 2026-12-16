# Positive fixture for shell-chmod-world-writable: world-writable mode.
{ pkgs }:
pkgs.writeShellScript "unsafe" ''
  chmod 777 /tmp/shared
''
