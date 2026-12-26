# Provider-agnostic CI matrix IR (MatrixPlan).
# Dimensions → cartesian / explicit allow → exclude → include → cells.
# Runner profiles come from the runner catalog (stdlib/ci/runners.nix); the
# catalog also carries fixture/process metadata used by fixtureProvisioning.
{
  lib,
  runners ? import ./runners.nix { inherit lib; },
}:
let
  # Default host profiles: current Ubuntu LTS + previous, read from the runner
  # catalog. x86_64-only so empty / default language matrices stay byte-stable.
  defaultRunnerIds = [
    "ubuntu-2404-x86_64"
    "ubuntu-2604-x86_64"
  ];

  # Opt-in aarch64 LTS pair (GitHub-hosted ARM labels from the catalog).
  # Merge when arches includes aarch64.
  aarch64RunnerIds = [
    "ubuntu-2404-aarch64"
    "ubuntu-2604-aarch64"
  ];

  defaultRunnerProfiles = runners.profilesFor defaultRunnerIds;
  aarch64RunnerProfiles = runners.profilesFor aarch64RunnerIds;

  allRunnerProfiles = defaultRunnerProfiles // aarch64RunnerProfiles;

  # Preferred runner id order for stable matrix.include / empty-workflow output.
  preferredRunnerOrder = defaultRunnerIds ++ aarch64RunnerIds;

  # Named fixture catalogs (metadata). Dimension values are the attr names.
  defaultFixtureProfiles = {
    none = {
      description = "No CI fixture services";
      services = { };
    };
    postgres = {
      description = "Enable services.postgres";
      services.postgres.enable = true;
    };
  };

  # Named process/service-set catalogs (metadata). Dimension values are the attr names.
  defaultProcessProfiles = {
    default = {
      description = "No extra devenv processes";
      processes = { };
    };
  };

  defaultStrategy = {
    failFast = false;
    maxParallel = null;
    maxCells = null;
  };

  # Keep profiles whose arch is in arches (missing arch treated as x86_64).
  profilesForArches =
    profiles: arches: lib.filterAttrs (_: p: lib.elem (p.arch or "x86_64") arches) profiles;

  # Stable runner id list for the given profile set.
  runnerIds =
    profiles:
    let
      ids = lib.attrNames profiles;
      preferred = lib.filter (id: lib.elem id ids) preferredRunnerOrder;
      rest = lib.filter (id: !(lib.elem id preferredRunnerOrder)) ids;
    in
    preferred ++ lib.sort (a: b: a < b) rest;

  # Partial match: every key in pattern equals the same key on cell.
  matchesPartial =
    pattern: cell:
    lib.all (name: (builtins.hasAttr name cell) && cell.${name} == pattern.${name}) (
      lib.attrNames pattern
    );

  # Merge a dimension assignment into a cell. Attrset values are merged in;
  # scalars become cell.${dimName}.
  applyDim =
    cell: dimName: value:
    if builtins.isAttrs value then cell // value else cell // { ${dimName} = value; };

  # Cell keys the backend owns. A dimension value must not overwrite them
  # (a fixture named "command" would otherwise replace the job's command).
  reservedCellKeys = [
    "runner"
    "runner_name"
    "optional"
    "providers"
    "secrets"
    "env"
    "command"
    "commandProfile"
  ];

  # Fail closed when a dimension value collides with a reserved cell key.
  checkReserved =
    dimName: value:
    if !(builtins.isAttrs value) then
      null
    else
      let
        collisions = lib.intersectLists reservedCellKeys (lib.attrNames value);
      in
      if collisions == [ ] then
        null
      else
        throw "ci.matrix: dimension '${dimName}' sets reserved cell key(s) ${lib.concatStringsSep ", " collisions}";

  # Cartesian product of an attrset of lists → list of cells (merged).
  cartesian =
    dimensions:
    let
      names = lib.attrNames dimensions;
    in
    if names == [ ] then
      [ { } ]
    else
      lib.foldl' (
        cells: name:
        let
          values = map (value: builtins.seq (checkReserved name value) value) dimensions.${name};
        in
        lib.concatMap (cell: map (value: applyDim cell name value) values) cells
      ) [ { } ] names;

  crossSeeds = seeds: dimCells: lib.concatMap (seed: map (dim: seed // dim) dimCells) seeds;

  normalizeCell =
    job: cell:
    cell
    // {
      optional = cell.optional or job.optional or false;
    };

  # Expand one job decl to a list of cells.
  expand =
    job:
    let
      mode = job.expansion or "cartesian";
      dimensions = job.dimensions or { };
      seeds = job.seeds or [ { } ];
      strategy = defaultStrategy // (job.strategy or { });
      base = if mode == "explicit" then job.allow or [ ] else crossSeeds seeds (cartesian dimensions);
      afterExclude = lib.filter (
        cell: !(lib.any (pat: matchesPartial pat cell) (job.exclude or [ ]))
      ) base;
      # include appends (exclude + include to override).
      withIncludes = afterExclude ++ (job.include or [ ]);
      cells = map (normalizeCell job) withIncludes;
      inherit (strategy) maxCells;
    in
    if maxCells != null && lib.length cells > maxCells then
      throw "ci.matrix: job '${job.name or "?"}' exceeds maxCells (${toString (lib.length cells)} > ${toString maxCells})"
    else
      cells;

  # Runner ids whose profile metadata is current Ubuntu LTS: highest `release`
  # among profiles with distro = "ubuntu". Custom catalogs with different ids
  # still participate as long as they carry release/distro metadata.
  currentLtsRunnerIds =
    profiles:
    let
      ubuntu = lib.filterAttrs (
        _: p: (p.distro or null) == "ubuntu" && (p.release or null) != null
      ) profiles;
      releases = lib.unique (map (p: p.release) (lib.attrValues ubuntu));
      maxRelease =
        if releases == [ ] then
          null
        else
          lib.foldl' (a: b: if lib.versionOlder a b then b else a) (lib.head releases) (lib.tail releases);
    in
    if maxRelease == null then
      [ ]
    else
      lib.attrNames (lib.filterAttrs (_: p: p.release == maxRelease) ubuntu);

  # matchAny patterns for current-LTS runners; throws when none can be resolved.
  currentLtsMatchAny =
    profiles:
    let
      ids = currentLtsRunnerIds profiles;
    in
    if ids == [ ] then
      throw "ci.matrix: pr expansion profile found no current-LTS runners (need ubuntu profiles with release metadata)"
    else
      map (id: { runner = id; }) ids;

  # Named expansion profiles: same dimensions, different cell filters (PR vs schedule).
  # Empty attrset = identity (keep all cells). `match` / `matchAny` / `exclude` use
  # the same partial-match semantics as job.exclude.
  # `selectCurrentLts` (pr default, or a job overlay) is resolved in forProfile
  # after overlay merge against the plan's runnerProfiles — not fixed ids — so
  # caller-supplied catalogs keep cells.
  defaultExpansionProfiles = {
    schedule = { };
    push = { };
    pr = {
      selectCurrentLts = true;
    };
  };

  # Filter an expanded cell list by an expansion-profile attrset.
  filterCells =
    cells: profile:
    let
      afterExclude =
        if (profile.exclude or [ ]) != [ ] then
          lib.filter (cell: !(lib.any (pat: matchesPartial pat cell) profile.exclude)) cells
        else
          cells;
    in
    if profile ? match then
      lib.filter (matchesPartial profile.match) afterExclude
    else if (profile.matchAny or [ ]) != [ ] then
      lib.filter (cell: lib.any (pat: matchesPartial pat cell) profile.matchAny) afterExclude
    else
      afterExclude;

  # Apply a named or inline expansion profile to a MatrixPlan (post-expand).
  forProfile =
    matrixPlan: profileOrName:
    let
      catalogs = matrixPlan.expansionProfiles or defaultExpansionProfiles;
      profileName = if builtins.isString profileOrName then profileOrName else null;
      rawBase =
        if profileName != null then
          catalogs.${profileName} or (throw "ci.matrix: unknown expansion profile '${profileName}'")
        else
          profileOrName;
      # Job overlay keys replace base; lists are replaced wholesale (not concatenated).
      # A non-empty overlay match/matchAny drops the base selectCurrentLts unless
      # the overlay sets selectCurrentLts itself.
      mergeRaw =
        job:
        let
          overlay = if profileName != null then (job.expansionProfiles or { }).${profileName} or { } else { };
          selectsRunners = (overlay.match or { }) != { } || (overlay.matchAny or [ ]) != [ ];
          base = if selectsRunners then removeAttrs rawBase [ "selectCurrentLts" ] else rawBase;
        in
        base // overlay;
      # Resolve selectCurrentLts after overlay merge so a job can opt in, and strip
      # the control key before filterCells (which only understands match/matchAny/exclude).
      resolveProfile =
        raw:
        let
          withoutControl = removeAttrs raw [ "selectCurrentLts" ];
        in
        if raw.selectCurrentLts or false then
          withoutControl
          // {
            matchAny = currentLtsMatchAny (matrixPlan.runnerProfiles or { });
          }
        else
          withoutControl;
      profileUsesFilters =
        raw:
        (raw.selectCurrentLts or false)
        || (raw ? match)
        || ((raw.matchAny or [ ]) != [ ])
        || ((raw.exclude or [ ]) != [ ]);
      filteredJobs = lib.mapAttrs (
        _: job:
        let
          p = resolveProfile (mergeRaw job);
        in
        job
        // {
          cells = filterCells (job.cells or [ ]) p;
        }
      ) matrixPlan.jobs;
      # Reject when a profile empties any previously nonempty job — even if
      # sibling jobs retain cells. github_actions.render omits empty jobs, so a
      # silent per-job wipe would skip that job's command. Also covers the
      # all-jobs-empty case (misconfigured catalog / match that matches nothing).
      emptiedJob = lib.any (
        name: (matrixPlan.jobs.${name}.cells or [ ]) != [ ] && (filteredJobs.${name}.cells or [ ]) == [ ]
      ) (lib.attrNames matrixPlan.jobs);
      anyJobFilters = lib.any (job: profileUsesFilters (mergeRaw job)) (lib.attrValues matrixPlan.jobs);
    in
    if anyJobFilters && emptiedJob then
      throw "ci.matrix: expansion profile emptied one or more jobs (no cells matched the profile for a previously nonempty job)"
    else
      matrixPlan
      // {
        activeProfile = profileName;
        jobs = filteredJobs;
      };

  # Assemble a MatrixPlan: profiles + expanded jobs.
  plan =
    {
      runnerProfiles ? defaultRunnerProfiles,
      jobs ? { },
      strategy ? { },
      strict ? true,
      fixtureProfiles ? defaultFixtureProfiles,
      processProfiles ? defaultProcessProfiles,
      expansionProfiles ? defaultExpansionProfiles,
    }:
    let
      globalStrategy = defaultStrategy // strategy;
      expandedJobs = lib.mapAttrs (
        name: job:
        let
          merged = job // {
            strategy = globalStrategy // (job.strategy or { });
          };
          cells = expand merged;
        in
        merged
        // {
          inherit name cells;
        }
      ) jobs;
      # A declared job that expands to nothing would be silently omitted by the
      # renderer; fail loudly instead (CI-06). Forced here so reading any job
      # of the plan fails, not only the offending one.
      checkedJobs = builtins.seq (lib.any (
        name:
        if (expandedJobs.${name}.cells or [ ]) == [ ] then
          throw "ci.matrix: job '${name}' expanded to zero cells"
        else
          false
      ) (lib.attrNames expandedJobs)) expandedJobs;
    in
    {
      inherit
        runnerProfiles
        strict
        fixtureProfiles
        processProfiles
        expansionProfiles
        ;
      strategy = globalStrategy;
      jobs = checkedJobs;
    };

  # Provisioning for a cell's fixture/process dimension values, read from the
  # plan's fixture/process catalogs. A value the catalog does not define fails
  # loudly: an inert dimension would run a postgres cell without postgres.
  # The backend turns this into services / process steps for the cell.
  fixtureProvisioning =
    matrixPlan: cell:
    let
      findBy =
        catalog: key:
        if cell ? ${key} then
          catalog.${cell.${key}}
            or (throw "ci.matrix: ${key} '${builtins.toJSON cell.${key}}' is not in the ${key} catalog (known: ${lib.concatStringsSep ", " (lib.attrNames catalog)})")
        else
          { };
      fixture = findBy (matrixPlan.fixtureProfiles or defaultFixtureProfiles) "fixture";
      process = findBy (matrixPlan.processProfiles or defaultProcessProfiles) "process";
    in
    {
      services = fixture.services or { };
      processes = process.processes or { };
    };

  # Resolve github_actions runs-on label list for a profile id.
  profileRunsOn =
    profiles: provider: profileId:
    let
      profile = profiles.${profileId} or null;
      bag = if profile == null then null else profile.providers.${provider} or null;
    in
    bag;

  requireProviderBag =
    {
      strict ? true,
      runnerProfiles,
      provider,
      profileId,
    }:
    let
      bag = profileRunsOn runnerProfiles provider profileId;
    in
    if bag != null then
      bag
    else if strict then
      throw "ci.matrix: runner profile '${profileId}' missing providers.${provider}"
    else
      { };

  catalogEntries = runners.entries or { };

  # Structured report for stdlib.report / markers (language-shaped when jobs match).
  report =
    matrixPlan:
    let
      jobs = matrixPlan.jobs or { };
      jobNames = lib.attrNames jobs;
      allCells = lib.concatLists (map (n: jobs.${n}.cells or [ ]) jobNames);
      asList =
        v:
        if v == null then
          [ ]
        else if builtins.isList v then
          v
        else
          [ v ];
      profileLabels =
        id:
        let
          bag = (matrixPlan.runnerProfiles.${id} or { }).providers.github_actions or { };
        in
        asList (bag.runs-on or [ ]);
      # Report the cells that remain after filtering. An empty plan renders the
      # no-language workflow on every configured runner profile.
      usedIds = lib.filter (id: id != null) (map (cell: cell.runner or null) allCells);
      reportedIds =
        if allCells == [ ] then
          runnerIds matrixPlan.runnerProfiles
        else
          lib.filter (id: lib.elem id usedIds) (runnerIds matrixPlan.runnerProfiles);
      legacyCells = lib.filter (
        cell:
        let
          id = cell.runner or null;
        in
        id == null || profileLabels id == [ ]
      ) allCells;
      legacyLabels = lib.concatMap (cell: asList (cell.os or null)) legacyCells;
      runners = lib.unique (lib.concatMap profileLabels reportedIds ++ legacyLabels);
      legacyArch =
        cell:
        let
          labels = asList (cell.os or null);
          known = lib.findFirst (e: e.runsOn == labels) null (lib.attrValues catalogEntries);
        in
        cell.arch or (if known != null then known.arch else "x86_64");
      arches = lib.sort (a: b: a < b) (
        lib.unique (
          map (id: (matrixPlan.runnerProfiles.${id} or { }).arch or "x86_64") reportedIds
          ++ map legacyArch legacyCells
        )
      );
      dimValues =
        name:
        lib.sort (a: b: a < b) (
          lib.unique (lib.filter (v: v != null) (map (cell: cell.${name} or null) allCells))
        );
    in
    {
      empty = allCells == [ ];
      inherit runners arches;
      fixtures = dimValues "fixture";
      processes = dimValues "process";
      jobs = lib.mapAttrs (_: j: {
        cells = j.cells or [ ];
        optional = j.optional or false;
        strategy = j.strategy or { };
      }) jobs;
      cellCount = lib.length allCells;
    };
in
{
  inherit
    defaultRunnerProfiles
    aarch64RunnerProfiles
    allRunnerProfiles
    preferredRunnerOrder
    defaultFixtureProfiles
    defaultProcessProfiles
    defaultExpansionProfiles
    defaultStrategy
    profilesForArches
    runnerIds
    currentLtsRunnerIds
    currentLtsMatchAny
    matchesPartial
    cartesian
    expand
    filterCells
    forProfile
    plan
    fixtureProvisioning
    report
    profileRunsOn
    requireProviderBag
    ;
}
