# Binds the Form B overlay policy from ../../form-b.nix; no `when`, so it
# inherits that policy's availability.
{
  categoryPolicy = "rl-training";
  description = "RL trainer preset.";
}
