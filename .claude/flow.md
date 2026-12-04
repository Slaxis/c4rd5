# Flow · c4rd5

What is this project's, for the Flow skills (`~/.claude/skills/flow/contract.md`). When this file and a skill
disagree, this file wins here.

## What it is

The cards as a composite on top of D5Star: `Card`, a native Thing a game registers in its `d5star.json`, with `Purse` and `Affinity`. It knows no rule and no currency of a game.

It was born in `engine/c4rd5` of Scrap Tribes (`Slaxis/ScrapWarriorsOne`, branch `tribes`), 7 commits, and left with its history on 2026-12-03. It is changed **only here**, in
`Gaming/libs/c4rd5`, by the session opened in `Gaming/`. A game mounts it as a git submodule at `engine/c4rd5`,
pinned to a tag, and never edits it: it asks with a row `R<n>` of its own roadmap, to `c4rd5`.

It needs D5Star (`Gaming/d5star`), 0.17.0 or later, in the same Godot project. It has no checkout of it: `uses` is
empty.

## Where things live

| Path | What |
|---|---|
| `card.gd` | `Card`: a Mechanic a Thing plays, with `cost` and the hooks `can`, `resolve`, `score`, `targets` |
| `purse.gd` | `Purse`: what pays a cost |
| `affinity.gd` | `Affinity` |
| `VERSION` | the version, `x.y.z` |
| `docs/ROADMAP.md`, `docs/CHECKLIST.md` | the plan |

Reference: `docs/C4RD5.md` of Scrap Tribes, until it moves here.

## Ids and areas

`K`: the lib (cards). `T`: tools and process. `T1` is the author's hand test.

## How behavior is written

GDScript, Godot official style, type hints everywhere. A game registers the native by path (`"natives": { "card": "res://engine/c4rd5/card.gd" }`), so the file names are part of the API: renaming one is a breaking change and moves `y`.

## Validation

The suite still lives in the game: `tests/test_purse.gd` of Scrap Tribes, and the card tests of its content. So a change here is proved in a game: check out the feature branch in the game's submodule and run
that game's suite. That is the game's session, or the author; this session does not write in a game. A host project
of the engine level, to run the libs' suites with no game, is `T3` of D5Star's roadmap.

## Version and build

- The version is `VERSION`. A release is the tag `v<version>` on `main`: the tag is what a game pins, and what
  `flow.py` reads to say a delivery is in use.
- None: the lib is its source.
- A change that breaks a game's code or content moves `y` and says so in its merge commit; `x` stays 0 until the author says.
- `ship: direct` ([D] 2026-12-04, as D5Star: "o fluxo de PR nao faz sentido no /flow indie"): `/feature` merges each
  feature into `dev` with a merge commit that cites its id. A rehearsal tag, `v<version>-rc.<n>` on `dev`, is what a
  game pins while it proves a change; the release is still the tag on `main`, after the proof.

## Commits

In Portuguese, as the history that came from the game; they start with the ids (`K3: ...`). A commit
that answers a request names it (`sw1:R2`). **Pushing a feature branch and `dev` is the author's standing word** ([D] 2026-12-04): `/feature` pushes when it
closes. `main` and its tag wait for `/release --close --act` or the author's word. `gh` is not installed.

## Subagents

No recipe yet: serial, in the main session.

## Closing report

To the author, in Portuguese: what changed, the version and the tag, which games use the lib and the line each one
runs to take it (`git -C engine/c4rd5 fetch --tags && git -C engine/c4rd5 checkout v<version>`, then
`git add engine/c4rd5`).
