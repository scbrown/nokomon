# Battle rules

All rules are deterministic. The same state and the same choices give the same
result, so there are no misses, critical hits or damage rolls (**Proposal**).

- **Affinities:** the full table of 14 in the vision. An attack deals 2x if the
  attacker's list names the defender, and half if the *defender's* list names the
  attacker. Both can apply. With two affinities the factors multiply.
- **Damage:**
  `max(1, round(max(1, power + attack - defense) * attack stage / defense stage * affinity * other))`,
  where attack and defense include the level. Speed includes level and stage.
- **Stages:** attack, defense and speed each go from -3 to +3. The factor is
  `(2 + n) / 2` upward and `2 / (2 + n)` downward. The factor for attack multiplies
  the damage and the one for defense divides it. So one stage is worth the same
  share of the damage whichever technique is used: attack up or defense down adds
  half, attack down or defense up takes off a third (**Proposal**). They end with
  the battle or when the creature leaves the field.
- **Turn order:** withdraw, then switch, then moves by priority, then by speed.
  On an exact tie the player's side goes first (**Proposal**).
- **Moves:** three techniques and one Instinct, which never deals damage. There
  are no uses to run out of (**Proposal**).
- **Switching** uses the turn. After a faint the replacement is free. Some
  techniques strike a creature that is switching out before it leaves.
- **Withdrawing** always works in a wild encounter unless the creature is Rooted.
  It is not offered against the rival or the guardian. Losing costs nothing but
  the walk: the party wakes at the clinic, healed.
- **Offering food** uses the turn and is only possible in a wild encounter. It
  comes before all moves. The creature's recruitment condition decides; if it
  accepts, the battle is over. A refusal says why and stays until a key is pressed.
  Food can also be given in the world, see [Food from the hand](wild-creatures.md).
- **End of a turn:** the player's creature first, then the opponent's: healing,
  then what the status takes. If both parties are then down, the player has lost.
- **Status:** one at a time. A new one does not replace the old. Its turns, and
  the growth of Poisoned, count only on the field. The turn in which it is given
  counts only if it already cost a move (**Proposal**).

| Status | Effect |
| --- | --- |
| Scorched | Loses 1/12 of maximum HP each turn; its techniques deal 3/4 of the damage |
| Poisoned | Loses 1/16, then 2/16, then 3/16 each turn, at most 4/16 |
| Soaked | Speed is halved; takes 1.5x from Electric, and the battle says so. Ends Scorched |
| Rooted | Cannot switch or withdraw for 3 turns |
| Dazed | Cannot use an Instinct for 3 turns |
| Drowsy | Misses its next turn, then recovers |

  Scorched and Poisoned last after the battle until the clinic, a rest or a
  cleansing move. The others end with it (**Proposal**).
- **Enemy intent (Proposal):** the game shows the kind of move the opponent is
  about to make (strike, guard, hinder, recover), never which one. Every technique
  is a strike; an Instinct that raises its own stages is a guard.
- **The opponent's choice (Proposal):** it uses its Instinct when that helps now
  (heals or guards from half HP down, ends its status, raises a stage once,
  hinders a creature that it can hinder), but never twice in a row and at most
  three times for each creature: without that limit a healer holds out for ever.
  Wild creatures do not recover, so that those battles stay short (**Proposal**).
  Otherwise it uses the technique with the most power, counting affinity and a status
  that makes it worse (Soaked against Electric), plus 4
  if its status or lowered stage would work. It knows only what a player could
  see. It never switches by choice, because no intent would announce that; its
  next creature is the next in its party.
- **Healing** comes from creature moves, the clinic and rest. No item heals.
  Between battles friends can tend each other, see [Progress](progress.md).
- **Every move is worth a turn** against somebody, and none is always the best. A
  technique that punishes a switch has the power to be used without one, because the
  opponent never switches by choice. `test_move_balance.gd` searches for the best line
  of play and holds this (**Proposal**).
