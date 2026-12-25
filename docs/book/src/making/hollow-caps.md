# The caps that Antlermoth guards

The third dilemma that [the vision](../../../../VISION.md) names: a dangerous guardian whose territory
supplies a community's livelihood. **All of this page is a proposal**, and the owner may change any of it.

| Before | Drive it away with light |
| --- | --- |
| ![Pale caps in rings on the dark floor of the Hollow](https://scbrown.github.io/nokomon/shown/caps-before.png) | ![Lanterns around stumps of caps, and Antlermoth gone](https://scbrown.github.io/nokomon/shown/caps-light.png) |
| **Leave the Hollow to it** | **Gather only while it sleeps** |
| ![The caps in rings, and Antlermoth beside its roots](https://scbrown.github.io/nokomon/shown/caps-left.png) | ![Half of the caps cut, and a sign on the root](https://scbrown.github.io/nokomon/shown/caps-sleep.png) |

`tests/tools/capture_hollow.gd` takes these, and those of the gatherer by the clinic, in any size of window.
How it looked when it was made, also on a phone: [design/verification/hollow-caps](../../../../design/verification/hollow-caps/README.md).

## Who is right

Everybody. The gatherer has picked pale tinder caps on the way to the spring since they could walk.
Dried, the caps burn all night without smoke: in the lamps of Brassleaf, and over the nests of the
clinic, where the small ones breathe easier for it. The doctor needs them, and has set the gatherer's
arm, the second this year. Antlermoth wants nothing from anybody. Under each cap one of its young sleeps.

## What has to be known first

1. The water of the spring is given away. Until then nobody gathers in the Hollow, and the gatherer is not in town.
2. The gatherer, by the clinic with an arm in a sling, and the doctor were both heard.
3. The familiar listens. Then Antlermoth comes to the caps, lowers its crown over them and shows what
   lies under them, without a word. A familiar that cannot listen yet does not understand it, and the caps say so.

The caps are where it is decided. Until then they say what is missing. They name every cost before they
ask, "Not yet" comes first, and the answer is for good.

## Antlermoth's question

The caps open at the same time as Antlermoth's question, who shall be there after it, and the player
may come to the caps first. The lanterns end that talk too. So while the question is open, asked and
not answered, the caps add one more line after the cost of the light: "It has asked you something. It
will not be here to hear the answer." After the lanterns the journal closes the talk in ink: "It asked
something. Nobody answered, and it is gone." No stone comes up, and nothing leads back to it. Whoever
chose the light before it asked anything finds no question in the journal at all, and whoever never
listened to it at all finds its name there in ink, and only that it went into the dark and showed
nobody anything. An answer given
before stays, and so does its stone. Leaving the Hollow to it, or gathering while it sleeps, changes
nothing about the talk: it still asks. Nothing else in the game needs the answer or the stone.

## The answers

| | Drive it away with light | Leave the Hollow to it | Gather only while it sleeps |
| --- | --- | --- | --- |
| In the Hollow | three lanterns, stumps of caps | the caps in rings, with the young under them | half of each ring cut, a sign on the root |
| Antlermoth | gone, and with it every later talk with it | stays | stays |
| Its question | unanswered for good, if it was still open | still open | still open |
| The gatherer | well, a full basket | gone to the farms | well, half a basket |
| The clinic | caps every night | tallow | caps on the worst nights |
| Town | the lamps burn caps | tallow in the lamps | caps on the long nights only |

All of it hangs on one saved fact, `hollow_caps`, and so is still there after a restart. The answer in
between also saves the day on which the sign was last made, `hollow_sign_day`.
The gatherer, the doctor, the elder, the child and the porter speak of it, and so does the familiar; the
journal has a page for each answer.

## Why gathering by its sleep is not the right answer

It gives everybody less, and it has to be kept up. The sign holds for three days after it was made. Then
the gatherer goes in alone in daylight, is thrown down again, and brings nothing home; the doctor says so.
Whoever goes back to the caps makes the sign again, and it holds for three more days.

## Older games

The question waits for whoever has calmed Antlermoth and given the water away, also in a game saved by an
older version. Whoever never goes back to the caps loses nothing: Antlermoth stays, and nothing else changes.
`tests/test_hollow_decision.gd` plays all three answers, the faded sign, a restart and such an older game.
