"""Author the installed return banks. Input is v40 before transfer correction."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
CONTEXT = ROOT / 'assets/v30/world/context.json'
DESIGN = ROOT / 'source/v40_stream/movement_es.json'
# Each pair is positioned against a common two-storey landing. C east retains
# its original dedicated lift and stair; the escalator interchange is at C north.
LAYOUT = {
    'A-E1--1': ((330,-32.2), (330,-29.65), (1,0)),
    'A-E2--1': ((574,-5.5), (574,-8.05), (-1,0)),
    'A-E2-1': ((574,-5.5), (574,-8.05), (-1,0)),
    'A-E3-0': ((457.5,131), (460.05,131), (0,-1)),
    'A-E3-2': ((457.5,131), (460.05,131), (0,-1)),
    'E2-23': ((-17.5,17), (-14.95,17), (0,-1)),
    'E3-23': ((150.178,-29.803), (151.453,-27.595), (-.8660254038,.5)),
    'CE12': ((-75.5,-368), (-75.5,-370.55), (-1,0))
}

def main():
    context = json.loads(CONTEXT.read_text())
    saved = json.loads(DESIGN.read_text()) if DESIGN.exists() else {}
    originals = {r['id']:r['before'] for r in saved.get('moves',[])}
    moves = []
    for row in context['manifest']['escalators']:
        stem, direction = row['id'].rsplit('-',1)
        if stem not in LAYOUT:
            continue
        before = originals.get(row['id'],row.copy())
        up, down, axis = LAYOUT[stem]
        x,z = up if direction=='UP' else down
        ux,uz = axis
        reach = row['run_m']/2 + 1.9
        row.update(interchange_v40=True,c=[x,before['low_y'],z],u=list(axis),
                   test_start=[round(x-ux*reach,5),before['low_y'],round(z-uz*reach,5)],
                   test_end=[round(x+ux*reach,5),before['high_y'],round(z+uz*reach,5)])
        moves.append(dict(id=row['id'], before=before, after=dict(row)))
    assert len(moves)==16 and len(context['manifest']['escalators'])==42
    DESIGN.write_text(json.dumps(dict(version=1,cut=dict(side=1.04,start=-1.4,end_extra=.05),moves=moves),indent=2)+'\n')
    CONTEXT.write_text(json.dumps(context,ensure_ascii=False,separators=(',',':')))

if __name__=='__main__':
    main()
