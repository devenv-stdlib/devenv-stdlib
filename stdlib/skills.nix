# Skill declarations: the schema, the catalog reader, lock checks, and the
# shell for the skills:install / skills:update tasks.
#
# A skill is a first-class entity beside tools and presets: it comes from an
# external git repository, is declared in a skills directory, and is pinned in
# skills.lock.json. Tools may require skills (mkTool `requiresSkills`).
#
# The Vercel skills CLI installs flat `.agents/skills/<name>` and has no
# namespacing. We install into `<root>/<namespace>/<name>/`, the namespace
# defaulting to the source owner, which groups skills by source and keeps
# their trees apart. Agents key a skill by its leaf directory name, so leaf
# names must still be globally unique (the catalog rejects duplicates).
{
  lib,
  stdlib ? null,
}:
let
  leafLib = import ./leaf.nix { inherit lib; };

  declarationFields = [
    "name"
    "source"
    "path"
    "namespace"
    "description"
    "defaultEnable"
  ];

  # Option names the loader also declares under stdlib.skills; a skill may not
  # take one of them.
  reservedNames = [
    "root"
    "lockFile"
    "require"
    "requirePacks"
  ];

  require = cond: message: if cond then true else throw message;

  isUrl = source: lib.hasInfix "://" source || lib.hasPrefix "git@" source;

  # Last two path segments of a URL, without a .git suffix. scp-style
  # git@host:owner/repo is cut after the colon.
  ownerRepoOfUrl =
    url:
    let
      withoutGit = lib.removeSuffix "/" (lib.removeSuffix ".git" url);
      trimmed =
        if lib.hasPrefix "git@" withoutGit && lib.hasInfix ":" withoutGit then
          lib.last (lib.splitString ":" withoutGit)
        else
          withoutGit;
      parts = lib.splitString "/" trimmed;
      count = builtins.length parts;
    in
    if count >= 2 then
      [
        (builtins.elemAt parts (count - 2))
        (builtins.elemAt parts (count - 1))
      ]
    else
      [
        "skills"
        (lib.last parts)
      ];

  # owner/repo shorthand or a git URL, normalized to the fields the lock and
  # the tasks need.
  sourceOf =
    source:
    if !(builtins.isString source) || source == "" then
      throw "mkSkill: source is required (owner/repo or a git URL)"
    else if isUrl source then
      let
        ownerRepo = ownerRepoOfUrl source;
      in
      {
        key = source;
        url = source;
        owner = builtins.head ownerRepo;
        repo = lib.last ownerRepo;
      }
    else
      let
        parts = lib.splitString "/" source;
      in
      if builtins.length parts != 2 || lib.any (part: part == "") parts then
        throw "mkSkill: source ${source} is not owner/repo or a git URL"
      else
        {
          key = source;
          url = "https://github.com/${source}";
          owner = builtins.head parts;
          repo = lib.last parts;
        };

  # One path segment: lowercase alphanumerics, '-' between runs.
  sanitize =
    text:
    let
      parts = lib.filter (part: part != "") (
        builtins.filter builtins.isString (builtins.split "[^a-z0-9]+" (lib.toLower text))
      );
    in
    if parts == [ ] then
      throw "mkSkill: cannot derive a namespace from ${text}"
    else
      lib.concatStringsSep "-" parts;

  # Relative directory inside the source repo that holds SKILL.md.
  normalizePath =
    path:
    if !(builtins.isString path) || path == "" then
      throw "mkSkill: path is required (the directory in the source that holds SKILL.md)"
    else
      let
        trimmed = lib.removeSuffix "/" path;
        segments = lib.splitString "/" trimmed;
      in
      if
        lib.hasPrefix "/" path || lib.hasInfix "\\" path || lib.any (segment: segment == "..") segments
      then
        throw "mkSkill: path ${path} must be relative and stay inside the source repository"
      else if trimmed == "" then
        "."
      else
        trimmed;

  safeName = name: lib.match "[A-Za-z0-9][A-Za-z0-9._-]*" name != null;

  # Check one declaration and fill the derived fields.
  meta =
    spec:
    let
      name = spec.name or (throw "mkSkill: name is required");
      source = sourceOf (spec.source or (throw "mkSkill ${name}: source is required"));
      path = normalizePath (spec.path or (throw "mkSkill ${name}: path is required"));
      rawNamespace = spec.namespace or null;
      namespace = sanitize (
        if rawNamespace == null then
          source.owner
        else if !(builtins.isString rawNamespace) || rawNamespace == "" then
          throw "mkSkill ${name}: namespace must be a non-empty string"
        else
          rawNamespace
      );
    in
    assert require (
      builtins.isString name && safeName name
    ) "mkSkill: name ${toString name} must be one path segment ([A-Za-z0-9._-])";
    assert require (
      !(builtins.elem name reservedNames)
    ) "mkSkill ${name}: name ${name} is reserved (stdlib.skills.${name})";
    assert require (
      (spec ? description) -> builtins.isString spec.description
    ) "mkSkill ${name}: description must be a string";
    assert require (
      (spec ? defaultEnable) -> builtins.isBool spec.defaultEnable
    ) "mkSkill ${name}: defaultEnable must be a bool";
    {
      inherit name path namespace;
      inherit (source) owner repo url;
      source = source.key;
      id = "${namespace}/${name}";
      installPath = [
        namespace
        name
      ];
      relativePath = "${namespace}/${name}";
      description = spec.description or null;
      defaultEnable = spec.defaultEnable or false;
    };

  # Returns the checked spec, or throws when the declaration has a field the
  # loader would ignore. `file` names it in error messages.
  fromDeclaration =
    file: decl:
    if !(builtins.isAttrs decl) then
      throw "skill ${toString file}: expected a declaration (an attrset), got ${builtins.typeOf decl}"
    else
      meta (
        leafLib.checkFields {
          what = "skill";
          inherit file;
          known = declarationFields;
        } decl
      );

  # One file may declare one skill, a list of them, or a function returning
  # either. Functions may name `lib` and `stdlib`.
  declarationOf =
    file:
    let
      raw = import file;
      named = if builtins.isFunction raw then builtins.functionArgs raw else { };
      always = { inherit lib; };
      extra = {
        inherit lib;
      }
      // lib.optionalAttrs (stdlib != null) { inherit stdlib; };
      value = if builtins.isFunction raw then leafLib.call raw always extra else raw;
      items = if builtins.isList value then value else [ value ];
    in
    if named ? config || named ? pkgs || named ? options then
      throw ''
        skill ${toString file}: this file is written as a devenv module (it names config, pkgs or options).
        A skill declaration file returns an attrset, a list of attrsets, or a function that returns either:
        { name = …; source = "owner/repo"; path = "skills/<name>"; }''
    else
      map (decl: {
        inherit file;
        spec = fromDeclaration file decl;
      }) items;

  # Read skill declarations without evaluating any devenv module.
  specs =
    files:
    let
      discovered = lib.concatMap declarationOf files;
      names = map (d: d.spec.name) discovered;
      dupNames = lib.unique (lib.filter (name: lib.count (x: x == name) names > 1) names);
    in
    if dupNames != [ ] then
      throw "mkSkill: duplicate skill name(s): ${toString dupNames}"
    else
      discovered;

  byName = discovered: lib.listToAttrs (map (d: lib.nameValuePair d.spec.name d.spec) discovered);

  # Nested refs so tools write `requiresSkills = [ skills.egm-lite ]`.
  refsFromSpecs =
    discovered:
    lib.foldl' (
      tree: d:
      let
        inherit (d.spec) name;
      in
      lib.recursiveUpdate tree (
        lib.setAttrByPath [ name ] {
          _type = "skill-ref";
          inherit name;
          inherit (d.spec)
            source
            path
            namespace
            id
            ;
        }
      )
    ) { } discovered;

  sourcesOf = discovered: lib.sort (a: b: a < b) (lib.unique (map (d: d.spec.source) discovered));

  # The lock file: pinned sources plus one content hash per installed skill.
  readLock =
    file:
    if builtins.pathExists file then
      builtins.fromJSON (builtins.readFile file)
    else
      throw "stdlib.skills: no lock file at ${toString file}";

  # Every disagreement between a lock and the declarations, as messages.
  # Empty means the lock describes exactly the declared skills.
  checkLock =
    args: map (detail: messages."MSG-SKILLS-LOCK".format { inherit detail; }) (lockProblems args);

  messages = import ./assert/messages.nix { inherit lib; };

  lockProblems =
    { lock, discovered }:
    let
      declared = byName discovered;
      declaredNames = builtins.attrNames declared;
      lockSkills = lock.skills or { };
      lockSources = lock.sources or { };
      usedSources = sourcesOf discovered;
      fieldsOf =
        name:
        let
          spec = declared.${name};
          entry = lockSkills.${name} or null;
        in
        if entry == null then
          [ "missing lock entry for skill ${name}" ]
        else
          let
            field =
              key: expected: actual:
              if actual == expected then
                [ ]
              else
                [ "skill ${name}: lock ${key} is ${toString actual}, declaration is ${toString expected}" ];
          in
          field "source" spec.source (entry.source or null)
          ++ field "path" spec.path (entry.path or null)
          ++ field "namespace" spec.namespace (entry.namespace or null)
          ++ lib.optional ((entry.hash or null) == null) "skill ${name}: lock has no hash"
          # The install task joins these under the skills root, so they must
          # each be one path segment.
          ++ lib.optional (!(safeName name)) "skill ${name}: lock name is not one path segment"
          ++ lib.optional (
            let
              ns = entry.namespace or null;
            in
            !(builtins.isString ns) || !(safeName ns)
          ) "skill ${name}: lock namespace is not one path segment";
      undeclared = lib.subtractLists declaredNames (builtins.attrNames lockSkills);
      unknownSources = lib.concatMap (
        name:
        let
          source = lockSkills.${name}.source or null;
        in
        if source == null then
          [ "skill ${name}: lock entry has no source" ]
        else if lockSources ? ${source} then
          [ ]
        else
          [ "skill ${name}: lock names source ${source}, which is not under sources" ]
      ) (lib.intersectLists declaredNames (builtins.attrNames lockSkills));
      unusedSources = lib.subtractLists usedSources (builtins.attrNames lockSources);
      pinProblems = lib.concatMap (
        source:
        let
          pin = lockSources.${source} or { };
          url = pin.url or null;
          rev = pin.rev or null;
          nar = pin.narHash or null;
        in
        lib.optional (url == null || url == "") "source ${source}: lock has no url"
        ++ lib.optional (
          builtins.isString url && lib.hasPrefix "-" url
        ) "source ${source}: lock url must not start with -"
        ++ lib.optional (
          !(builtins.isString rev) || lib.match "[0-9a-f]{40}" rev == null
        ) "source ${source}: lock rev must be a full 40-hex commit (run ${taskIds.update})"
        ++ lib.optional (
          !(builtins.isString nar) || lib.match "sha256-[A-Za-z0-9+/]{43}=" nar == null
        ) "source ${source}: lock narHash must be a sha256 SRI (run ${taskIds.update})"
      ) usedSources;
    in
    lib.sort (a: b: a < b) (
      lib.optional ((lock.version or null) != 1)
        "lock version is ${toString (lock.version or null)}, expected 1"
      ++ lib.concatMap fieldsOf declaredNames
      ++ map (name: "lock has skill ${name} that is not declared") undeclared
      ++ unknownSources
      ++ map (source: "lock has source ${source} that no skill uses") unusedSources
      ++ pinProblems
    );

  taskIds = {
    install = "skills:install";
    update = "skills:update";
  };

  # --- Presence checks for the loader mandate (#297) ----------------------
  # stdlib.skills.require names skill leaves; stdlib.skills.requirePacks
  # names pack directories. Both read the filesystem at evaluation time, so
  # they are only meaningful in impure evaluation: under pure evaluation the
  # project root outside the store cannot be read and a non-empty list fails
  # closed rather than passing silently (presets/docs/_presence.nix has the
  # same documented limit).

  # One namespace directory level under the root, sorted. Empty when the
  # root is absent or cannot be read.
  namespacesOf =
    root:
    let
      entries =
        if builtins.pathExists root then
          builtins.tryEval (builtins.readDir root)
        else
          {
            success = false;
            value = { };
          };
    in
    if entries.success then
      lib.sort (a: b: a < b) (
        builtins.attrNames (lib.filterAttrs (_: type: type == "directory") entries.value)
      )
    else
      [ ];

  # A pack is escaped when it leaves the skills root: absolute, or with a ..
  # path segment.
  isEscaped = pack: lib.hasPrefix "/" pack || lib.elem ".." (lib.splitString "/" pack);

  # Absolute packs are read as given; relative ones (including .. escapes)
  # join the root, which normalizes the .. segments.
  packPath = root: pack: if lib.hasPrefix "/" pack then /. + pack else root + "/${pack}";

  # Every required skill the tree does not provide, as { skill } entries.
  # The namespace is the source owner, so a requirement names the leaf only
  # and any namespace holding it satisfies it.
  missingSkills =
    { root, require }:
    let
      namespaces = namespacesOf root;
    in
    lib.concatMap (
      skill:
      if lib.any (namespace: builtins.pathExists (root + "/${namespace}/${skill}")) namespaces then
        [ ]
      else
        [ { inherit skill; } ]
    ) require;

  # Every required pack the tree does not provide, as { pack } entries.
  # Presence only: skills.lock.json agreement is inventory #9.
  missingPacks =
    { root, requirePacks }:
    lib.concatMap (
      pack: if builtins.pathExists (packPath root pack) then [ ] else [ { inherit pack; } ]
    ) requirePacks;

  scriptTools = tools: {
    git = tools.git or "git";
    jq = tools.jq or "jq";
    nix = tools.nix or "nix";
  };

  # Folder hash for one installed skill directory; the same helper is in the
  # install and update scripts.
  skillHashSnippet =
    {
      tools ? { },
    }:
    let
      t = scriptTools tools;
    in
    ''
      # Folder hash: the NAR hash of the directory, which covers file names,
      # contents, symlinks and the executable bit (and fails on a missing
      # directory).
      skill_hash() (
        ${t.nix} --extra-experimental-features nix-command hash path --sri "$1"
      )
    '';

  shellCommands = t: [
    t.git
    t.jq
    t.nix
    "mktemp"
    "cp"
    "cut"
    "rm"
    "mkdir"
    "dirname"
    "mv"
  ];

  commandCheck = t: ''
    for cmd in ${lib.concatStringsSep " " (lib.unique (shellCommands t))}; do
      command -v "$cmd" >/dev/null 2>&1 || { echo "skills: missing $cmd on PATH" >&2; exit 1; }
    done
  '';

  # Sources in a stable order with a scratch directory each. The work
  # directory never embeds the source string: a URL may contain "..".
  indexedSources =
    skills:
    lib.imap0 (index: source: {
      inherit index source;
      dir = "$work/src.${toString index}";
    }) (lib.sort (a: b: a < b) (lib.unique (map (spec: spec.source) skills)));

  # Materialize the given skills from their pinned sources into
  # <DEVENV_ROOT>/<root>/<namespace>/<name>, and drop managed skills that are
  # no longer enabled. The lock is read at run time so `skills:update`
  # followed by `skills:install` sees the new pins.
  installScript =
    {
      skills,
      root ? ".agents/skills",
      lockFile ? "skills.lock.json",
      tools ? { },
      # { lockFile, skills }: shipped pins for framework skills, used when the
      # project lock has no entry for an enabled one.
      framework ? null,
    }:
    let
      t = scriptTools tools;
      sources = indexedSources skills;
      wantedJson = builtins.toJSON (map (spec: spec.name) skills);
      quote = lib.escapeShellArg;
      specsOf = source: lib.filter (spec: spec.source == source) skills;
      linesOf =
        item:
        "fetch ${quote item.source} ${item.dir}\n"
        + lib.concatMapStrings (
          spec:
          "install_skill ${quote spec.name} ${quote spec.source} ${item.dir} ${quote spec.path} ${quote spec.namespace}\n"
        ) (specsOf item.source);
    in
    ''
      set -euo pipefail
      # Generated from the skill catalog by stdlib.skills. Do not edit.
      root="''${DEVENV_ROOT:?DEVENV_ROOT is not set}"
      lock="$root"/${quote lockFile}
      skills_root="$root"/${quote root}
      ${lib.optionalString (framework == null) ''
        [ -f "$lock" ] || { echo "skills: no $lock; run ${taskIds.update}" >&2; exit 1; }
      ''}
      ${commandCheck t}
      work="$(mktemp -d)"
      trap 'rm -rf "$work"' EXIT

      ${lib.optionalString (framework != null) ''
        consumer_lock="$lock"
        framework_lock=${quote (toString framework.lockFile)}
        framework_enabled=${
          quote (builtins.toJSON (lib.intersectLists framework.skills (map (spec: spec.name) skills)))
        }
        if [ ! -f "$lock" ]; then
          [ "$framework_enabled" != "[]" ] || { echo "skills: no $lock; run ${taskIds.update}" >&2; exit 1; }
          printf '{"version":1,"sources":{},"skills":{}}\n' > "$work/initial-lock.json"
        else
          cp "$lock" "$work/initial-lock.json"
        fi
        ${t.jq} --sort-keys --indent 2 \
          --slurpfile shipped "$framework_lock" \
          --argjson enabled "$framework_enabled" '
          $shipped[0] as $f
          | if (type != "object") or (has("sources") | not) then
              error("skills: not a v1 skills lock")
            else . end
          | reduce $enabled[] as $n (.;
              $f.skills[$n] as $entry
              | if $entry == null then error("skills: \($n) has no shipped lock entry")
                elif (.skills // {}) | has($n) then
                  if .skills[$n].source != $entry.source then
                    error("skills: \($n): lock source differs from the shipped declaration")
                  else . end
                elif (.sources // {}) | has($entry.source) then
                  if .sources[$entry.source] != $f.sources[$entry.source] then
                    error("skills: \($n): \($entry.source) is pinned differently in the project lock and the devenv-stdlib catalog; run skills:update or declare your own \($n) skill")
                  else .skills[$n] = $entry end
                else
                  .sources[$entry.source] = $f.sources[$entry.source]
                  | .skills[$n] = $entry
                end
            )
        ' "$work/initial-lock.json" > "$work/install-lock.json"
        lock="$work/install-lock.json"
      ''}

      ${skillHashSnippet { inherit tools; }}

      # Lock values become shell paths and git arguments; allow only what
      # the schema can produce.
      safe_segment() {
        case "$1" in
          "" | . | .. | */*) echo "skills: unsafe path segment '$1' in $lock" >&2; exit 1 ;;
        esac
      }
      safe_rev() {
        case "$1" in
          "" | *[!0-9a-f]*) echo "skills: unsafe rev '$1' in $lock" >&2; exit 1 ;;
        esac
        [ "''${#1}" -eq 40 ] || { echo "skills: rev '$1' is not a full commit in $lock" >&2; exit 1; }
      }
      safe_url() {
        case "$1" in
          -*) echo "skills: unsafe url '$1' in $lock" >&2; exit 1 ;;
        esac
      }

      source_field() { ${t.jq} -r --arg s "$1" --arg f "$2" '.sources[$s][$f] // empty' "$lock"; }
      skill_field() { ${t.jq} -r --arg s "$1" --arg f "$2" '.skills[$s][$f] // empty' "$lock"; }

      fetch() {
        local source="$1" dir="$2" url rev nar actual
        url="$(source_field "$source" url)"
        rev="$(source_field "$source" rev)"
        nar="$(source_field "$source" narHash)"
        [ -n "$url" ] || { echo "skills: $source has no url in $lock" >&2; exit 1; }
        [ -n "$rev" ] || { echo "skills: $source is unpinned; run ${taskIds.update}" >&2; exit 1; }
        [ -n "$nar" ] || { echo "skills: $source has no narHash; run ${taskIds.update}" >&2; exit 1; }
        safe_url "$url"
        safe_rev "$rev"
        case "$nar" in
          sha256-*) ;;
          *) echo "skills: $source narHash is not a sha256 SRI" >&2; exit 1 ;;
        esac
        mkdir -p "$dir"
        # A fetch buffer only: it must match the upstream's object format
        # (GitHub is sha1), because git cannot fetch sha1 objects into a
        # sha256 repo, and a global init.defaultObjectFormat must not leak
        # in. Content integrity comes from the sha256 narHash check below,
        # not from the buffer's git object format.
        ${t.git} -C "$dir" init -q --object-format=sha1
        ${t.git} -C "$dir" remote add origin "$url"
        ${t.git} -C "$dir" fetch -q --depth 1 origin "$rev"
        ${t.git} -C "$dir" checkout -q FETCH_HEAD
        rm -rf "$dir/.git"
        actual="$(${t.nix} --extra-experimental-features nix-command hash path --sri "$dir")"
        [ "$actual" = "$nar" ] || { echo "skills: $source narHash mismatch (lock $nar, source $actual); run ${taskIds.update}" >&2; exit 1; }
      }

      install_skill() {
        local name="$1" source="$2" srcdir="$3" path="$4" namespace="$5" src dest want got
        src="$srcdir/$path"
        safe_segment "$name"
        safe_segment "$namespace"
        # The lock decides where the rename prune looks; a stale lock would
        # make it delete what this just installed.
        [ "$(skill_field "$name" namespace)" = "$namespace" ] && [ "$(skill_field "$name" path)" = "$path" ] || {
          echo "skills: $name: lock is stale (namespace/path); run ${taskIds.update}" >&2
          exit 1
        }
        dest="$skills_root/$namespace/$name"
        [ -f "$src/SKILL.md" ] || { echo "skills: $name: $source has no $path/SKILL.md" >&2; exit 1; }
        want="$(skill_field "$name" hash)"
        [ -n "$want" ] || { echo "skills: $name has no hash in $lock; run ${taskIds.update}" >&2; exit 1; }
        got="$(skill_hash "$src")"
        if [ "$want" != "$got" ]; then
          echo "skills: $name content mismatch (lock $want, source $got); run ${taskIds.update}" >&2
          exit 1
        fi
        rm -rf "$dest"
        mkdir -p "$(dirname "$dest")"
        cp -R "$src" "$dest"
        echo "skills: installed $namespace/$name"
      }

      ${lib.concatMapStrings linesOf sources}

      # Managed skills that are no longer enabled or declared leave the tree.
      wanted=${quote wantedJson}
      ${t.jq} -r --argjson wanted "$wanted" '.skills | to_entries[] | select(.key as $k | $wanted | index($k) | not) | "\(.value.namespace)/\(.key)"' "$lock" |
        while IFS=/ read -r ns name; do
          safe_segment "$ns"
          safe_segment "$name"
          if [ -d "$skills_root/$ns/$name" ]; then
            rm -rf "$skills_root/$ns/$name"
            echo "skills: removed $ns/$name"
          fi
        done

      # A namespace rename leaves the old copy behind: drop the same leaf
      # under any namespace other than the one the lock names.
      ${t.jq} -r '.skills | to_entries[] | "\(.value.namespace)/\(.key)"' "$lock" |
        while IFS=/ read -r ns name; do
          safe_segment "$ns"
          safe_segment "$name"
          for dir in "$skills_root"/*/"$name"; do
            [ -d "$dir" ] || continue
            other="$(basename "$(dirname "$dir")")"
            [ "$other" = "$ns" ] && continue
            safe_segment "$other"
            rm -rf "$dir"
            echo "skills: removed $other/$name (now $ns/$name)"
          done
        done
      ${lib.optionalString (framework != null) ''

        # Record the shipped pins so later installs and updates use the same
        # revisions and can prune these skills when they are disabled.
        if [ ! -f "$consumer_lock" ] || ! ${t.jq} -e --slurpfile next "$lock" '. == $next[0]' "$consumer_lock" >/dev/null; then
          if [ "$framework_enabled" != "[]" ]; then
            cp "$lock" "$consumer_lock.tmp"
            mv "$consumer_lock.tmp" "$consumer_lock"
          fi
        fi
      ''}
    '';

  # Re-pin every source at upstream HEAD and refresh the per-skill hashes.
  # Entries the declarations no longer name are pruned.
  updateScript =
    {
      skills,
      lockFile ? "skills.lock.json",
      tools ? { },
      # { skills, enabled }: framework skills are updated only when enabled or
      # already recorded in the project lock.
      framework ? null,
    }:
    let
      t = scriptTools tools;
      sources = indexedSources skills;
      sourceJson = builtins.toJSON (map (item: item.source) sources);
      skillJson = builtins.toJSON (map (spec: spec.name) skills);
      quote = lib.escapeShellArg;
      specsOf = source: lib.filter (spec: spec.source == source) skills;
    in
    ''
      set -euo pipefail
      # Generated from the skill catalog by stdlib.skills. Do not edit.
      root="''${DEVENV_ROOT:?DEVENV_ROOT is not set}"
      lock="$root"/${quote lockFile}
      [ -f "$lock" ] || printf '{\n  "version": 1,\n  "sources": {},\n  "skills": {}\n}\n' > "$lock"
      # Refuse to rewrite a lock this task did not write (the old Vercel CLI
      # format has no sources): the final prune would drop its entries.
      if ! ${t.jq} -e 'has("sources")' "$lock" >/dev/null; then
        echo "skills: $lock is not a v1 skills lock; refusing to rewrite it" >&2
        exit 1
      fi
      ${commandCheck t}
      work="$(mktemp -d)"
      trap 'rm -rf "$work"' EXIT
      # Build the new lock beside the old one and swap it in at the end, so a
      # failed fetch or checkout leaves the committed lock untouched.
      work_lock="$work/lock.json"
      cp "$lock" "$work_lock"

      ${skillHashSnippet { inherit tools; }}

      write_lock() {
        local tmp="$work_lock.tmp"
        if ${t.jq} --sort-keys --indent 2 "$@" "$work_lock" > "$tmp"; then
          mv "$tmp" "$work_lock"
        else
          rm -f "$tmp"
          return 1
        fi
      }

      update_source() {
        local source="$1" url="$2" dir="$3" rev nar
        case "$url" in
          -*) echo "skills: unsafe url '$url' for $source" >&2; exit 1 ;;
        esac
        rev="$(${t.git} ls-remote "$url" HEAD | cut -f1)"
        [ -n "$rev" ] || { echo "skills: could not resolve HEAD of $url" >&2; exit 1; }
        case "$rev" in *[!0-9a-f]*) echo "skills: unsafe rev '$rev' for $url" >&2; exit 1 ;; esac
        [ "''${#rev}" -eq 40 ] || { echo "skills: rev '$rev' is not a full commit for $url" >&2; exit 1; }
        mkdir -p "$dir"
        # Fetch buffer: match the upstream's object format (GitHub is sha1).
        # See the install script for why; content is verified by narHash.
        ${t.git} -C "$dir" init -q --object-format=sha1
        ${t.git} -C "$dir" remote add origin "$url"
        ${t.git} -C "$dir" fetch -q --depth 1 origin "$rev"
        ${t.git} -C "$dir" checkout -q FETCH_HEAD
        rm -rf "$dir/.git"
        nar="$(${t.nix} --extra-experimental-features nix-command hash path --sri "$dir")"
        write_lock --arg s "$source" --arg u "$url" --arg r "$rev" --arg h "$nar" \
          '.sources[$s] = { url: $u, rev: $r, narHash: $h }'
        echo "skills: pinned $source at $rev"
      }

      update_skill() {
        local name="$1" source="$2" srcdir="$3" path="$4" namespace="$5" hash
        [ -f "$srcdir/$path/SKILL.md" ] || { echo "skills: $name: $source has no $path/SKILL.md" >&2; exit 1; }
        hash="$(skill_hash "$srcdir/$path")"
        write_lock --arg n "$name" --arg s "$source" --arg p "$path" --arg ns "$namespace" --arg h "$hash" \
          '.skills[$n] = { source: $s, path: $p, namespace: $ns, hash: $h }'
      }

      ${
        if framework == null then
          lib.concatMapStrings (
            item:
            "update_source ${quote item.source} ${quote (builtins.head (specsOf item.source)).url} ${item.dir}\n"
            + lib.concatMapStrings (
              spec:
              "update_skill ${quote spec.name} ${quote spec.source} ${item.dir} ${quote spec.path} ${quote spec.namespace}\n"
            ) (specsOf item.source)
          ) sources
          + ''
            write_lock --argjson skills ${quote skillJson} --argjson sources ${quote sourceJson} \
              '.version = 1 | .skills |= with_entries(select(.key as $k | $skills | index($k))) | .sources |= with_entries(select(.key as $k | $sources | index($k)))'
          ''
        else
          let
            mapping = lib.listToAttrs (map (spec: lib.nameValuePair spec.name spec.source) skills);
          in
          ''
            mkdir -p "$work/included"
            ${t.jq} -c \
              --argjson declared ${quote (builtins.toJSON mapping)} \
              --argjson framework ${quote (builtins.toJSON framework.skills)} \
              --argjson enabled ${quote (builtins.toJSON framework.enabled)} '
              (.skills // {}) as $locked
              | [ $declared | keys[]
                  | select(. as $n
                    | ($framework | index($n)) == null
                      or ($enabled | index($n)) != null
                      or ($locked | has($n))) ]
            ' "$work_lock" > "$work/included.json"
            while IFS= read -r name; do
              touch "$work/included/$name"
            done < <(${t.jq} -r '.[]' "$work/included.json")
          ''
          + lib.concatMapStrings (
            item:
            "if "
            + lib.concatMapStringsSep " || " (spec: "[ -e \"$work/included/\"${quote spec.name} ]") (
              specsOf item.source
            )
            + "; then\n"
            + "update_source ${quote item.source} ${quote (builtins.head (specsOf item.source)).url} ${item.dir}\n"
            + lib.concatMapStrings (
              spec:
              "if [ -e \"$work/included/\"${quote spec.name} ]; then update_skill ${quote spec.name} ${quote spec.source} ${item.dir} ${quote spec.path} ${quote spec.namespace}; fi\n"
            ) (specsOf item.source)
            + "fi\n"
          ) sources
          + ''
            write_lock --slurpfile skills "$work/included.json" \
              '.version = 1 | .skills |= with_entries(select(.key as $k | $skills[0] | index($k))) | ([.skills[].source] | unique) as $used | .sources |= with_entries(select(.key as $k | $used | index($k)))'
          ''
      }
      mv "$work_lock" "$lock"

      echo "skills: updated $lock"
      echo "skills: run ${taskIds.install} to refresh the installed tree"
    '';

in
{
  inherit
    declarationFields
    reservedNames
    sourceOf
    sanitize
    normalizePath
    meta
    fromDeclaration
    specs
    byName
    refsFromSpecs
    sourcesOf
    readLock
    checkLock
    taskIds
    skillHashSnippet
    installScript
    updateScript
    namespacesOf
    isEscaped
    packPath
    missingSkills
    missingPacks
    ;
}
