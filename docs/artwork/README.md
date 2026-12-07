# Ippo's icon

A ribbon folded into one step: 一歩, "one step". A solid with flat
faces, seen in true isometric, in six flat colors on a night-navy
ground. Everything below is enough to redraw it exactly in any tool.
`launcher-icon.svg` is the reference drawing.

## The shape

Measured in R, the length of one step.

| Measure | Value |
| --- | --- |
| Run of each step (depth of each top) | R |
| Rise of the step | R |
| Ribbon thickness | 0.36 R |
| Ribbon width | 1.8 R |
| Bevel | 45°, 0.025 R wide, on every outward edge (the inside corners stay sharp) |

Side view (the profile, extruded across the width), from the front
bottom corner, going up and back, in R:

```
(0, 0) → (0, 0.36) → (−1, 0.36) → (−1, 1.36) → (−2, 1.36)
→ (−2, 1) → (−1.36, 1) → (−1.36, 0) → back to the start
```

The lower step is in front; the step climbs away from the viewer and
to the right.

## The view

True isometric: turned 45°, looking down 35.26° (each axis at 120° to
the others), no perspective. The top faces, the riser's face and the
right-hand end are the three visible sides.

## The colors

Each face takes the color of the direction it faces:

| Face | Color |
| --- | --- |
| Tops (face up) | `#C4D0FF` |
| Fronts: the riser and the front edges (face the viewer) | `#6680EC` |
| Ends (face right) | `#34419C` |
| Bevel between a top and a front (catches the light) | `#EEF2FF` |
| Bevel between a top and an end | `#8FA2F5` |
| Bevel between a front and an end (upright edges) | `#4A5CC4` |
| Ground, top to bottom | `#171C42` → `#0A0D22` |

In one color (Android's themed icons), the same six faces use the
strengths 82 %, 60 %, 36 %, 100 %, 72 % and 48 %.

## On the icon

On Android's 108 × 108 adaptive-icon grid the step fills the middle
50 × 50, centered, well inside the 66 × 66 that launchers never cut, so
it works in round, squircle and square icons.
