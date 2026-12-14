# A consumer preset that covers an obligation id the consumer adds through
# lib.devenv.load { obligations = [ … ]; }. Without that registration the id
# is unknown and this preset fails when it loads.
{
  categoryPolicy = false;
  when = _: true;
  provides = [ "acme.license" ];
}
