"""Extract the G33-B graph from the byte-pinned script and audit player-visible fields."""
import argparse
import hashlib
import json
import re

from story_data import ROOT, DATA, choice, table

SCRIPT = ROOT / 'docs/story/Tidehaven-G33B-NARRATIVE-SCRIPT-v0.3.md'
SCRIPT_SHA256 = '3108da19bca54be6b94a748a27945d89d7f13df3ced982d6b9f33e0855e4ef2f'
OVERLAY = DATA / 'g33b_town_story.json'
AUDIT = ROOT / 'handoff/evidence/g33b/text-fields.json'
GROUPS = (
    ('D', 'fish_shopkeeper', '老陈', 'bay_fisher', 'D_SUPPLY', 'D_PRICE', 'D_DONE'),
    ('E', 'repair_keeper', '小满', 'grocery_keeper', 'E_DIAGNOSE', 'E_FIX', 'E_DONE'),
    ('F', 'craft_keeper', '阿禾', 'cafe_keeper', 'F_LIGHT', 'F_STONES', 'F_DONE'),
)


def compile_story():
    assert hashlib.sha256(SCRIPT.read_bytes()).hexdigest() == SCRIPT_SHA256
    script = SCRIPT.read_text()
    aliases = {alias: tag for tag, alias in re.findall(r'`(g33_\w+)` \(([DEF]_\w+)\)', script)}
    assert len(aliases) == 9 and len(set(aliases.values())) == 9
    overlay = {'version': 1, 'relationshipStories': {}, 'contexts': {}, 'nodes': []}
    fields = []

    def record(base_line, section, field, exact):
        matching = [i for i, line in enumerate(section.splitlines()) if exact in line]
        assert len(matching) == 1, (field, exact, matching)
        fields.append({'line': base_line + matching[0], 'field': field, 'value': exact})

    for prefix, resident, speaker, neighbor, first, second, done in GROUPS:
        overlay['relationshipStories'][resident] = {
            'first': [aliases[first], aliases[second]], 'done': aliases[done],
        }
        sections = {m[1]: m for m in re.finditer(
            rf'^### ({prefix}\d{{2}}) `(g33_\w+)`\n(.*?)(?=^##|\Z)', script, re.M | re.S)}
        assert set(sections) == {f'{prefix}{i:02}' for i in range(8)}
        for i in range(8):
            m = sections[f'{prefix}{i:02}']
            id, body = m[2], m[3]
            source_line = script.count('\n', 0, m.start(3)) + 1
            row = {'id': id, 'speaker': resident, 'choices': []}
            if i == 0:
                row['text'] = re.search(r'^首次：(.*)$', body, re.M)[1]
                row['familiarText'] = re.search(r'^熟人：(.*)$', body, re.M)[1]
            elif i in (4, 5):
                variants = dict(re.findall(rf'^({first}|{second}) 版本：(.*)$', body, re.M))
                assert set(variants) == {first, second}
                row['text'] = variants[first]
                row['textByTag'] = {aliases[k]: v for k, v in variants.items()}
                for tag, value in row['textByTag'].items():
                    record(source_line, body, f'{id}.textByTag.{tag}', value)
            else:
                row['text'] = re.search(rf'^{speaker}：(.*)$', body, re.M)[1]
            record(source_line, body, f'{id}.text', row['text'])
            if 'familiarText' in row:
                record(source_line, body, f'{id}.familiarText', row['familiarText'])

            def node(ref):
                return sections[ref][2]

            if i == 0:
                values = list(table(body, 3))[1:]
                assert [v[0] for v in values] == ['无首选', f'{first} 未完成', f'{second} 未完成', done, '无条件']
                for (_, label, target), condition, tag in zip(
                    values, ['story_new', 'story_pending', 'story_pending', 'story_done', ''],
                    ['', first, second, '', ''], strict=True,
                ):
                    if condition:
                        extra = {'tag': aliases[tag]} if tag else {}
                        row['choices'].append(choice(label, node(target), when=condition, **extra))
                    else:
                        assert target == '关闭'
                        row['choices'].append(choice(label, effect='close'))
            elif i == 1:
                values = list(table(body, 3))[1:]
                assert [v[2] for v in values] == [first, second, '无']
                for label, target, tag in values:
                    result = choice(label, effect='close') if target == '关闭' else choice(label, node(target), setTag=aliases[tag])
                    row['choices'].append(result)
            else:
                for condition, label, action in re.findall(r'^- (（已认识[^）]+）)?「([^」]+)」→ (.*)$', body, re.M):
                    if action.startswith('关闭'):
                        result = choice(label, effect='close')
                    elif action.startswith(done + '，关闭'):
                        result = choice(label, effect='close', setTag=aliases[done])
                    else:
                        result = choice(label, node(re.match(r'^[DEF]\d{2}', action)[0]))
                        if condition:
                            assert i == 5
                            result.update(when='knows_resident', resident=neighbor)
                    row['choices'].append(result)
            assert len(row['choices']) == (5 if i == 0 else 3 if i in (1, 5) else 2 if i in (2, 3, 4) else 1)
            assert any(c.get('effect') == 'close' and not c.get('when') and not c.get('setTag') for c in row['choices'])
            for index, result in enumerate(row['choices']):
                record(source_line, body, f'{id}.choices.{index}.label', result['label'])
            overlay['nodes'].append(row)

        m = re.search(rf'^### {prefix} 上下文[^\n]*\n(.*?)(?=^##|\Z)', script, re.M | re.S)
        context = dict(list(table(m[1], 2))[1:])
        assert set(context) == {'work', 'rest', 'observe', 'wet'}
        for key, exact in context.items():
            record(script.count('\n', 0, m.start(1)) + 1, m[1], f'{resident}.contexts.{key}', exact)
        overlay['contexts'][resident] = context
    assert len({n['id'] for n in overlay['nodes']}) == 24
    return overlay, {
        'source': str(SCRIPT.relative_to(ROOT)), 'sourceSHA256': SCRIPT_SHA256,
        'overlay': str(OVERLAY.relative_to(ROOT)), 'nodes': 24, 'tags': 9, 'contexts': 12,
        'runtimeUiAndState': 'NOT_RUN', 'fieldCount': len(fields), 'fields': fields,
    }


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--write', action='store_true')
    args = parser.parse_args()
    for path, payload in zip((OVERLAY, AUDIT), compile_story(), strict=True):
        expected = json.dumps(payload, ensure_ascii=False, indent=2) + '\n'
        if args.write:
            path.write_text(expected)
        else:
            assert path.read_text() == expected, f'Frozen-source drift in {path.name}'
