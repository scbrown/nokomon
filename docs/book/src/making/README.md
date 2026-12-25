# Making it

These chapters say how the game works inside and why. Whoever changes a rule changes its chapter in the same step.

- **[The vision](../../../../VISION.md) comes first.** Nothing here may go against it.
- **Proposal** beside a sentence means that the vision does not settle it. It is in the game now, and the owner may change it.
- **Every fact stands in one place.** Other chapters link to it. Numbers that the game reads stand in `src/data/`, and
  the tables for players are written from there.
- **[Open, test and build](build.md)** says how to run the game from its source.

| If you want to | Read |
| --- | --- |
| run one part, its tests or its pictures | [Try one part alone](one-part.md) |
| know how a picture is made | [Where every picture comes from](pictures.md) |
| add a creature, a place, a sound, a line or a test | [How to make one more](one-more.md) |
| know what happens in which order | [The story in one play-through](story.md) |
| change a number in a battle | [Battle rules](battle-rules.md), [Progress](progress.md) |
| know which file is responsible | [Data and code](data.md), [Features of the world](features.md) |
| put something on the map | [Map](map.md) |
| draw | [Art](art.md) |
| see what is still missing | [The vision against the game](vision-check.md) |

## This book

```sh
mdbook build docs/book            # to build/book/; mdBook 0.5
python3 scripts/build_book.py     # write its tables and pictures from the data again
python3 tests/test_book.py        # what CI asks: pages, links, pictures and tables
```

A new page needs a line in `SUMMARY.md`. A table that exists as data has a mark
in its page, and only the script writes between the marks. Pages link to files of the repository as they
do on GitHub; `scripts/book_links.py` takes care of them in the built book.
It also gives [Ask the book](../ask.md) its field, with the answers from all pages as they are.
