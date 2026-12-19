# Slice 362 · Cute paths and palette

Enable with `-- cute_look=1` or the cute look setting. The swatches in
`scripts/world/cute_look.gd` are sRGB inputs. Lighting and tone mapping
affect the final pixels.

| Surface | Hex |
| --- | --- |
| Packed sand and plazas | #EBD6AA |
| Path rim | #CFA978 |
| Peach clay | #D99A72 |
| Badlands | #C9806A |
| Basalt Ridge | #927E8C |
| Frost Flats | #CCC5E1 |
| Landing Field | #D99A72 |
| Lab Quarter | #D3AA91 |
| Farm lawn | #8FBF7A |
| Sky and horizon | #B7D7F3 → #FFDFCB |
| Haze | #EFD9E2 |
| Map frame | #835344 |
| Sun and ambient accent | #FFF0D8, #C9B8E8 |

Tangent arcs round bends and semicircular ends overlap at junctions.
The centre rises 5.5 cm above the edges. Paths and plazas transition
from sand to a warm rim over 10 cm, then feather into the terrain over
24 cm. The shader uses the larger inset where the two meet. The ribbon
supplies all road colour so there is no offset ground stripe. Gameplay
paths and collision are unchanged.

Clear-day haze starts 60 m from the camera and reaches 6% at 120 m.
The camera follows its target at 40 m. The warm lower sky frames the map.
