# A file named `.nix` has an empty stem: the location would be one empty
# attrpath segment, which normalizePath rejects in loadEntry.
{
  categoryPolicy = false;
}
