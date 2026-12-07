# Includes a preset that no loaded root provides.
_: {
  categoryPolicy = false;
  includes = [
    {
      _type = "preset-ref";
      path = [
        "shapes"
        "absent"
      ];
    }
  ];
}
