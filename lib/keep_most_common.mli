(** A reroll policy that keeps the most frequent die value.

    If multiple values have the same frequency,
    the smallest value is selected. *)

include Bot_intf.REROLL_POLICY
