# Config-file asserts (#305): parse a project file and check `expect` /
# `pred`, returning fail-closed assertion rows with locked MSG-CFG-* text.
#
# Listing an entry under `stdlib.assert.config` is the opt-in: the list is
# empty by default, so nothing runs until a consumer names a file. Parsing
# failure, a missing file, an unknown format, a bad Augeas lens or an Augeas
# root other than the project root all fail the load rather than skipping.
{ lib }:
let
  messages = import ./messages.nix { inherit lib; };
  parse = import ./parse.nix { inherit lib; };
  augeas = import ./augeas.nix { inherit lib; };

  knownFormats = [
    "json"
    "toml"
    "yaml"
    "hcl"
    "augeas"
  ];

  # { found; value; } at a dotted key or list path. Lists take numeric indexes,
  # so expect."servers.0.port" reaches a JSON array element.
  keyAt =
    tree: path:
    let
      parts = if builtins.isString path then lib.splitString "." path else path;
      go =
        node: rest:
        if rest == [ ] then
          {
            found = true;
            value = node;
          }
        else
          let
            head = builtins.head rest;
            tail = builtins.tail rest;
          in
          if builtins.isAttrs node && builtins.hasAttr head node then
            go node.${head} tail
          else if builtins.isList node && builtins.match "[0-9]+" head != null then
            let
              i = lib.toInt head;
            in
            if i < builtins.length node then
              go (builtins.elemAt node i) tail
            else
              {
                found = false;
                value = null;
              }
          else
            {
              found = false;
              value = null;
            };
    in
    go tree parts;

  # Readable rendering for MSG-CFG-EXPECT {expected}/{actual}: strings verbatim,
  # everything else as JSON when it can be encoded.
  render =
    v:
    if builtins.isString v then
      v
    else
      let
        encoded = builtins.tryEval (builtins.toJSON v);
      in
      if encoded.success then encoded.value else "<unrenderable>";

  # A config path: absolute as given, otherwise under the project root.
  resolveFile =
    root: path:
    if lib.hasPrefix "/" path then
      path
    else if root == null then
      path
    else
      root + "/${path}";

  # IFD inputs must be store paths (the build is sandboxed): copy the file, and
  # for Augeas mirror the project root down to that one file so the Augeas
  # path is the project-relative one. The mirror is the project root's
  # layout, never the host /.
  storePath = p: builtins.path { path = /. + toString p; };

  rootMirror =
    { root, file }:
    let
      rootPath = /. + toString root;
      keep =
        p: _:
        let
          here = toString p;
          target = toString file;
        in
        here == target || lib.hasPrefix "${here}/" target;
    in
    builtins.path {
      path = rootPath;
      name = "devenv-root";
      filter = keep;
    };

  # Augeas always runs against the project root. `lenses` is the opt-in extra
  # lens search path (#310): normalized custom directories after the stock
  # ones. The derivation always succeeds: it writes $out/tree, or $out/error
  # with the augtool diagnostics so the assert can name the lens and the file.
  augeasRun =
    {
      pkgs,
      root,
      path,
      lens,
      lenses ? [ ],
    }:
    let
      rel = lib.removePrefix "/" path;
      file = root + "/${rel}";
      lensIncludes =
        if lenses == [ ] then
          [ ]
        else
          let
            normalized = augeas.normalizeLenses { inherit pkgs lenses; };
          in
          augeas.lensIncludeDirs {
            inherit (pkgs) augeas;
            lensDirs = lib.genList (i: "${normalized}/${toString i}") (builtins.length lenses);
          };
      out = pkgs.runCommandLocal "stdlib-config-augeas" { nativeBuildInputs = [ pkgs.augeas ]; } (
        augeas.script {
          augtool = lib.getExe pkgs.augeas;
          root = rootMirror { inherit root file; };
          inherit lens lensIncludes;
          path = rel;
        }
      );
    in
    if builtins.pathExists (out + "/error") then
      {
        ok = false;
        error = lib.removeSuffix "\n" (builtins.readFile (out + "/error"));
      }
    else
      {
        ok = true;
        value = augeas.parseTree (builtins.readFile (out + "/tree"));
      };

  check =
    {
      root ? null,
      pkgs ? { },
    }:
    entry:
    let
      path = entry.path or "";
      declared = entry.format or "auto";
      detected = parse.detect path;
      format =
        if declared == "auto" then (if detected == null then "unknown" else detected) else declared;
      lens = entry.lens or null;
      lenses = entry.lenses or [ ];
      expect = entry.expect or { };
      pred = entry.pred or null;
      message = entry.message or "";
      row = message: {
        assertion = false;
        inherit message;
      };
      pass = {
        assertion = true;
        message = "";
      };
      file = resolveFile root path;
      exists =
        if format == "augeas" then
          root != null && builtins.pathExists (root + "/${lib.removePrefix "/" path}")
        else
          builtins.pathExists file;
      parsed =
        if format == "json" then
          {
            ok = true;
            value = parse.json file;
          }
        else if format == "toml" then
          {
            ok = true;
            value = parse.toml file;
          }
        else if format == "yaml" then
          parse.yaml { inherit pkgs; } (storePath file)
        else if format == "hcl" then
          parse.hcl { inherit pkgs; } (storePath file)
        else if format == "augeas" then
          augeasRun {
            inherit
              pkgs
              root
              path
              lenses
              ;
            lens = if lens == null then "none" else lens;
          }
        else
          {
            ok = false;
            error = "unknown format";
          };
      # Native JSON/TOML parse errors are EvalErrors (tryEval cannot catch
      # them); the context names the configured path when they surface.
      checked = builtins.addErrorContext "while checking config file ${path} (format ${format})" parsed.value;
      expectMismatch =
        let
          keys = lib.sort (a: b: a < b) (builtins.attrNames expect);
          mismatched = lib.filter (
            key:
            let
              actual = keyAt checked key;
            in
            !actual.found || actual.value != expect.${key}
          ) keys;
        in
        if mismatched == [ ] then
          null
        else
          let
            key = builtins.head mismatched;
            actual = keyAt checked key;
          in
          messages."MSG-CFG-EXPECT".format {
            inherit path key;
            expected = render expect.${key};
            actual = if actual.found then render actual.value else "<missing>";
          };
      predResult =
        if pred == null then
          null
        else
          let
            r = builtins.tryEval (pred checked);
          in
          if !r.success then
            {
              ok = false;
              detail = "predicate threw";
            }
          else if !(builtins.isBool r.value) then
            {
              ok = false;
              detail = "predicate must return a bool, got ${builtins.typeOf r.value}";
            }
          else
            {
              ok = r.value;
              detail = "";
            };
      predSuffix = detail: lib.optionalString (detail != "") " (${detail})";
    in
    if !(builtins.isAttrs entry) then
      row "stdlib.assert.config: entry must be an attrset"
    else if !(builtins.isString path) || path == "" then
      row "stdlib.assert.config: entry path must be a non-empty string"
    else if !(builtins.isAttrs expect) then
      row "stdlib.assert.config: ${path}: expect must be an attrset of key -> value"
    else if expect != { } && pred != null then
      row "stdlib.assert.config: ${path}: set expect or pred, not both"
    else if !(builtins.elem format knownFormats) then
      row (messages."MSG-CFG-FORMAT".format { inherit format path; })
    else if format == "augeas" && lens != null && !(augeas.lensIsStock lens) then
      row (
        messages."MSG-CFG-LENS".format {
          inherit lens path;
          detail = "lens must be a module name (e.g. Nginx.lns); list custom lens files with lenses";
        }
      )
    else if lenses != [ ] && format != "augeas" then
      row (
        messages."MSG-CFG-LENS".format {
          inherit path;
          lens = if lens == null then "none" else lens;
          detail = "lenses applies only to format augeas";
        }
      )
    else if format == "augeas" && (root == null || toString root == "/") then
      row (
        messages."MSG-CFG-AUGEAS-ROOT".format { root = if root == null then "<unset>" else toString root; }
      )
    else if format == "augeas" && lens == null then
      row (
        messages."MSG-CFG-LENS".format {
          inherit path;
          lens = "none";
          detail = "lens is required";
        }
      )
    else if !exists then
      row (messages."MSG-CFG-MISSING".format { inherit path; })
    else if !parsed.ok then
      if format == "augeas" then
        # A stock lens that fails to load or parse is CFG-12, not a generic
        # parse error: the message names the lens and the file.
        row (
          messages."MSG-CFG-LENS".format {
            inherit lens path;
            detail = parsed.error or "augeas failed";
          }
        )
      else
        row (
          messages."MSG-CFG-PARSE".format {
            inherit format path;
            detail = parsed.error or "unparsable ${format}";
          }
        )
    else if expectMismatch != null then
      row expectMismatch
    else if predResult != null && !predResult.ok then
      row (
        messages."MSG-CFG-PRED".format {
          inherit path;
          optionalSuffix = predSuffix predResult.detail + lib.optionalString (message != "") " (${message})";
        }
      )
    else
      # Parse-only entry: still force the parse so a broken file fails.
      builtins.seq (builtins.deepSeq checked true) pass;
in
{
  inherit
    keyAt
    knownFormats
    check
    ;

  # Every entry checked in order; the module lowers only failed rows.
  checkAll =
    {
      root ? null,
      pkgs ? { },
      entries ? [ ],
    }:
    map (check { inherit root pkgs; }) entries;

  # lib.assert.configFile: one entry to one assertion row.
  configFile =
    {
      root ? null,
      pkgs ? { },
    }:
    entry: check { inherit root pkgs; } entry;
}
