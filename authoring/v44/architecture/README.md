# Clock market and passages

The input meshes are metric, Y-up and built in site coordinates. Each AB or BC bay is centered on its measured landmark in source/v39architecture/landmarks.json. The clock is centered at X0, Z5.51. Casting, dial plane, moving hands and pendulum are separate meshes. Only the replacement bows rise above the third-floor sightline. The nine original stall locations, food models, counters and the performance stage are preserved.

To regenerate, use Python with NumPy, SciPy and Pillow, a Godot 4.6.3 import of the project, and FFmpeg for audio. From the project root run the following with a writable temporary directory.

```sh
python authoring/v43/horology/model.py /tmp/clock
godot --headless --path . --script res://authoring/v43/horology/bake.gd -- /tmp/clock
python authoring/v44/architecture/workshop.py /tmp/joinery
godot --path . --script res://authoring/v44/architecture/bake.gd -- /tmp/joinery
python authoring/v44/architecture/sound.py /tmp/span-audio
godot --headless --path . --script res://authoring/v44/architecture/sound.gd -- /tmp/span-audio
```

The joinery bake needs a real rendering backend to read the matrices of the source MultiMeshes. Save the native event, then rebuild the v44 arrival page whose source hash changed. The open booths share physical shapes by fitted counter type. Their printed nameplates face the original customer aisle. The historic v43 commit retains the pre-construction meshes. Packaged players do not run any of these build commands.
