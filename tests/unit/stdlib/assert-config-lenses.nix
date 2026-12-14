# Custom Augeas lens files (#310) at the real augtool: a lens stock Augeas
# does not ship resolves app.conf only when `lenses` opts in, and a custom
# file never shadows a stock lens of the same name. Needs <nixpkgs> (IFD).
{ lib, ... }:
let
  stdlib = import ../../../stdlib { inherit lib; };
  assertLib = stdlib."assert";
  inherit (assertLib) configFile;
  fixtures = ../../fixtures/config-asserts;
  pkgs = import <nixpkgs> { };

  rowOf =
    entry:
    configFile {
      root = fixtures;
      inherit pkgs;
    } entry;

  appEntry =
    extra:
    {
      path = "app.conf";
      format = "augeas";
      lens = "Appconf.lns";
    }
    // extra;
in
{
  # Stock Augeas ships no Appconf lens.
  testCustomLensIsNotFoundByStock = {
    expr = lib.hasInfix "Can not find lens Appconf" (rowOf (appEntry { })).message;
    expected = true;
  };

  # The opt-in directory resolves it, and the parsed tree feeds expect.
  testCustomLensResolvesAfterStock = {
    expr =
      (rowOf (appEntry {
        lenses = [ (fixtures + "/custom-lenses") ];
        expect."port.port" = "9000";
      })).assertion;
    expected = true;
  };

  # The custom directory holds an nginx.aug too; the stock lens still loads.
  testStockLensWinsOverCustomSameName = {
    expr =
      (rowOf {
        path = "nginx.conf";
        format = "augeas";
        lens = "Nginx.lns";
        lenses = [ (fixtures + "/custom-lenses") ];
        expect."http.server.listen" = "81";
      }).assertion;
    expected = true;
  };
}
