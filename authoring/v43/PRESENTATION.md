# v43 public areas, lighting and sound

Start from the repository root, with Python, NumPy, SciPy, Pillow, FFmpeg and
Godot 4.6.3. Generated native scenes, textures, sound resources and lighting
data are already part of the game. No authoring tools are required to play.

## Atrium

Run `python authoring/v43/horology/model.py /tmp/horology`, then
`godot --headless -s res://authoring/v43/horology/bake.gd -- /tmp/horology`.
The mesh follows the B gallery's 24 × 19 m slab opening. The four independently
oriented dials read the shared mall clock; its hands and pendulum have separate
pivots. The existing landmark catalogue entry points to the replacement scene.

## Lighting and printed editions

Generate the angular horizon silhouette with `python authoring/v43/lighting/skyline.py /tmp/sky`
and run `godot --headless -s res://authoring/v43/lighting/bake.gd -- /tmp/sky/silhouette.png`.
`python authoring/v43/lighting/shelf_sources.py` rebuilds the positions of
the actual illuminated casing bars from the surveyed retail bays.
`python authoring/v43/printshop/editions.py /tmp/editions` sets the artwork
and existing wayfinding text. Then run
`godot --headless -s res://authoring/v43/printshop/bake.gd -- /tmp/editions`.
The authored six-subject plate is in printshop/makers.webp.

## Audio

The voice and dictionary are production tools. Their dependencies can be
unpacked locally from the Debian open-jtalk, libhtsengine1,
open-jtalk-mecab-naist-jdic and hts-voice-nitech-jp-atr503-m001 packages.
Run `python authoring/v43/soundstage/score.py /tmp/foley --tts-root /path/to/unpacked-debs`,
then `godot --headless -s res://authoring/v43/soundstage/bake.gd -- /tmp/foley`.
`python authoring/v43/soundstage/sources.py` rebuilds the physical emitter
catalogue. The game mixes at most four local programmes, using pooled players,
an indoor retail bus, an atrium bus and the existing occluded-wall bus.
See ASSET-CREDITS.txt for the voice, fonts and illustration credits.

Building the C resort, store assets and life catalogue is documented in their
respective authoring folders. The original game configuration keeps the v39
user directory so existing saves and settings remain accessible.
