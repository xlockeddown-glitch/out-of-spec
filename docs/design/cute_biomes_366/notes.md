# Slice 366: cute-look biome identity

All behind the cute-look switch (`-- cute_look=1`). Compare `sheet.png` (full size in `before/` and `after/`).

- Olympus: warm rust strata (`rust_strata` in `cute_rock.gdshader`), warm light and plum backdrop.
- Tunnels: lavender rock, violet and aqua crystal clusters along the walls with a soft glow.
- Crystal cave: new grotto model (`_grotto` in `tools/voxgen/cute_nature.py`), larger, with big crystals at the mouth.

## Who built it

gpt-6.3-astra (router job 1219-205147-fc86, first two attempts, both timed out with their work left in the worktree).
The same job then fell through to Grok, which edited the art. Grok is not wanted for art, so all of its edits
were reverted from its session history before this commit. Claude only did cleanup.

## Astra score (gpt-6.3-astra, router job 1219-223157-a6d0)

| Criterion | Before | After |
|---|---:|---:|
| Distinctive geometry | 4 | 7 |
| Character appeal | 4 | 8 |
| Colour and lighting | 4 | 9 |
| Environmental identity | 3 | 8 |
| Readability and humour | 5 | 8 |
| **Total** | **20** | **40** |

Target was 42. Still weak:
1. The cave reads as a decorated corner of the tunnels: needs a deeper recess and a darker indigo palette.
2. Crystals could be wider with rounder tips.
3. Olympus highlights lean orange; more terracotta midtones would help.
