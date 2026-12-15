# Resolve non-Nix catalog entries against pkgs: promote CLI tools to Nix when
# the attr exists, version is new enough, and homepage matches identity.
# Defaults point at the monorepo pin files. Callers can pass other paths.
{
  lib,
  catalogFile ? ../modules/non-nix/catalog.toml,
  localCatalogFile ? ../modules/non-nix/catalog.local.toml,
}:
let

  # TOML omits nulls; normalize optional fields for resolve/mise helpers.
  normalize =
    entry:
    entry
    // {
      nixAttr = entry.nixAttr or null;
      homepageContains = entry.homepageContains or null;
      mise = entry.mise or null;
      bin = entry.bin or null;
      image = entry.image or null;
      publisher = entry.publisher or null;
      extension = entry.extension or null;
      # marketplace (default) or open-vsx for vscode-extension pins.
      registry = entry.registry or "marketplace";
      sha256 = entry.sha256 or null;
      trustPolicyExcludes = entry.trustPolicyExcludes or null;
      allowBuilds = entry.allowBuilds or null;
      allowLowDownloads = entry.allowLowDownloads or null;
    };

  readTools =
    path:
    if builtins.pathExists path then
      map normalize ((fromTOML (builtins.readFile path)).tool or [ ])
    else
      [ ];

  shipped = readTools catalogFile;
  local = readTools localCatalogFile;

  # Local may add tools only; colliding names fight the shipped catalog.
  assertNamesUnique =
    entries:
    let
      names = map (e: e.name) entries;
      dupes = lib.unique (lib.filter (n: lib.count (x: x == n) names > 1) names);
    in
    if dupes == [ ] then
      entries
    else
      throw ''
        non-nix catalog: duplicate tool name(s): ${lib.concatStringsSep ", " dupes}.
        Rename or remove them from modules/non-nix/catalog.local.toml
        (do not override shipped modules/non-nix/catalog.toml entries).
      '';

  catalog = assertNamesUnique (shipped ++ local);

  attrPath =
    entry:
    if entry.nixAttr == null then
      null
    else if builtins.isList entry.nixAttr then
      entry.nixAttr
    else
      [ entry.nixAttr ];

  pkgFor =
    pkgs: entry:
    let
      path = attrPath entry;
    in
    if path == null then null else lib.attrByPath path null pkgs;

  identityOk =
    pkg: entry:
    let
      needle = entry.homepageContains or null;
      home = pkg.meta.homepage or "";
      pname = pkg.pname or pkg.name or "";
    in
    needle == null || lib.hasInfix needle home || lib.hasInfix needle pname;

  # CLIs must resolve to Nix: there is no mise installer backend any more.
  # Docker images and VS Code extensions keep their own channels.
  resolveOne =
    pkgs: entry:
    let
      pkg = pkgFor pkgs entry;
      useNix =
        entry.kind == "cli"
        && pkg != null
        && (pkg ? version)
        && lib.versionAtLeast pkg.version entry.pin
        && identityOk pkg entry;
    in
    if entry.kind == "cli" && !useNix then
      throw "catalog: CLI '${entry.name}' ${entry.pin} does not resolve to a Nix package; add it to upgrade/packages and set nixAttr in modules/non-nix/catalog.toml"
    else
      entry
      // {
        via = if useNix then "nix" else entry.kind;
        package = if useNix then pkg else null;
      };

  resolve = pkgs: map (resolveOne pkgs) catalog;

  # The devenv shell installs project entries; other consumers may look up pins by name.
  filterScope = scope: entries: builtins.filter (e: e.scope == scope) entries;

  nixPackages = entries: map (e: e.package) (builtins.filter (e: e.via == "nix") entries);

  dockerImages =
    entries: map (e: "${e.image}:${e.pin}") (builtins.filter (e: e.kind == "docker-image") entries);

  entryByName =
    name:
    let
      hits = builtins.filter (e: e.name == name) catalog;
    in
    if hits == [ ] then null else builtins.head hits;

  resolvedByName =
    pkgs: name:
    let
      entry = entryByName name;
    in
    if entry == null then null else resolveOne pkgs entry;

  imageRef =
    name:
    let
      e = entryByName name;
    in
    if e == null || e.kind != "docker-image" then null else "${e.image}:${e.pin}";

  # normalize sets missing bin to null; `e.bin or e.name` would stay null.
  binName = e: if e.bin != null then e.bin else e.name;

in
{
  inherit
    catalog
    catalogFile
    localCatalogFile
    shipped
    local
    resolve
    filterScope
    nixPackages
    dockerImages
    entryByName
    resolvedByName
    imageRef
    binName
    resolveOne
    ;
}
