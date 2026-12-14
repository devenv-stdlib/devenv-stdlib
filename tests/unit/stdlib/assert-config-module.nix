# stdlib.assert.config through the published loader (#305): entries lower into
# failed assertion rows, the empty list stays idle, and Augeas without a
# project root fails closed. JSON/TOML need no pkgs, so pkgs stays unforced.
{ lib, ... }:
let
  stdlib = import ../../../stdlib { inherit lib; };
  host = import ../../lib/devenv-host.nix { inherit lib stdlib; };
  fixtures = ../../fixtures/config-asserts;

  # root: project root the entry resolves against; extra: host config.
  eval =
    {
      root ? toString fixtures,
      extra ? { },
    }:
    (lib.evalModules {
      modules = [
        { _module.args.pkgs = throw "config assert module test must not force pkgs"; }
        host
        { options.devenv.root = lib.mkOption { type = lib.types.str; }; }
        { devenv.root = root; }
        { config = extra; }
        (stdlib.devenv.load { })
      ];
    }).config;

  # Only this layer's messages: the loader also reports policy obligations.
  configMessages =
    cfg:
    map (a: a.message) (
      lib.filter (a: !a.assertion && lib.hasPrefix "stdlib.assert.config:" a.message) cfg.assertions
    );

  messages = stdlib."assert".messages;
in
{
  testNoEntriesNoConfigAssertions = {
    expr = configMessages (eval { });
    expected = [ ];
  };

  testPassingEntryEmitsNoAssertion = {
    expr = configMessages (eval {
      extra.stdlib."assert".config = [
        {
          path = "app.json";
          expect."server.port" = 8080;
        }
      ];
    });
    expected = [ ];
  };

  testFailingEntryUsesLockedMessage = {
    expr = configMessages (eval {
      extra.stdlib."assert".config = [
        {
          path = "app.json";
          expect."server.port" = 9090;
        }
      ];
    });
    expected = [
      (messages."MSG-CFG-EXPECT".format {
        path = "app.json";
        key = "server.port";
        expected = "9090";
        actual = "8080";
      })
    ];
  };

  testMissingFileFailsClosed = {
    expr = configMessages (eval {
      extra.stdlib."assert".config = [ { path = "nope.toml"; } ];
    });
    expected = [ (messages."MSG-CFG-MISSING".format { path = "nope.toml"; }) ];
  };

  testAugeasWithoutProjectRootFailsClosed = {
    expr = configMessages (eval {
      root = "";
      extra.stdlib."assert".config = [
        {
          path = "nginx.conf";
          format = "augeas";
          lens = "Nginx.lns";
        }
      ];
    });
    expected = [ (messages."MSG-CFG-AUGEAS-ROOT".format { root = "<unset>"; }) ];
  };
}
