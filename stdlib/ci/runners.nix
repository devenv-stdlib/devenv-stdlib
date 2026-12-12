# Runner catalog: the single source of runner labels and facts (CI-01..CI-04).
# Everything else references a runner by id: MatrixPlan profiles (matrix.nix),
# the GHA backend, docs and generated workflows. Provider-specific labels
# (GitHub-hosted, Depot, RunsOn, ...) live in the entry, never at a call site.
#
# Entry schema (LOCKED, #223):
#   id -> {
#     runsOn   = [ label ... ];  # non-empty; the GHA runs-on value
#     os       = "linux";        # required
#     arch     = "x86_64" | "aarch64" | ...; # required
#     provider = "github_actions" | "depot" | "runs-on" | ...; # required
#     release  = "26.04";        # optional Ubuntu release, used for LTS selection
#     distro   = "ubuntu";      # optional
#     cpu      = 4;             # optional advisory cores
#     memory   = 16;            # optional advisory GiB
#   }
#
# Ids name the facts (distro-release-arch); the label lives in runsOn only.
# cpu/memory are advisory now and feed scheduling decisions later (#301
# asserts floors; this catalog only carries the metadata).
{ lib }:
let
  # GitHub-hosted Ubuntu images: one entry per release × architecture.
  # ARM labels exist for aarch64 (available per Omer; pricing is irrelevant).
  githubUbuntu =
    release: arch:
    let
      arm = arch == "aarch64";
    in
    {
      os = "linux";
      distro = "ubuntu";
      inherit release arch;
      provider = "github_actions";
      runsOn = [ (if arm then "ubuntu-${release}-arm" else "ubuntu-${release}") ];
      cpu = 4;
      memory = 16;
    };

  entries = {
    ubuntu-2404-x86_64 = githubUbuntu "24.04" "x86_64";
    ubuntu-2604-x86_64 = githubUbuntu "26.04" "x86_64";
    ubuntu-2404-aarch64 = githubUbuntu "24.04" "aarch64";
    ubuntu-2604-aarch64 = githubUbuntu "26.04" "aarch64";

    # External GitHub Actions runner providers are catalog entries only.
    # The labels are provider facts carried as data ([⏳ ACK]: not verifiable
    # offline); the backend reads runsOn like any other entry.
    depot-ubuntu-2404-x86_64 = {
      os = "linux";
      distro = "ubuntu";
      release = "24.04";
      arch = "x86_64";
      provider = "depot";
      runsOn = [ "depot-ubuntu-24.04" ];
      cpu = 16;
      memory = 64;
    };
    runs-on-ubuntu-2404-aarch64 = {
      os = "linux";
      distro = "ubuntu";
      release = "24.04";
      arch = "aarch64";
      provider = "runs-on";
      runsOn = [
        "runs-on"
        "ubuntu-24.04-arm"
      ];
      cpu = 8;
      memory = 32;
    };
  };

  required = [
    "runsOn"
    "os"
    "arch"
    "provider"
  ];

  entryProblems =
    entries': id:
    let
      e = entries'.${id};
    in
    map (k: "ci.runners: runner '${id}' is missing ${k}") (lib.filter (k: !(e ? ${k})) required)
    ++ lib.optional (
      e ? runsOn
      && (!(builtins.isList e.runsOn) || e.runsOn == [ ] || !(lib.all builtins.isString e.runsOn))
    ) "ci.runners: runner '${id}' runsOn must be a non-empty list of string labels"
    ++ lib.optional (
      e ? cpu && (!(builtins.isInt e.cpu) || e.cpu < 0)
    ) "ci.runners: runner '${id}' cpu must be a non-negative int (cores)"
    ++ lib.optional (
      e ? memory && (!(builtins.isInt e.memory) || e.memory < 0)
    ) "ci.runners: runner '${id}' memory must be a non-negative int (GiB)";
in
rec {
  inherit entries;

  # Sorted ids: the stable runner order every consumer sees.
  ids = lib.attrNames entries;

  # Schema violations for any entry set (the shipped catalog or a candidate).
  problemsFor = entries': lib.concatMap (entryProblems entries') (lib.attrNames entries');

  # Every schema violation in the shipped catalog (empty = valid).
  problems = problemsFor entries;

  # Select participating runner ids by dimensions. An omitted key matches
  # every runner; cpu/memory are minimum floors. Sorted (ids order).
  select =
    {
      os ? null,
      arch ? null,
      release ? null,
      distro ? null,
      provider ? null,
      cpu ? null,
      memory ? null,
    }:
    lib.filter (
      id:
      let
        e = entries.${id};
      in
      (os == null || e.os == os)
      && (arch == null || e.arch == arch)
      && (release == null || (e.release or null) == release)
      && (distro == null || (e.distro or null) == distro)
      && (provider == null || e.provider == provider)
      && (cpu == null || (e.cpu or 0) >= cpu)
      && (memory == null || (e.memory or 0) >= memory)
    ) (lib.attrNames entries);

  # One entry by id; an unknown id is a loud error, never null.
  get =
    id:
    entries.${id}
      or (throw "ci.runners: unknown runner id '${id}' (known: ${lib.concatStringsSep ", " (lib.attrNames entries)})");

  # MatrixPlan runner profile for an id: catalog facts plus the provider bag.
  # Every entry's runsOn is a GitHub Actions label list (GitHub-hosted or an
  # external GHA provider such as Depot/RunsOn), so the bag is always
  # providers.github_actions; `provider` stays entry metadata.
  profile =
    id:
    let
      e = get id;
    in
    removeAttrs e [
      "runsOn"
      "provider"
    ]
    // {
      providers.github_actions.runs-on = e.runsOn;
    };

  # Id-keyed profile catalog for the selected ids (MatrixPlan runnerProfiles).
  profilesFor = ids: lib.genAttrs ids profile;
}
