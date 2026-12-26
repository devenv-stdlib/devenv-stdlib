# Tool version gates (#216): parse the version a tool's CLI reports, compare it
# to a declared `minVersion`, and build the fail-closed assertion row.
#
# The installed version comes from running the package's main program
# (`lib.getExe`) with `--version` in a derivation (sandbox assumed). Probing is
# an exec assert: it only runs when exec asserts are enabled (off by default).
{ lib }:
let
  messages = import ./assert/messages.nix { inherit lib; };
  catalogLib = import ./catalog.nix { inherit lib; };

  # One whitespace token -> { nums = [ 1 2 3 ]; pre = null | "rc1"; } or null.
  # A leading `v` is dropped, a `+build` suffix ignored, a `-pre` suffix kept.
  parseToken =
    token:
    let
      m = builtins.match "v?([0-9]+(\\.[0-9]+)*)([-+][0-9A-Za-z.+_-]+)?" token;
      suffix = if m == null then null else builtins.elemAt m 2;
      rawPre = if suffix != null && lib.hasPrefix "-" suffix then lib.removePrefix "-" suffix else null;
    in
    if m == null then
      null
    else
      {
        nums = map lib.toInt (lib.splitString "." (builtins.elemAt m 0));
        # `-rc1+build` keeps the pre-release and drops the build metadata.
        pre = if rawPre == null then null else lib.head (lib.splitString "+" rawPre);
      };

  words =
    text: builtins.filter (w: builtins.isString w && w != "") (builtins.split "[ \t\r\n]+" text);

  # First whitespace token that parses. CLI output like `ruff 0.5.7 (abc123)`
  # yields the 0.5.7 token.
  parseText =
    text:
    let
      hits = builtins.filter (p: p != null) (map parseToken (words text));
    in
    if hits == [ ] then null else builtins.head hits;

  render =
    v: lib.concatStringsSep "." (map toString v.nums) + lib.optionalString (v.pre != null) "-${v.pre}";

  compareNums =
    a: b:
    let
      len = if builtins.length a < builtins.length b then builtins.length b else builtins.length a;
      pad = xs: xs ++ lib.genList (_: 0) (len - builtins.length xs);
      pairs = lib.zipListsWith (x: y: [
        x
        y
      ]) (pad a) (pad b);
      firstDiff = lib.findFirst (p: (builtins.elemAt p 0) != (builtins.elemAt p 1)) [ 0 0 ] pairs;
      x = builtins.elemAt firstDiff 0;
      y = builtins.elemAt firstDiff 1;
    in
    if x < y then
      -1
    else if x > y then
      1
    else
      0;

  # Semver-style pre-release order: numeric identifiers compare numerically,
  # numeric sorts before alphanumeric, and a shorter run sorts first.
  comparePre =
    a: b:
    let
      cmpTok =
        x: y:
        let
          xn = builtins.match "[0-9]+" x != null;
          yn = builtins.match "[0-9]+" y != null;
        in
        if xn && yn then
          let
            xi = lib.toInt x;
            yi = lib.toInt y;
          in
          if xi < yi then
            -1
          else if xi > yi then
            1
          else
            0
        else if xn then
          -1
        else if yn then
          1
        else if x < y then
          -1
        else if x > y then
          1
        else
          0;
      go =
        xs: ys:
        if xs == [ ] && ys == [ ] then
          0
        else if xs == [ ] then
          -1
        else if ys == [ ] then
          1
        else
          let
            c = cmpTok (builtins.head xs) (builtins.head ys);
          in
          if c != 0 then c else go (builtins.tail xs) (builtins.tail ys);
    in
    go (lib.splitString "." a) (lib.splitString "." b);

  compare =
    a: b:
    let
      c = compareNums a.nums b.nums;
    in
    if c != 0 then
      c
    else if a.pre == b.pre then
      0
    else if a.pre == null then
      1
    else if b.pre == null then
      -1
    else
      comparePre a.pre b.pre;

  toVersion =
    v:
    if v == null then
      null
    else if builtins.isAttrs v then
      v
    else
      parseText (toString v);

  # Public: normalized version string or null.
  parse =
    text:
    let
      p = parseText text;
    in
    if p == null then null else render p;

  # Public: is the installed version at least min? False when unknown.
  satisfies =
    { installed, min }:
    let
      i = toVersion installed;
      m = toVersion min;
    in
    i != null && m != null && compare i m >= 0;

  # Public: one devenv assertion row using locked MSG-MINVER text.
  assertMin =
    {
      name,
      min,
      installed ? null,
    }:
    let
      i = toVersion installed;
    in
    {
      assertion = satisfies { inherit installed min; };
      message = messages."MSG-MINVER".format {
        inherit name;
        actual = if i == null then "<unknown>" else render i;
        required = toString min;
      };
    };

  exeOf =
    pkg:
    let
      attempt = builtins.tryEval (lib.getExe pkg);
    in
    if attempt.success then attempt.value else null;

  # Public: the CLI to probe for an install kind, or null when the kind has
  # none (project / vscode-extension / docker-image) or it cannot be resolved.
  programOf =
    pkgs: spec:
    let
      inherit (spec) install;
      inherit (install) kind;
    in
    if kind == "nix" then
      exeOf pkgs.${install.attr}
    else if kind == "binary" then
      exeOf (install.package pkgs)
    else if kind == "catalog" then
      let
        attempt = builtins.tryEval (
          let
            entry = catalogLib.resolvedByName pkgs install.name;
          in
          if entry != null && entry.via == "nix" then exeOf entry.package else null
        );
      in
      if attempt.success then attempt.value else null
    else
      null;

  # Default probe: always exits 0 and writes what the CLI printed, so a missing
  # program or a non-zero exit becomes an unparsable version (fail closed with
  # MSG-MINVER) instead of a raw build error.
  probeText =
    pkgs: exe:
    builtins.readFile (
      pkgs.runCommandLocal "stdlib-min-version-probe" { } ''
        ${exe} --version > probe-stdout 2> probe-stderr || true
        {
          cat probe-stdout
          printf '\n'
          cat probe-stderr
        } > "$out" || true
      ''
    );

  # Public: assertion rows for one tool. Empty unless the tool declares
  # minVersion and exec asserts are enabled, so a disabled or ungated tool
  # never builds the probe.
  gate =
    {
      execEnabled,
      pkgs,
      spec,
      probe ? probeText,
    }:
    let
      min = spec.minVersion or null;
    in
    if min == null || !execEnabled then
      [ ]
    else
      let
        exe = programOf pkgs spec;
        attempt = builtins.tryEval (if exe == null then null else probe pkgs exe);
        installed = if exe == null || !attempt.success then null else parseText attempt.value;
      in
      [
        (assertMin {
          inherit (spec) name;
          inherit min installed;
        })
      ];

  # Public: the single sorted MSG-EXEC-DISABLED warning, or null. One module
  # emits it, never one warning per tool.
  disabledWarning =
    { gated, execEnabled }:
    if gated == [ ] || execEnabled then
      null
    else
      messages."MSG-EXEC-DISABLED".format {
        n = builtins.length gated;
        names = lib.concatStringsSep ", " gated;
        docsUrl = messages.docsUrlExec;
      };
in
{
  inherit
    parse
    satisfies
    assertMin
    programOf
    gate
    disabledWarning
    ;
}
