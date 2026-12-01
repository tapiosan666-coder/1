# V39 retail authoring

The playable project already contains the baked meshes and materials. The authoring tools are for editing the stock, services and signs. The metre-based merchandise profiles, display typography, prints, fixtures and product drawings are original to this project. The graphics authoring scripts use Python 3, NumPy, Pillow, Shapely 2 and installed DejaVu font faces. Mesh baking uses Godot 4.6.3.

## Rebuild a collection

1. Edit the product profiles in `merchandise.py`, and the trading schedules or fixture geometry in `refit_cases.py` and `services.py`. Use `source/v39retail/host-bounds.json` and the collision solids from v36 as constraints. Those bounds were recorded from the original host resources.
2. Run `print_campaign.py` and `brand_editions.py`. Run Godot's `build_brand_material.gd` under a rendering display to regenerate the compressed, shared print material.
3. Run `refit_cases.py /tmp/v39-cases`, `services.py /tmp/v39-services` and `ovelist_coffee.py /tmp/v39-services`. Bake the first folder with `godot --script authoring/v39retail/bake_displays.gd -- /tmp/v39-cases res://assets/v36/studios/`, and the second with `/tmp/v39-services res://assets/v39retail/`. Baking preserves the resource ID when replacing an existing mesh.
4. The roastery rack replaces one original mesh instance in its packed district. `replace_roastery.gd` tests both its original resource and exact world position. Rerunning it after installation leaves the rack in place. Its collision remains in the original district.
5. Run `coverage.py` and `shop_cards.py` after any program changes. Run `validate_meshes.gd` under a native renderer and regenerate any affected spawn-sale caches before shipping.

## Relocate service stations

`plan_services.py` proposes candidate locations using the tenant polygon, entrances, previous furniture, service areas, shopper movement and checkout geometry. `survey_services.gd` tests the candidates in the playable streamed world, using floor, support and customer-space queries. Run the survey in a copy with the retail-service runtime disabled using the user argument `--v39-retail-survey`, after the input/output arguments. Use the ordinary plan first. Calling `plan_services.py /tmp/v39-small.json` produces constrained alternatives for remaining unserved stores. Merge accepted survey records, number their indices in array order, then regenerate the service meshes and coverage.

`qa_service_access.gd` checks the final installation, standing-space capsule and floor at every shop service point with v39 loaded. It takes an absolute output filename after Godot's `--`. `qa_shop_cards.gd` exercises customer-facing U-key guides at real stations in all three wings. These checks cover geometry and interaction. They do not establish individual artistic approval for every tenant.
