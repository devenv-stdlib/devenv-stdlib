# What the loader uses to read leaf files (presets and tools). Private: not
# part of the published attrset.
_: {
  # Call a leaf function. It always receives `always`. From `extra` it receives
  # the arguments it names, or all of them when it names none (`args: …`).
  call =
    f: always: extra:
    let
      named = builtins.functionArgs f;
    in
    f (always // (if named == { } then extra else builtins.intersectAttrs named extra));
}
