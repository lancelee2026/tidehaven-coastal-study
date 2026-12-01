"""Use the measured equirectangular sky grid in a Cycles world."""
from hashlib import sha256
import json
import math


def setup_sky(world, folder, mode, enabled):
    index = json.loads((folder/'sky-index.json').read_text())
    source = index['model']
    world.use_nodes = True
    graph = world.node_tree
    graph.nodes.clear()
    output = graph.nodes.new('ShaderNodeOutputWorld')
    background = graph.nodes.new('ShaderNodeBackground')
    background.inputs['Color'].default_value = (0, 0, 0, 1)
    background.inputs['Strength'].default_value = 1 if enabled else 0
    graph.links.new(background.outputs[0], output.inputs['Surface'])
    if enabled:
        filename = folder/f'physical-{mode}.exr'
        if sha256(filename.read_bytes()).hexdigest() != index['modes'][mode]['sha256']['.exr']:
            raise ValueError('Invalid sky EXR ' + mode)
        import bpy
        env = graph.nodes.new('ShaderNodeTexImage')
        env.image = bpy.data.images.load(str(filename), check_existing=True)
        env.image.colorspace_settings.name = 'Linear Rec.709'
        incoming = graph.nodes.new('ShaderNodeNewGeometry')
        vector = graph.nodes.new('ShaderNodeVectorMath')
        vector.operation = 'SCALE'
        vector.inputs[3].default_value = -1
        graph.links.new(incoming.outputs['Incoming'], vector.inputs[0])
        axes = graph.nodes.new('ShaderNodeSeparateXYZ')
        graph.links.new(vector.outputs[0], axes.inputs[0])

        def op(operation, a, b=0, c=0):
            node = graph.nodes.new('ShaderNodeMath')
            node.operation = operation
            for i,value in enumerate((a,b,c)):
                if isinstance(value,(float,int)):
                    node.inputs[i].default_value=value
                else:
                    graph.links.new(value,node.inputs[i])
            return node.outputs[0]

        # Blender world (X,Y,Z) corresponds to WebGL (X,Z,-Y).
        angle = op('ARCTAN2', op('MULTIPLY',axes.outputs['Y'],-1),axes.outputs['X'])
        altitude = op('ARCSINE', axes.outputs['Z'])
        uv = graph.nodes.new('ShaderNodeCombineXYZ')
        graph.links.new(op('MULTIPLY_ADD',angle,1/(2*math.pi),.5),uv.inputs['X'])
        graph.links.new(op('MULTIPLY_ADD',altitude,1/math.pi,.5),uv.inputs['Y'])
        graph.links.new(uv.outputs[0],env.inputs['Vector'])
        graph.links.new(env.outputs['Color'],background.inputs['Color'])
    color = source['modes'][mode]['sunNormal']
    power = max(color)
    return dict(kind='sun', at=source['sunDirection'], strength=power, color=[v/power for v in color]) if power else None
