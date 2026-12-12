"""Compile/check the authorized text overlay and produce the field audit."""
import argparse
from collections import deque
import hashlib
import itertools
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[3]
DATA = ROOT / 'godot/assets/data'
SCRIPT = ROOT / 'docs/story/CHAPTER01-NARRATIVE-SCRIPT.md'
OVERLAY = DATA / 'g33_town_story.json'
AUDIT = ROOT / 'handoff/evidence/g33/a/text-fields.json'

def load(path):
    return json.loads(path.read_text())

def table(text, fields):
    for line in text.splitlines():
        if line.startswith('| ') and line.rstrip().endswith('|'):
            cols = [part.strip() for part in line.strip().strip('|').split('|')]
            if len(cols) == fields:
                yield cols

def choice(label, next_id='', effect='', **extra):
    row = {'label': label, **extra}
    if next_id:
        row['next'] = next_id
    if effect:
        row['effect'] = effect
    return row

def compile_story():
    approved = SCRIPT.read_text()
    parts = re.split(r'^## [2-6]\. ', approved, flags=re.M)
    _, main, old, context, optional, _ = parts
    sections = {m[1]: (m[2], m[3]) for m in re.finditer(
        r'^#### ([ABC]\d{2}) `([^\x60]+)`\n(.*?)(?=^#{2,4} |\Z)', optional, re.M | re.S)}
    aliases = {row[0]: row[1] for row in table(optional, 3) if row[1].startswith('g33_')}
    assert len(aliases) == 9 and len(sections) == 19
    groups = [
        ('A', 'cafe_keeper', '林岚', 'cafe_greeting', 'L_SHOP', 'L_DELIVERY', 'L_DONE'),
        ('B', 'grocery_keeper', '周砚', 'grocery_greeting', 'Z_BOX', 'Z_COFFEE', 'Z_DONE'),
        ('C', 'bay_fisher', '陈汐', 'fisher_greeting', 'C_CAUSE', 'C_RECORD', 'C_DONE'),
    ]
    story = {'introduction': {}, 'ending': {}, 'chapterTitles': []}
    for field, _, exact in table(main, 3):
        if field.startswith(('introduction.', 'ending.')):
            key, child = field.split('.')
            story[key][child] = exact.replace('\\n', '\n')
        if field.startswith('chapters['):
            story['chapterTitles'].append(exact)
    story['endingFallback'] = re.search('保守备选正文：“(.*?)”', main)[1]
    base = load(DATA/'resident_dialogue.json')
    nodes = {row['id']: row for row in base['nodes']}
    legacy = {}
    for id, text, familiar, labels in table(old, 4):
        if id in nodes:
            legacy[id] = {'text': text, 'labels': labels.split(' / ')}
            if 'familiarText' in nodes[id]:
                legacy[id]['familiarText'] = familiar
            assert len(legacy[id]['labels']) == len(nodes[id]['choices'])
    assert len(legacy)==9 and len(story['chapterTitles'])==3
    contexts = {}
    for resident,key,text in table(context, 3):
        if resident.endswith(('keeper','fisher')):
            contexts.setdefault(resident, {})[key] = text
    assert sum(map(len,contexts.values())) == 13
    # The approved one-word item-name substitution applies to the success toast only.
    item = load(DATA/'items_catalog.json')['items']['decor_stoneware_cup']['name']
    reward = re.search('替换为“(获得小杯，已保存进度。)”',old)[1].replace('小杯',item,1)
    overlay = {'version':1,'story':story,'legacyNodes':legacy,'contexts':contexts,'questSuccess':reward,
               'relationshipStories':{},'entryChoices':{},'nodes':[]}
    for prefix, actor, speaker, entry, first, second, done in groups:
        overlay['relationshipStories'][actor] = {'first':[aliases[first],aliases[second]],'done':aliases[done]}
        greeting = re.search(r'^\*\*入口 `'+entry+r'`\*\*：(.*)$',optional,re.M)[1]
        buttons = re.findall(r'「(.*?)」([ABC]\d{2})',greeting)
        assert len(buttons)==4
        overlay['entryChoices'][entry] = [
            choice(label, sections[dest][0], when=condition, **({'tag':aliases[tag]} if tag else {}))
            for (label,dest),condition,tag in zip(buttons,['story_new','story_pending','story_pending','story_done'],['',first,second,''])
        ]
        for number in range(1,8 if prefix=='C' else 7):
            id, body = sections[f'{prefix}{number:02}']
            texts=[line.split('：',1)[1] for line in body.splitlines() if line.startswith(speaker+'：')]
            variants = {aliases[key]: exact for key,exact in re.findall(r'^('+first+'|'+second+')：(.*)$',body,re.M)}
            assert len(texts)==1 or len(variants)==2
            row={'id':id,'speaker':actor,'text':texts[0] if texts else variants[aliases[first]],'choices':[]}
            if variants:
                row['textByTag']=variants
            if number==1:
                for label,target,action in table(body,3):
                    if target in sections:
                        row['choices'].append(choice(label,sections[target][0], setTag=aliases[action]))
                    elif target=='关闭':
                        row['choices'].append(choice(label,effect='close'))
            else:
                selects = next(line for line in body.splitlines() if line.startswith('选择'))
                labels = re.findall(r'「(.*?)」', selects)
                if number in (2,3):
                    row['choices']=[choice(labels[0],sections[prefix+'04'][0]),choice(labels[1],effect='close')]
                elif number==4:
                    row['choices']=[choice(labels[0],effect='close',setTag=aliases[done]),choice(labels[1],effect='close')]
                elif number==5 and prefix=='A':
                    row['choices']=[choice(labels[0],sections['A06'][0],when='knows_resident',resident='grocery_keeper'),choice(labels[1],effect='close')]
                elif number==5 and prefix=='B':
                    row['choices']=[choice(labels[0],effect='shop'),choice(labels[1],sections['B06'][0],when='knows_resident',resident='cafe_keeper'),choice(labels[2],effect='close')]
                elif number==5 and prefix=='C':
                    row['choices']=[choice(labels[0],sections['C06'][0],when='reef_known'),choice(labels[1],sections['C07'][0],when='knows_neighbor'),choice(labels[2],effect='close')]
                else:
                    row['choices']=[choice(labels[0],effect='close')]
            assert row['choices'] and any(c.get('effect')=='close' and 'when' not in c for c in row['choices'])
            overlay['nodes'].append(row)
    return overlay

def validate_graph(overlay):
    base=load(DATA/'resident_dialogue.json')
    graph={}
    people=set(overlay['relationshipStories'])
    for node in base['nodes']+overlay['nodes']:
        assert node['id'] not in graph and node['speaker'] in people
        graph[node['id']]=node
    reached=set()
    queue=deque(overlay['entryChoices'])
    while queue:
        id=queue.popleft()
        if id in reached:
            continue
        reached.add(id)
        for c in graph[id]['choices']+overlay['entryChoices'].get(id,[]):
            if 'next' in c:
                assert graph[c['next']]['speaker']==graph[id]['speaker']
                queue.append(c['next'])
    assert reached==graph.keys()
    assert len(base['quests'])==1 and base['quests'][0]['reward']=='decor_stoneware_cup'
    tags=[tag for row in overlay['relationshipStories'].values() for tag in row['first']+[row['done']]]
    assert len(tags)==len(set(tags))==9
    for entry, choices in overlay['entryChoices'].items():
        group=overlay['relationshipStories'][graph[entry]['speaker']]
        for selected, complete in itertools.product([None,*group['first']],[False,True]):
            if selected is None and complete:
                continue
            active=[c for c in choices if (c['when']=='story_new' and selected is None)
                    or (c['when']=='story_pending' and c['tag']==selected and not complete)
                    or (c['when']=='story_done' and complete)]
            assert len(active)==1
    for node in overlay['nodes']:
        group=overlay['relationshipStories'][node['speaker']]
        owned=set(group['first']+[group['done']])
        assert all(c.get('setTag') in owned or 'setTag' not in c for c in node['choices'])
        if 'textByTag' in node:
            assert set(node['textByTag'])==set(group['first'])
    quests=base['quests'][0]
    resources=load(DATA/'items_catalog.json')['items']
    assert all(resources[species]['type']=='resource' and resources[species]['shellValue']>0 for species in ('reef_conch','reef_cucumber'))
    assert set(quests['evidence'])=={'forage:reef_canyon_conch_01','forage:reef_canyon_cucumber_01'}

def audit(overlay):
    # Expected values reconstructed from the approved source. Actual values are
    # read independently from the committed JSON above before this table is written.
    rows=[]
    def visit(wanted, actual, path, when):
        if isinstance(wanted,str):
            rows.append({'field':path,'approved':wanted,'actual':actual,'condition':when,'match':wanted==actual})
        elif isinstance(wanted,dict):
            for key,item in wanted.items():
                if key not in ('id','speaker','next','when','setTag','tag','resident','effect'):
                    visit(item,actual[key],f'{path}.{key}',when)
        elif isinstance(wanted,list):
            for i,item in enumerate(wanted):
                cond=str({k:v for k,v in item.items() if k in ('when','tag','next','effect','setTag','resident')}) if isinstance(item,dict) else when
                visit(item,actual[i],f'{path}[{i}]',cond)
    actual=load(OVERLAY)
    for key,item in overlay.items():
        if key!='relationshipStories':
            visit(item,actual[key],key,'G33 on')
    seq=[row for row in rows if '.textByTag.' in row['field']]
    assert len(seq)==8 and all(row['match'] for row in rows)
    return {'scriptSha256':hashlib.sha256(SCRIPT.read_bytes()).hexdigest(),
            'legacyNodes':9,'newNodes':19,'contextLines':13,'choicesAndText':rows,
            'exceptions':['questSuccess uses the explicitly authorized formal item name substitution',
                          'endingFallback is selected only when at least one canonical talk fact is absent']}

if __name__=='__main__':
    args=argparse.ArgumentParser()
    args.add_argument('--write',action='store_true')
    opt=args.parse_args()
    data=compile_story()
    validate_graph(data)
    if opt.write:
        OVERLAY.write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n')
    assert load(OVERLAY)==data
    result=audit(data)
    if opt.write:
        AUDIT.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n')
    else:
        assert load(AUDIT)==result
    print(f"{len(result['choicesAndText'])} decision and text fields match")
