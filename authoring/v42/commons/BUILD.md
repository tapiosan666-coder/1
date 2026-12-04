# Commercial arcade and atrium fixtures

The baked scenes in `assets/v42/commons` run directly in Godot 4.6.3. The district streamer reads `index.json`. Each cell contains native meshes and the furniture's contact shapes. The seasonal paper reads the mall's `mall_season` shader parameter. The clock workshop uses the same civil clock as the plaza chime. Its 18-, 13- and 11-tooth wheels mesh on matching pitch circles.

## Rebuild from the approved positions

From the project root, use an empty working directory outside the project. The scripts below use Python with NumPy and Pillow, Noto Sans CJK Regular and DejaVu Serif at the paths declared in `print_atlas.py`. The illustrations, shop furniture, clock parts, cloth and lettering compositions are original. Only rasterized lettering is included in the shipped texture.

```sh
workdir=/tmp/fy-arcade-build
mkdir -p "$workdir"
python authoring/v42/commons/print_atlas.py "$workdir"
python authoring/v42/commons/fabricate.py "$workdir"
godot --headless --path . --script res://authoring/v42/commons/bake.gd -- "$workdir"
godot --headless --path . --script res://authoring/v42/commons/clock_check.gd -- "$workdir/clock.json"
godot --headless --fixed-fps 60 --path . --script res://authoring/v42/commons/verify.gd -- "$workdir"
```

`installations.json` records the selected sites, physical floor height, orientation, merchant context, installation type and customer position. The fabrication pass also writes the seat, service and browsing positions used by the visitor authoring tools.

## Reassess the floor plan

`plan.py` samples the public navigation floor of all 15 levels against store plots, route corridors, historic and active escalator positions, real staff and customer entrances, designated event areas and 5,000 search movements. It requires Shapely 2.x. Re-plan against the frozen v41 base collisions so the proposed installations cannot exclude their own locations. Run `survey.gd -- candidates.json supported.json` from Godot, passing absolute paths, then `select_sites.py WORKDIR`. The special B1 market uses the existing wall rails and island fittings. Roof installation sites avoid the unapproved structural area. `verify.gd` checks the resulting scenes together with all nearby released geometry, and emits per-site and per-activity results. The walking tests cover a local 2.1 m customer crossing at each installation.

## C basement gift atelier

The west service corridor opposite CB1-CW-1 and CB1-CW-2 has three fitted stations for tea and pastry samples, wrapping paper and ribbon, and parcel collection. They are attached to the visitor face of the 35.73 m retaining wall. Their individual lengths preserve the old furniture, the route to both storefronts and the standing space of nearby search target 79. Compile this finish after the base districts.

```sh
python authoring/v42/commons/gift_gallery.py "$workdir"
godot --headless --path . --script res://authoring/v42/commons/bake_gifts.gd -- "$workdir"
godot --headless --fixed-fps 60 --path . --script res://authoring/v42/commons/wall_survey.gd -- "$workdir/wall-datum.json"
godot --headless --fixed-fps 60 --path . --script res://authoring/v42/commons/gifts_validate.gd -- "$workdir/gift-walk.json" "$workdir/gifts.json"
```

The enclosure survey samples every 0.5 m along the wall. The final verification moves the real player capsule along the hall in both directions, tests the three browsing faces and sweeps registered logistics, customer, search-target and doorway spaces against the added cases.
