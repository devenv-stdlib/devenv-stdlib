# What the loader uses to read leaf files (presets and tools). Private: not
# part of the published attrset.
{ lib }:
rec {
  # Call a leaf function. It always receives `always`. From `extra` it receives
  # the arguments it names, or all of them when it names none (`args: …`).
  call =
    f: always: extra:
    let
      named = builtins.functionArgs f;
    in
    f (always // (if named == { } then extra else builtins.intersectAttrs named extra));

  # One entry per field of `fields` that is not in `known`. An entry carries
  # the known fields within two edits of it, when there are any.
  unknownFieldHints =
    known: fields:
    map (
      field:
      let
        near = lib.filter (lib.strings.levenshteinAtMost 2 field) known;
      in
      if near == [ ] then field else "${field} (did you mean ${lib.concatStringsSep " or " near}?)"
    ) (lib.subtractLists known fields);

  # Returns `decl`, or throws when it has a field the loader would ignore.
  checkFields =
    {
      what,
      file,
      known,
    }:
    decl:
    let
      hints = unknownFieldHints known (builtins.attrNames decl);
    in
    if hints == [ ] then
      decl
    else
      throw ''
        ${what} ${toString file}: unknown field(s): ${lib.concatStringsSep ", " hints}
        Known fields: ${lib.concatStringsSep ", " known}'';
}
