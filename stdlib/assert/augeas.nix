# Augeas config-assert helpers (#305): the augtool transform / command text
# and a parser for its `print` output.
#
# Augeas comes from nixpkgs (`augeas`, i.e. augtool) only. There is no
# NixOS/devenv `services.augeas` module: config asserts are pure eval-time
# checks, not a host service.
#
# Every invocation is rooted at the project root: the caller passes `root`
# (the project root, or its store mirror under IFD) and the command text
# includes nothing that would let augtool fall back to the host `/`. Stock
# lens names only; a path to a custom `.lns` file is rejected (custom lenses
# are #310).
{ lib }:
let
  # One Augeas path/string argument: double-quoted, backslash-escaped.
  quote = s: "\"${lib.replaceStrings [ "\\" "\"" ] [ "\\\\" "\\\"" ] s}\"";

  # A lens argument is a stock lens name such as Nginx.lns, not a path to a
  # custom .lns file.
  lensIsStock = lens: builtins.match "[A-Za-z0-9_]+(\\.[A-Za-z0-9_]+)*\\.lns" lens != null;

  # `-t` transform for one file, relative to the project root.
  transform =
    { lens, path }:
    "${lens} incl ${quote ("/" + lib.removePrefix "/" path)}";

  # Commands for `augtool -f`: print the file subtree, then any load errors.
  # Path arguments stay quoted so a project path with spaces works.
  commands =
    { path }:
    ''
      print ${quote ("/files/" + lib.removePrefix "/" path)}
      errors
    '';

  # The derivation body that loads one file through a stock lens with the
  # project root as the Augeas root. Writes $out/tree (the `print` text) or,
  # when augtool reports an error, $out/error with its diagnostics: augtool
  # exits 0 even on a bad lens or a parse failure, so the output is inspected.
  script =
    {
      augtool,
      root,
      lens,
      path,
    }:
    ''
      mkdir -p "$out"
      # CFG-14: both the argv root and AUGEAS_ROOT are the project root (its
      # store mirror under IFD), never the host /.
      export AUGEAS_ROOT=${lib.escapeShellArg (toString root)}
      printf '%s\n' ${
        lib.escapeShellArg (commands {
          inherit path;
        })
      } > "$out/cmds"
      ${augtool} -r "$AUGEAS_ROOT" --noautoload \
        -t ${
          lib.escapeShellArg (transform {
            inherit lens path;
          })
        } \
        -L -f "$out/cmds" > "$out/tree" 2>&1 || true
      if grep -q 'Error' "$out/tree"; then
        mv "$out/tree" "$out/error"
      fi
      rm -f "$out/cmds"
    '';

  # Augeas `print` prints a value as a quoted, escaped string.
  unquote =
    s:
    if !(lib.hasPrefix "\"" s) || !(lib.hasSuffix "\"" s) then
      s
    else
      let
        raw = lib.removePrefix "\"" (lib.removeSuffix "\"" s);
        sentinel = "\u0001BS\u0001";
      in
      lib.replaceStrings [ "\\\\" "\\\"" sentinel ] [ sentinel "\"" "\\" ] raw;

  # /files/<file>/a/b[2] -> [ a b ]: /files and the file label are dropped,
  # positional suffixes are stripped so repeated blocks merge into one node.
  pathComponents =
    line:
    let
      pathPart = builtins.head (lib.splitString " = " line);
      comps = lib.filter (c: c != "") (lib.splitString "/" pathPart);
      unindex =
        c:
        let
          m = builtins.match "(.+)[[]([0-9]+)[]]" c;
        in
        if m == null then c else builtins.head m;
    in
    map unindex (lib.drop 2 comps);

  # text -> nested attrset of node values. A valued leaf is its string; a node
  # with children is an attrset (a node with both keeps the value as `_value`).
  # Repeated labels (Augeas `[n]`) merge: children union, scalar last wins.
  parseTree =
    text:
    let
      lines = lib.filter (l: l != "") (lib.splitString "\n" text);
      usable = lib.filter (
        l: !(lib.hasPrefix "Error" l) && l != "  (no errors)" && lib.hasPrefix "/" l
      ) lines;
      insert =
        tree: names: value:
        if names == [ ] then
          if value == null then
            tree
          else if !(builtins.isAttrs tree) || tree == { } || builtins.attrNames tree == [ "_value" ] then
            # A repeated scalar keeps the last value; a node with real
            # children keeps its value beside them as `_value`.
            value
          else
            tree // { _value = value; }
        else
          let
            name = builtins.head names;
            rest = builtins.tail names;
            prev = tree.${name} or null;
            base =
              if builtins.isAttrs prev then
                prev
              else if prev == null then
                { }
              else
                { _value = prev; };
            child = insert base rest value;
          in
          tree // { ${name} = child; };
      lineValue =
        l:
        let
          parts = lib.splitString " = " l;
        in
        if builtins.length parts > 1 then unquote (lib.concatStringsSep " = " (lib.tail parts)) else null;
    in
    lib.foldl' (tree: line: insert tree (pathComponents line) (lineValue line)) { } usable;
in
{
  inherit
    quote
    lensIsStock
    transform
    commands
    script
    parseTree
    ;
}
