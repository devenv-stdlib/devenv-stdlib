# cargo-insta: review, accept and reject snapshot tests for `insta`.
{
  name = "cargo-insta";
  category = "lang.rust";
  description = "cargo-insta, snapshot test review for insta (`cargo insta`)";
  install = {
    kind = "nix";
    attr = "cargo-insta";
  };
  tasks.review.exec = "cargo insta review";
}
