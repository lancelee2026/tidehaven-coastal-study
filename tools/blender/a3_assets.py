"""Shared A3 placement metadata and historical scene layers."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BASELINE = ROOT / 'art/Tidehaven Cove.blend'
CANDIDATE = ROOT / 'art/Tidehaven Cove A3.blend'

SOURCES = {
    'innerscene-ivory-range': ('innerscene-ivory-range', 'source.glb', 'Ivory range with oven'),
    'tevy-kitchen-sink-inset': ('kitchen-base-unit-sink', 'decoded.glb', 'Oak inset sink and mixer'),
    'tevy-cream-kettle': ('cream-dome-kettle', 'decoded.glb', 'Cream dome kettle'),
    'tevy-pine-bread-board': ('pine-bread-board', 'decoded.glb', 'Pine bread board'),
    'polyhaven-floral-tea-set': ('tea-set-01', 'tea_set_01.gltf', 'Floral ceramic tea set'),
    'tevy-potted-aspidistra': ('potted-aspidistra', 'decoded.glb', 'Potted aspidistra'),
    'tevy-lying-book-stack': ('lying-book-stack', 'decoded.glb', 'Lying book stack'),
}

PLACEMENTS = {
    'kitchenRange':'innerscene-ivory-range',
    'kitchenSink':'tevy-kitchen-sink-inset',
    'kitchenKettle':'tevy-cream-kettle',
    'kitchenBoard':'tevy-pine-bread-board',
    'kitchenTeaSet':'polyhaven-floral-tea-set',
    'kitchenPlant':'tevy-potted-aspidistra',
    'livingBookStack':'tevy-lying-book-stack',
}

KITCHEN = (
    'Cabinet | blue inset fronts', 'Cabinet | cooktop and brass tap',
    'Cabinet | open racks and brackets', 'Cabinet | trailing indoor vine',
    'Cabinet | kitchen prep and crockery', 'Collected | blue-enamel-coffee-pot',
)
ARCHIVES = {
    'legacy-a-kitchen': 'A kitchen cabinetry, appliances and ceramic styling',
    'legacy-a-bookshelf-styling': 'A bookcase volumes',
    'legacy-a-kitchen-plant': 'A counter houseplant',
}


def retired_layer(obj):
    if obj.name.startswith(KITCHEN):
        return 'legacy-a-kitchen'
    if obj.name.startswith('Collected | open bookcase volume set') and 3.7 < obj.location.z < 3.9:
        return 'legacy-a-bookshelf-styling'
    if obj.name.startswith('Collected | potted-houseplant') and obj.location.y > 6.7:
        return 'legacy-a-kitchen-plant'
    return None
