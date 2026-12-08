#version 460 core

#include <flutter/runtime_effect.glsl>

// 环境明暗双色边缘高光片元着色器
// Uniform 槽位表：
// [0..1]   uSize         绘制区域尺寸（逻辑像素）
// [2..5]   uCornerRadii  四角圆角半径（tl, tr, br, bl，逻辑像素）
// [6]      uAngle        光照方向角（弧度）
// [7]      uFalloff      高光衰减指数
// [8]      uAlpha        整体不透明度（0.0..1.0）

uniform vec2 uSize;
uniform vec4 uCornerRadii;
uniform float uAngle;
uniform float uFalloff;
uniform float uAlpha;

out vec4 fragColor;

float radiusAt(vec2 centeredCoord, vec4 radii) {
    if (centeredCoord.x >= 0.0) {
        if (centeredCoord.y <= 0.0) {
            return radii.y;
        } else {
            return radii.z;
        }
    } else {
        if (centeredCoord.y <= 0.0) {
            return radii.x;
        } else {
            return radii.w;
        }
    }
}

vec2 gradSdRoundedRect(vec2 coord, vec2 halfSize, float radius) {
    vec2 cornerCoord = abs(coord) - (halfSize - vec2(radius));
    if (cornerCoord.x >= 0.0 || cornerCoord.y >= 0.0) {
        vec2 positive = max(cornerCoord, 0.0);
        float len = length(positive);
        vec2 dir = len > 1e-5 ? (positive / len) : vec2(0.0, 1.0);
        return sign(coord) * dir;
    } else {
        float gradX = step(cornerCoord.y, cornerCoord.x);
        return sign(coord) * vec2(gradX, 1.0 - gradX);
    }
}

void main() {
    vec2 coord = FlutterFragCoord().xy;
    vec2 halfSize = max(uSize * 0.5, vec2(1.0));
    vec2 centeredCoord = coord - halfSize;
    float radius = radiusAt(centeredCoord, uCornerRadii);

    float gradRadius = min(radius * 1.5, min(halfSize.x, halfSize.y));
    vec2 grad = gradSdRoundedRect(centeredCoord, halfSize, gradRadius);
    vec2 normal = vec2(cos(uAngle), sin(uAngle));
    float d = dot(grad, normal);
    float intensity = pow(clamp(abs(d), 0.0, 1.0), max(uFalloff, 0.001));
    float t = step(0.0, d);
    fragColor = vec4(t, t, t, 1.0) * intensity * uAlpha;
}
