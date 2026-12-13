# A declared path is normalized with the same rule as the file location: here
# both are `shapes.a.b`, which is one segment holding a dot. Before the rule,
# the declared path matched the location and the preset loaded.
{
  path = [
    "shapes"
    "a.b"
  ];
  categoryPolicy = false;
}
