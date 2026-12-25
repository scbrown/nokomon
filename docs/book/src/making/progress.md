# Progress

- The first level takes a species value from 420 to 800 EXP, and each further
  level takes 250 more: `base + 250 * (level - 1)` to leave `level`.
- Defeating and befriending give the same EXP: `170 * level` of the opponent,
  1.5x for the rival's creatures and 2x for the guardian (**Proposal**).
- For a friend made without a battle, as at the pool, the one who leads counts as
  having fought (**Proposal**).
- Creatures that fought get all of it, the rest of the party half. Fainted ones
  get none (**Proposal**). A friend made in the battle gets none either.
  A lost battle therefore brings no EXP, whoever was beaten in it, because everybody
  has fainted. If somebody was beaten, the doctor explains it.
- HP gained by a level is added to the present HP. A fainted creature stays
  fainted.
- A learned move joins the known moves. When three techniques are equipped the
  player chooses; the choice can be changed any time outside battle.
- Evolution is offered after the battle and can be declined. It is offered again
  at the next level.
- Evolving keeps the given name, the share of HP, the EXP, the moves and every
  cosmetic the new form can wear; the rest goes back to the satchel. The new
  form also learns its own moves up to its level, so evolving late misses none
  (**Proposal**).
- In these choices the first option changes nothing, because the player may be
  hurrying through (**Proposal**).
- At the pool the snags come loose in one order, because each lies on the next:
  brush, log, stump. The count alone then says what is left. Each takes two
  seconds of standing still. The snag in turn answers from as far as the reeds do, and
  before the reeds and whatever stands on the bank, from every side from which it can be
  reached. Brackenewt is never battled there (**Proposal**).
- **Watching Gloamoth:** the second way to befriend it; food still works. It begins
  among the ferns of the glow lesson, but only once the familiar glows and the player
  has walked since, so the two are never open at the same time: first the moth's light
  comes to the familiar, later the moth comes for that light. After 1.5 seconds of
  standing still it takes notice, and after 9 more it has come over in three stages
  and joins. Steps faster than 120, the same limit as at the pool, or leaving the
  ferns send it home, slower ones only hold it, and so does the satchel. A battle ends
  the attempt. It can be tried again at once, as often as one likes. Only the first
  Gloamoth does this, so nobody gathers EXP by standing still (**Proposal**).
- **Tending:** in the party screen a fit creature with a healing move equipped tends
  one hurt member, itself included. That restores the share of HP that the move heals
  in a battle, all its turns together: from 25 to 50 percent. A move that cleanses also
  ends the status. Then it cannot tend again until the party rests. A fainted creature
  neither tends nor is tended. What else a move does, such as making its user Drowsy,
  is over before the next battle (**Proposal**).
- With six in the party, a new friend goes to the sanctuary behind the clinic,
  where the party can be changed (**Proposal**). Whoever stays there rests and is
  well again at once; the clinic in front is free too (**Proposal**). Someone who
  can battle always stays in the party.
- The first in the party leads. Two members change places; nobody is pushed along.
- A cosmetic is worn by one friend at a time and comes off whoever wore it. The
  familiar wears them too, and is dressed and renamed on its own card in the party
  screen. It takes no place in the party. Wild creatures wear nothing.
- After the first battle that brings a friend, the game says once how to look at the
  party and how to dress a friend (**Proposal**).
- Four cosmetics are not in a new satchel (**Proposal**). The porter gives the
  bowler hat and the elder the knitted scarf to a player who has made a friend. The
  straw boater hangs on the fence by the path, and the brass bell collar lies under
  the trees in Fernwood.
- Four more are made by the milliner in Brassleaf from what the player finds: spectacles,
  a wreath, a ribbon and a badge. Each takes a night, and then the player says who wears
  it: [The milliner](milliner.md) (**Proposal**).

- USE in the satchel always answers in one row (`ItemUse`, `src/game/item_use.gd`): a
  cosmetic asks who wears it, a treat tells whom to offer it to and where, the compass
  points to the spring where the old paths meet, and the familiar hears the whistle.
  Nothing is used up. An item without a use has no USE button (**Proposal**).
- Every item, creature, move and trait can be reached, and every description says what
  the engine does. `test_reach.gd` works both out from the data.
