# Tenant signs and architectural finishes

The existing brand-sheet UVs, reference prices and names are canonical. The
artwork and profiles are original to this project. The baked sign sheets use
SIL Open Font License Noto Sans CJK JP and Noto Serif CJK JP outlines. No font
software or third-party brand marks are packaged here. The stone, wood and
plaster under the inlays retain the sources recorded in the v14/v38 catalogs.

To reproduce the painted sheets, run `python retail_marks.py` and
`python merchandise_tickets.py` in this directory with Pillow, fontTools, and
Noto CJK installed. Set `NOTO_CJK_FONTS` to the font directory if needed. The
nameboards use the measured width and height in `sign-aspects.json`. The print
uses the registered sign width for an unmeasured face.

To rebuild the three-dimensional frames, run Godot 4.6.3 from the project root
on a rendering device. The renderer must expose actual MultiMesh transforms.

```sh
godot --script res://authoring/v41/surfaces/survey_nameboards.gd -- /tmp/sign-faces.json
godot --headless --script res://authoring/v41/surfaces/bake_nameboards.gd -- /tmp/sign-faces.json /tmp
```

The baker uses the UV tile and four measured corners of the principal sign
plane. It rejects a nonrectangular primary plane, an off-axis measurement, a
false match at another entrance, or insufficient overhead clearance. Read
`/tmp/native-nameboards.json` to identify exactly which tenants received
metalwork. The original panels carry the printed sign in all cases.
