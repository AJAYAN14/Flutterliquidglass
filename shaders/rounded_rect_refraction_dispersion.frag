#version 460 core

#include <flutter/runtime_effect.glsl>

// 圆角矩形边缘折射与 7 通道光谱色散片元着色器
// Uniform 槽位表：
// [0..1]   uSize                 输入纹理物理像素尺寸（由引擎自动注入）
// [2..3]   uOrigin               组件左上角在屏幕物理坐标系中的位置（物理像素）
// [4..5]   uRectSize             组件在屏幕物理坐标系中的尺寸（物理像素）
// [6..9]   uCornerRadii          四角圆角半径（tl, tr, br, bl，物理像素）
// [10]     uRefractionHeight     边缘折射作用宽度（物理像素）
// [11]     uRefractionAmount     折射偏移强度（物理像素）
// [12]     uDepthEffect          径向纵深感权重（0.0 关闭，1.0 开启）
// [13..14] uScreenSize           屏幕物理像素尺寸（用于精确判定局部/全屏纹理）
// [15]     uRotation             组件全局旋转角度（弧度，顺时针为正）
// [16]     uChromaticAberration  色散强度系数

uniform vec2 uSize;
uniform vec2 uOrigin;
uniform vec2 uRectSize;
uniform vec4 uCornerRadii;
uniform float uRefractionHeight;
uniform float uRefractionAmount;
uniform float uDepthEffect;
uniform vec2 uScreenSize;
uniform float uRotation;
uniform float uChromaticAberration;

uniform sampler2D uTexture;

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

float sdRoundedRect(vec2 coord, vec2 halfSize, float radius) {
    vec2 cornerCoord = abs(coord) - (halfSize - vec2(radius));
    float outside = length(max(cornerCoord, 0.0)) - radius;
    float inside = min(max(cornerCoord.x, cornerCoord.y), 0.0);
    return outside + inside;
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

float circleMap(float x) {
    float clamped = clamp(x, 0.0, 1.0);
    return 1.0 - sqrt(max(0.0, 1.0 - clamped * clamped));
}

vec4 sampleBackdrop(vec2 pixelCoord) {
    vec2 safeSize = max(uSize, vec2(1.0));
    vec2 uv = clamp(pixelCoord / safeSize, 0.0, 1.0);
#ifdef IMPELLER_TARGET_OPENGLES
    uv.y = 1.0 - uv.y;
#endif
    return texture(uTexture, uv);
}

void main() {
    vec2 coord = FlutterFragCoord().xy;
    vec2 rectSize = (uRectSize.x > 0.0 && uRectSize.y > 0.0) ? uRectSize : uSize;
    vec2 halfSize = max(rectSize * 0.5, vec2(1.0));

    float cosR = cos(uRotation);
    float sinR = sin(uRotation);
    float absCos = abs(cosR);
    float absSin = abs(sinR);
    vec2 rotatedBounds = vec2(
        rectSize.x * absCos + rectSize.y * absSin,
        rectSize.x * absSin + rectSize.y * absCos
    );

    bool isFullscreenTexture =
        uScreenSize.x > 0.0 &&
        uScreenSize.y > 0.0 &&
        abs(uSize.x - uScreenSize.x) <= 4.0 &&
        abs(uSize.y - uScreenSize.y) <= 4.0;

    // 仅当纹理非全屏帧缓冲且尺寸与组件自身（含旋转后包围盒）吻合时视为局部裁切纹理
    bool isLocalTexture =
        !isFullscreenTexture &&
        uSize.x <= rotatedBounds.x + 8.0 &&
        uSize.y <= rotatedBounds.y + 8.0;
    vec2 rectCenter = isLocalTexture ? (uSize * 0.5) : (uOrigin + halfSize);
    vec2 screenDelta = coord - rectCenter;

    vec2 centeredCoord = vec2(
        screenDelta.x * cosR + screenDelta.y * sinR,
        -screenDelta.x * sinR + screenDelta.y * cosR
    );

    float radius = radiusAt(centeredCoord, uCornerRadii);
    float sd = sdRoundedRect(centeredCoord, halfSize, radius);
    if (uRefractionHeight <= 1e-4 || -sd >= uRefractionHeight) {
        fragColor = sampleBackdrop(coord);
        return;
    }
    sd = min(sd, 0.0);

    float d = circleMap(1.0 - (-sd / uRefractionHeight)) * uRefractionAmount;
    float gradRadius = min(radius * 1.5, min(halfSize.x, halfSize.y));
    vec2 baseGrad = gradSdRoundedRect(centeredCoord, halfSize, gradRadius);
    float centerLen = length(centeredCoord);
    vec2 radialDir = centerLen > 1e-5 ? (centeredCoord / centerLen) : vec2(0.0);
    vec2 combined = baseGrad + uDepthEffect * radialDir;
    float combinedLen = length(combined);
    vec2 grad = combinedLen > 1e-5 ? (combined / combinedLen) : baseGrad;

    vec2 screenGrad = vec2(
        grad.x * cosR - grad.y * sinR,
        grad.x * sinR + grad.y * cosR
    );
    vec2 refractedCoord = coord + d * screenGrad;
    float quadrantFactor = clamp(
        (centeredCoord.x * centeredCoord.y) / (halfSize.x * halfSize.y),
        -1.0,
        1.0
    );
    float dispersionIntensity = uChromaticAberration * quadrantFactor;
    vec2 dispersedCoord = d * screenGrad * dispersionIntensity;

    // 7 通道光谱加权累加（红、橙、黄、绿、青、蓝、紫）
    vec4 color = vec4(0.0);

    vec4 red = sampleBackdrop(refractedCoord + dispersedCoord);
    color.r += red.r / 3.5;
    color.a += red.a / 7.0;

    vec4 orange = sampleBackdrop(refractedCoord + dispersedCoord * (2.0 / 3.0));
    color.r += orange.r / 3.5;
    color.g += orange.g / 7.0;
    color.a += orange.a / 7.0;

    vec4 yellow = sampleBackdrop(refractedCoord + dispersedCoord * (1.0 / 3.0));
    color.r += yellow.r / 3.5;
    color.g += yellow.g / 3.5;
    color.a += yellow.a / 7.0;

    vec4 green = sampleBackdrop(refractedCoord);
    color.g += green.g / 3.5;
    color.a += green.a / 7.0;

    vec4 cyan = sampleBackdrop(refractedCoord - dispersedCoord * (1.0 / 3.0));
    color.g += cyan.g / 3.5;
    color.b += cyan.b / 3.0;
    color.a += cyan.a / 7.0;

    vec4 blue = sampleBackdrop(refractedCoord - dispersedCoord * (2.0 / 3.0));
    color.b += blue.b / 3.0;
    color.a += blue.a / 7.0;

    vec4 purple = sampleBackdrop(refractedCoord - dispersedCoord);
    color.r += purple.r / 7.0;
    color.b += purple.b / 3.0;
    color.a += purple.a / 7.0;

    fragColor = color;
}
