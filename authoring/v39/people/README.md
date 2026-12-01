# v39 shopper asset sources

The project already contains the runtime GLBs, streetwear and groom resources. These authoring steps reproduce them from the included v18–v20 donors. Run from the Godot project root with an empty temporary directory, Blender, Godot 4.6.3, Python, NumPy and SciPy.

```sh
work="$(mktemp -d)"
godot --headless --script authoring/v39/people/export_donor.gd -- "$work"
blender -b -P authoring/v39/people/retopology.py -- "$PWD" "$work"
python authoring/v39/people/build_wardrobe.py "$PWD" "$work"
python authoring/v39/people/groom.py "$work"
godot --headless --script authoring/v39/people/bake_tailoring.gd -- "$work"
godot --headless --script authoring/v39/people/bake_grooms.gd -- "$work"
godot --headless --editor --import
```

The Blender pass reduces weighted garments with UV seams preserved. The studio fits retain their original performer skeleton and share three facial targets. Streetwear and groom resources include mesh LODs. Distribution credits are in `licenses/V39-people.md`.
