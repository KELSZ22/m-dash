"""Blender background export. Only the in-memory copy is bound and posed."""
from pathlib import Path
from math import sin, cos, pi, radians, sqrt
import bpy
from mathutils import Vector as V, Quaternion as Q, Matrix

if not bpy.app.background:
    raise RuntimeError("Run in background Blender")
root = Path(__file__).resolve().parents[2]
bpy.ops.wm.open_mainfile(filepath=str(root/'assets/models/characters/main_character_base.blend'))
scene = bpy.context.scene
body, = bpy.data.collections['BASE_MESH'].objects
rig, = bpy.data.collections['ARMATURE'].objects
body.name = 'Body'
rig.name = 'Athlete'
bpy.ops.object.select_all(action='DESELECT')
body.select_set(True)
bpy.context.view_layer.objects.active = body
for modifier in list(body.modifiers):
    bpy.ops.object.modifier_apply(modifier=modifier.name)
bones = rig.data.bones
groups = {b.name:body.vertex_groups.new(name=b.name) for b in bones}

def smooth(value, start, end):
    t = max(0,min(1,(value-start)/(end-start)))
    return t*t*(3-2*t)

# Region weights in the foundation's drafting coordinates. Blend around joints.
for vertex in body.data.vertices:
    x,z,h = vertex.co * (471/1.76)
    side = '.L' if x>0 else '.R'
    x,y = abs(x),586-h
    weights = {}
    def split(first,second,t,amount=1):
        weights[first] = weights.get(first,0)+amount*(1-t)
        weights[second] = weights.get(second,0)+amount*t
    if y>300 and x<70:
        if y<390:
            split('Pelvis','Thigh'+side,smooth(y,315,365))
        elif y<500:
            split('Thigh'+side,'Shin'+side,smooth(y,424,455))
        elif y<566:
            split('Shin'+side,'Foot'+side,smooth(y,543,566))
        else:
            split('Foot'+side,'Toes'+side,smooth(-z,23,36))
    elif x>36 and y>188:
        t=(x-44)*.64+(y-215)*.77
        if t<35:
            arm=smooth(x,36,55)*smooth(y,190,207)
            split('Chest','Clavicle'+side,smooth(x,36,44)*.66,1-arm)
            weights['UpperArm'+side]=arm
        elif t<95:
            split('UpperArm'+side,'Forearm'+side,smooth(t,48,75))
        else:
            split('Forearm'+side,'Hand'+side,smooth(t,116,135))
    elif y<187:
        split('Head','Neck',smooth(y,175,186))
    elif y<230:
        split('Neck','Chest',max(smooth(y,189,208),smooth(x,12,24)))
    elif y<280:
        split('Chest','Spine',smooth(y,230,271))
    else:
        split('Spine','Pelvis',smooth(y,280,321))
    for name,weight in weights.items():
        if weight>0:
            groups[name].add([vertex.index],weight,'REPLACE')
body.parent=rig
body.modifiers.new('Temporary skin','ARMATURE').object=rig
rig.select_set(True)
rig.show_in_front=False
scene.render.fps=60
scene.frame_start=0
scene.frame_end=30
X,Y,Z=V((1,0,0)),V((0,1,0)),V((0,0,1))
previous={}

def pose(name,rotation,location=None):
    # Set absolute orientation in armature space, then key local pose deltas.
    b=rig.pose.bones[name]
    rest=bones[name].matrix_local
    target=rotation @ rest.to_quaternion()
    if b.parent:
        target=(b.parent.matrix.to_quaternion() @ b.parent.bone.matrix_local.to_quaternion().inverted()
                @ rest.to_quaternion()).inverted() @ target
    else:
        target=rest.to_quaternion().inverted() @ target
    if name in previous and previous[name].dot(target)<0:
        target.negate()
    previous[name]=target.copy()
    b.rotation_mode='QUATERNION'
    b.rotation_quaternion=target
    b.keyframe_insert('rotation_quaternion')
    if location is not None:
        b.location=rest.to_quaternion().inverted() @ (location-rest.translation)
        b.keyframe_insert('location')
    bpy.context.view_layer.update()

def point(name,direction):
    pose(name,(bones[name].tail_local-bones[name].head_local).rotation_difference(direction))

# Forward offset, ankle height, foot pitch. Ground sweep covers 5 m per cycle.
path=[(0,.35,.119,0),(.05,.10,.119,0),(.10,-.15,.119,0),
      (.15,-.40,.163,22),(.20,-.57,.273,49),(.28,-.71,.48,76),
      (.37,-.62,.64,89),(.46,-.40,.68,83),(.58,-.07,.60,65),
      (.69,.22,.44,36),(.8,.45,.30,8),(.89,.57,.218,-6),
      (.94,.55,.161,-5),(.98,.445,.126,-2),(1,.35,.119,0)]

def foot_path(p):
    for i in range(len(path)-1):
        b,c=path[i:i+2]
        if p>c[0]:
            continue
        a=path[i-1] if i else (-.02,.45,.119,0)
        d=path[i+2] if i+2<len(path) else (1.05,.10,.119,0)
        span=c[0]-b[0]
        t=(p-b[0])/span
        return [b[j]+(c[j]-b[j])*t*t*(3-2*t)+span*t*(1-t)*(
            (1-t)*(c[j]-a[j])/(c[0]-a[0])-t*(d[j]-b[j])/(d[0]-b[0])) for j in (1,2,3)]

for frame in range(31):
    scene.frame_set(frame)
    phase=(frame%30)/30
    angle=2*pi*phase
    twist=cos(angle+1.08)
    bounce=.042*cos(2*angle-1.04)
    pose('Pelvis',Q(Z,-.13*twist) @ Q(Y,.045*sin(angle+.65)),
         V((.021*cos(angle-.5),0,.876-bounce)))
    pose('Spine',Q(X,.14) @ Q(Z,-.028*twist))
    chest=Q(X,.19) @ Q(Z,.16*twist) @ Q(Y,-.04*sin(angle))
    pose('Chest',chest)
    pose('Neck',Q(X,.095) @ Q(Z,.06*twist))
    pose('Head',Q(X,.032+.012*cos(2*angle)) @ Q(Z,.025*twist))
    for sign,suffix in [(1,'.L'),(-1,'.R')]:
        p=(phase+(0 if sign==1 else .5))%1
        forward,height,pitch=foot_path(p)
        hip=rig.pose.bones['Thigh'+suffix].head
        ankle=V((sign*(.059+.033*sin(pi*p)**2),-forward,height))
        axis=ankle-hip
        l1,l2=bones['Thigh'+suffix].length,bones['Shin'+suffix].length
        distance=min(axis.length,l1+l2-.001)
        axis.normalize()
        pole=V((sign*.115,-1,0))
        bend=(pole-axis*pole.dot(axis)).normalized()
        along=(distance**2+l1*l1-l2*l2)/(2*distance)
        knee=axis*along+bend*sqrt(max(0,l1*l1-along*along))
        point('Thigh'+suffix,knee)
        point('Shin'+suffix,axis*distance-knee)
        pose('Foot'+suffix,Q(X,radians(pitch)))
        pose('Toes'+suffix,Q(X,radians(pitch*(.25 if .1<p<.2 else 1))))
        pose('Clavicle'+suffix,chest)
        swing=-cos(2*pi*p+1.08)
        upper=radians(-15+49*swing)
        lower=upper+radians(85+8*swing)
        point('UpperArm'+suffix,V((sign*.31,-sin(upper),-cos(upper))))
        point('Forearm'+suffix,V((-sign*(.17+.21*swing),-sin(lower),-cos(lower))))
        point('Hand'+suffix,V((-sign*(.17+.21*swing),-sin(lower-.1),-cos(lower-.1))))
rig.animation_data.action.name='Run'
out=root/'tools/blender/review/main_character_base/run.glb'
out.parent.mkdir(parents=True,exist_ok=True)
bpy.context.view_layer.objects.active=rig
assert 'FINISHED' in bpy.ops.export_scene.gltf(filepath=str(out),use_selection=True,
    export_format='GLB',export_yup=True,export_skins=True,export_animations=True,
    export_animation_mode='ACTIVE_ACTIONS',export_frame_range=True,
    export_force_sampling=True,export_anim_single_armature=True)


