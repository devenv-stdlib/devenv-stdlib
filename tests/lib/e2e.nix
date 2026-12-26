# Expose existing tests under core-concept e2e IDs. The main suite runs each
# reused test once per e2e ID and drops the original copy.
{ lib }:
{
  select =
    harness: sources:
    let
      entries = lib.concatMap (
        source:
        let
          tests = import source.file harness;
        in
        lib.mapAttrsToList (
          alias: original:
          if tests ? ${original} then
            {
              inherit alias original;
              test = tests.${original};
            }
          else
            throw "${toString source.file}: missing test ${original} for ${alias}"
        ) source.cases
      ) sources;
    in
    lib.listToAttrs (map (e: lib.nameValuePair e.alias e.test) entries)
    // {
      e2eReused = lib.unique (map (e: e.original) entries);
    };
}
