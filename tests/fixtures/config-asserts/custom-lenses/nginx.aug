(* Shadows the stock Nginx module by name (#310). The assert searches stock
   lenses first, so this file must never be the one Augeas loads. *)
module Nginx =
  autoload xfm
  let lns = [ label "shadowed" . store /[^\n]+/ . del /\n/ "\n" ]*
  let filter = incl "nginx.conf"
  let xfm = transform lns filter
