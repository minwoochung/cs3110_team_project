(lang dune 3.24)

(name team_project)

(generate_opam_files true)

(source
 (github minwoochung/cs3110_team_project))

(authors
 "Minwoo Chung"
 "Sophia Evans"
 "Kevin Liu"
 "Yutong Chen"
 "Dian Yang")

(package
 (name team_project)
 (synopsis "A terminal-based Yahtzee game and strategy simulator")
 (description
  "An OCaml Yahtzee game with human play, bot strategies, tournament simulations, statistical analysis, and CSV export.")
 (depends
  ocaml
  (ounit2 :with-test)))
