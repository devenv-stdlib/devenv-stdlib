# #215: Form B overlay with a language-scoped child and an overlay-local policy.
{ stdlib }:
{
  tree = {
    lang.python.spikes.lab.description = "Python spike tools.";
    rnd.lab.categoryPolicy = "rl-training";
  };
  policies.rl-training = stdlib.categories.policy.mkOverlayPolicy {
    message = "RL training env required";
    available = cfg: cfg.acme.lab or false;
  };
}
