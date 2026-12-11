# Language version policy resolution: parse and format versions, enumerate
# a min..max range, and resolve a policy (min/max/versions/unsupported)
# against the toolchain catalog. Pure helpers only - no CI matrix.
#
# Catalog is the release-cycle data passed by stdlib.default.nix
# (modules/languages/catalog.json).
{
  lib,
  catalog ? { },
}:
let
  emptyPolicy = {
    min = null;
    max = null;
    versions = [ ];
    unsupported = [ ];
  };
  parseVersion = v: map lib.toInt (lib.splitString "." v);

  formatVersion = components: lib.concatMapStringsSep "." toString components;

  # Inclusive range by stepping the single component that changes (1.80.0–1.85.0
  # → 1.80.0, 1.81.0, …, 1.85.0). Multiple differing components cannot be
  # inferred; callers should set `versions` or report a problem.
  enumerateRange =
    min: max:
    if max == null || max == min then
      {
        ok = true;
        versions = [ min ];
      }
    else
      let
        a = parseVersion min;
        b = parseVersion max;
      in
      if lib.length a != lib.length b then
        {
          ok = false;
          versions = [
            min
            max
          ];
        }
      else
        let
          diffs = lib.filter (i: lib.elemAt a i != lib.elemAt b i) (lib.range 0 (lib.length a - 1));
        in
        if diffs == [ ] then
          {
            ok = true;
            versions = [ min ];
          }
        else if lib.length diffs != 1 then
          {
            ok = false;
            versions = [
              min
              max
            ];
          }
        else
          let
            i = lib.head diffs;
            from = lib.elemAt a i;
            to = lib.elemAt b i;
            nums = if from <= to then lib.range from to else [ ];
            mk = x: formatVersion (lib.take i a ++ [ x ] ++ lib.drop (i + 1) a);
          in
          {
            ok = true;
            versions = map mk nums;
          };

  rangeStepOk =
    policy:
    policy.min == null
    || policy.max == null
    || policy.versions != [ ]
    || (enumerateRange policy.min policy.max).ok;

  hasPatch = v: lib.length (parseVersion v) >= 3;

  omitsPatch = v: v != null && !hasPatch v;

  matchesCycle =
    version: cycle:
    version == cycle || lib.hasPrefix (cycle + ".") version || lib.hasPrefix (version + ".") cycle;

  findRelease =
    product: version:
    let
      rels = (catalog.${product} or { }).releases or [ ];
      hits = lib.filter (r: matchesCycle version r.cycle) rels;
    in
    if hits == [ ] then
      null
    else
      lib.foldl' (
        best: r: if lib.stringLength r.cycle > lib.stringLength best.cycle then r else best
      ) (lib.head hits) (lib.tail hits);

  catalogActive =
    product: policy:
    lib.hasAttr product catalog
    && omitsPatch policy.min
    && (policy.max == null || omitsPatch policy.max);

  releaseUnsupported =
    policy: r: lib.elem r.latest policy.unsupported || lib.elem r.cycle policy.unsupported;

  resolveFromCatalog =
    product: policy:
    let
      rels = (catalog.${product} or { }).releases or [ ];
      inBounds =
        r:
        if policy.max == null then
          matchesCycle policy.min r.cycle
        else
          lib.versionAtLeast r.cycle policy.min && lib.versionAtLeast policy.max r.cycle;
      picked = lib.filter (r: inBounds r && !r.eol && !releaseUnsupported policy r) rels;
    in
    map (r: r.latest) (lib.sort (a: b: lib.versionOlder a.cycle b.cycle) picked);

  expandExplicit =
    product: policy:
    lib.filter (v: v != null) (
      map (
        v:
        if lib.hasAttr product catalog && !hasPatch v then
          let
            r = findRelease product v;
          in
          if r == null || r.eol || releaseUnsupported policy r then null else r.latest
        else if lib.elem v policy.unsupported then
          null
        else
          v
      ) policy.versions
    );

  # Step min..max when the patch is specified (1.80.0–1.85.0). When it is
  # omitted (3.12, 22), use each catalog cycle's latest patch and drop EOL.
  resolvedVersions =
    policy:
    let
      raw =
        if policy.min == null then
          [ ]
        else if policy.versions != [ ] then
          policy.versions
        else
          (enumerateRange policy.min policy.max).versions;
    in
    lib.filter (v: !(lib.elem v policy.unsupported)) raw;

  resolvedVersionsFor =
    product: policy:
    if policy.min == null then
      [ ]
    else if policy.versions != [ ] then
      if lib.hasAttr product catalog then expandExplicit product policy else resolvedVersions policy
    else if catalogActive product policy then
      resolveFromCatalog product policy
    else
      resolvedVersions policy;

  cycleLabel =
    v:
    let
      parts = parseVersion v;
    in
    if lib.length parts >= 2 then formatVersion (lib.take 2 parts) else v;

  inRange =
    policy: v:
    lib.versionAtLeast v policy.min
    && (policy.max == null || lib.versionAtLeast policy.max v || matchesCycle v policy.max)
    && !(lib.elem v policy.unsupported);

  boundProblems =
    product: label: pol:
    let
      active = catalogActive product pol;
      rmin = if active && pol.min != null then findRelease product pol.min else null;
      rmax = if active && pol.max != null then findRelease product pol.max else null;
      resolved = resolvedVersionsFor product pol;
    in
    lib.optionals (pol.min != null) [
      (lib.optional (active && rmin == null) "${label}.min (${pol.min}) is not in the toolchain catalog")
      (lib.optional (rmin != null && rmin.eol) "${label}.min (${pol.min}) has reached end of life")
      (lib.optional (
        active && pol.max != null && rmax == null
      ) "${label}.max (${pol.max}) is not in the toolchain catalog")
      (lib.optional (rmax != null && rmax.eol) "${label}.max (${pol.max}) has reached end of life")
      (lib.optional (
        !active && !rangeStepOk pol
      ) "${label}.min and max must differ in exactly one component (or set versions explicitly)")
      (lib.optional (
        !(lib.all (inRange pol) resolved)
      ) "${label}.versions must sit between min and max and omit unsupported")
      # A catalog EOL or missing min already has its own message. Every other
      # empty result (for example the only enumerated version is unsupported)
      # must fail here, or the workflow is generated with an empty include list.
      (lib.optional (
        resolved == [ ]
        && (pol.max == null || !lib.versionOlder pol.max pol.min)
        && !((active && rmin == null) || (rmin != null && rmin.eol))
      ) "${label} has no supported versions between min and max")
    ];

  # The release-cycle catalog and the resolved language rows sit in
  # versions-matrix.nix.
in
{
  inherit
    emptyPolicy
    parseVersion
    formatVersion
    enumerateRange
    rangeStepOk
    hasPatch
    omitsPatch
    matchesCycle
    findRelease
    catalogActive
    releaseUnsupported
    resolveFromCatalog
    expandExplicit
    resolvedVersions
    resolvedVersionsFor
    cycleLabel
    inRange
    boundProblems
    ;
}
