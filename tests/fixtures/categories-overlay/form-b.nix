# Form B: a Form A path plus an overlay-local policy for a non-language node.
{ stdlib }:
{
  tree = {
    lang.python.spikes.lab = { };
    rnd.lab.categoryPolicy = "rl-training";
  };
  policies.rl-training = stdlib.categories.policy.mkOverlayPolicy {
    message = "RL training env required";
    available = cfg: (cfg.env.RL_LAB or "") == "1";
  };
}
