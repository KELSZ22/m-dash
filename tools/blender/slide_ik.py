"""Rig-space solves shared by the slide study and motion bake."""
from math import atan2, radians, sqrt
from mathutils import Vector as V, Quaternion as Q
from export_runner_base import bones, rig, pose, point, X, Y, Z


def joint(first, second, target, pole):
    axis = V(target) - rig.pose.bones[first].head
    a, b = bones[first].length, bones[second].length
    distance = min(axis.length, a+b-.0005)
    axis.normalize()
    pole = V(pole)
    bend = (pole-axis*pole.dot(axis)).normalized()
    along = (distance**2+a*a-b*b)/(2*distance)
    segment = axis*along+bend*sqrt(max(0, a*a-along*along))
    if first == 'Thigh.R':
        # Keep the kneecap in the bend plane and the foot aligned to the shin.
        lower = axis*distance-segment
        for name, direction, anterior in [(first,segment,-lower),(second,lower,segment)]:
            unit = direction.normalized()
            rest = bones[name].tail_local-bones[name].head_local
            aim = rest.rotation_difference(unit)
            front = aim @ -Y
            twist = atan2(unit.dot(front.cross(anterior)), front.dot(anterior)-front.dot(unit)*anterior.dot(unit))
            rotation = Q(unit,twist) @ aim
            pose(name,rotation)
        return rotation
    point(first, segment)
    point(second, axis*distance-segment)


def orient(pitch, bank, yaw):
    return Q(Y,radians(bank)) @ Q(X,radians(pitch)) @ Q(Z,radians(yaw))
