# Prefix tests shared by unused-category and unrelated-participation checks.
{ lib }:
{
  # List attrpath prefix: [ "python" "lint" ] covers [ "python" "lint" "ruff" ].
  pathHasPrefix =
    prefix: path:
    let
      plen = builtins.length prefix;
    in
    builtins.length path >= plen && lib.take plen path == prefix;

  # Dotted category prefix: lang.python covers lang.python and lang.python.*.
  categoryHasPrefix = prefix: category: category == prefix || lib.hasPrefix "${prefix}." category;
}
