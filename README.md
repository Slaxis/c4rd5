# C4RD5

The cards as a composite on top of D5Star: `Card`, a native Thing a game registers in its `d5star.json`, with `Purse` and `Affinity`. It knows no rule and no currency of a game.

- **Needs:** Godot 4.7 and [D5Star](https://github.com/Slaxis/d5star) 0.18 (`v0.18.0-rc.1` or later), at `res://addons/d5star/`.
- **Mounts at:** `res://engine/c4rd5/`, as a git submodule pinned to a tag `v<version>` (the version is in `VERSION`).
- **Reference:** `docs/C4RD5.md` of Scrap Tribes, until it moves here.

GDScript has no namespaces: every `class_name` of this lib is reserved in the whole project.
