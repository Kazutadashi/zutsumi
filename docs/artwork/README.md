# Zutsumi's icon

A ribbon folded into one step: 一歩, "one step". A solid with flat
faces, seen in true isometric, in three grays on a near-black ground.
Everything below is enough to redraw it exactly in any tool.
`launcher-icon.svg` is the reference drawing.

![The icon's construction: the solid with its axes, every length in R,
the profile, the projection and the colors](construction.svg)

`construction.svg` is the construction sheet: the solid on its
isometric grid, the three axes and their angles, every length as a
multiple of R, the profile, the formula that places every point, its
place on the adaptive icon, and the colors.

## The formula

Every corner of the icon is one point of the profile (below) at one
end of the ribbon, projected the same way. With `b` back from the front
edge, `v` up and `w` across the ribbon, all in R, on a canvas whose y
points down:

```
P(b, v, w) = O + ( (b + w)·R·cos 30°,  (w − b)·R·sin 30° − v·R )
```

On Android's 108 × 108 grid, R = 50 / (3.8 · cos 30°) ≈ 15.193 (the
step is then 50 wide) and O = (29, 54 + 0.73R) ≈ (29, 65.09), which
centers it at (54, 54). The points of `launcher-icon.svg` are exactly
these, rounded to two decimals.

## The shape

Measured in R, the length of one step.

| Measure | Value |
| --- | --- |
| Run of each step (depth of each top) | R |
| Rise of the step | R |
| Ribbon thickness | 0.36 R |
| Ribbon width | 1.8 R |
| Edges | Sharp: no bevel or rounding |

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
| Tops (face up) | `#F2F2F4` |
| Fronts: the riser and the front edge (face the viewer) | `#A9AAB4` |
| Ends (face right) | `#5B5D6B` |
| Ground, top to bottom | `#1C1D24` → `#0D0E12` |

In one color (Android's themed icons), the same faces use the
strengths 100 %, 60 % and 35 %.

## On the icon

On Android's 108 × 108 adaptive-icon grid the step fills the middle
50 × 50, centered, well inside the 66 × 66 that launchers never cut, so
it works in round, squircle and square icons.
