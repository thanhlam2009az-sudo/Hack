// FFMath.h — vector & quaternion tối giản, quy ước trùng Unity (trục trái, Y up, Z forward)
#pragma once
#include <math.h>

typedef struct { float x, y; } FFVec2;
typedef struct { float x, y, z; } FFVec3;
typedef struct { float x, y, z, w; } FFQuat;

static inline FFVec3 FFV3(float x, float y, float z) { FFVec3 v = {x, y, z}; return v; }
static inline FFVec2 FFV2(float x, float y) { FFVec2 v = {x, y}; return v; }

static inline FFVec3 ff_add(FFVec3 a, FFVec3 b) { return FFV3(a.x + b.x, a.y + b.y, a.z + b.z); }
static inline FFVec3 ff_sub(FFVec3 a, FFVec3 b) { return FFV3(a.x - b.x, a.y - b.y, a.z - b.z); }
static inline FFVec3 ff_mul(FFVec3 a, float s) { return FFV3(a.x * s, a.y * s, a.z * s); }
static inline float  ff_dot(FFVec3 a, FFVec3 b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
static inline float  ff_len(FFVec3 v) { return sqrtf(ff_dot(v, v)); }
static inline FFVec3 ff_lerp3(FFVec3 a, FFVec3 b, float t) {
    return FFV3(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t);
}
static inline FFVec3 ff_norm(FFVec3 v) {
    float l = ff_len(v);
    if (l < 1e-6f) return FFV3(0, 0, 0);
    return FFV3(v.x / l, v.y / l, v.z / l);
}
static inline FFVec3 ff_cross(FFVec3 a, FFVec3 b) {
    return FFV3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x);
}

// Quaternion từ ma trận quay 3x3 (hàng: x,y,z)
static inline FFQuat ff_quat_from_axes(FFVec3 xa, FFVec3 ya, FFVec3 za) {
    float m00 = xa.x, m01 = ya.x, m02 = za.x;
    float m10 = xa.y, m11 = ya.y, m12 = za.y;
    float m20 = xa.z, m21 = ya.z, m22 = za.z;
    float tr = m00 + m11 + m22;
    FFQuat q = {0, 0, 0, 1};
    if (tr > 0.0f) {
        float s = sqrtf(tr + 1.0f) * 2.0f;
        q.w = 0.25f * s;
        q.x = (m21 - m12) / s;
        q.y = (m02 - m20) / s;
        q.z = (m10 - m01) / s;
    } else if (m00 > m11 && m00 > m22) {
        float s = sqrtf(1.0f + m00 - m11 - m22) * 2.0f;
        q.w = (m21 - m12) / s;
        q.x = 0.25f * s;
        q.y = (m01 + m10) / s;
        q.z = (m02 + m20) / s;
    } else if (m11 > m22) {
        float s = sqrtf(1.0f + m11 - m00 - m22) * 2.0f;
        q.w = (m02 - m20) / s;
        q.x = (m01 + m10) / s;
        q.y = 0.25f * s;
        q.z = (m12 + m21) / s;
    } else {
        float s = sqrtf(1.0f + m22 - m00 - m11) * 2.0f;
        q.w = (m10 - m01) / s;
        q.x = (m02 + m20) / s;
        q.y = (m12 + m21) / s;
        q.z = 0.25f * s;
    }
    return q;
}

// Unity Quaternion.LookRotation
static inline FFQuat ff_look_rotation(FFVec3 forward, FFVec3 up) {
    FFVec3 z = ff_norm(forward);
    if (ff_len(z) < 1e-6f) return (FFQuat){0, 0, 0, 1};
    FFVec3 x = ff_norm(ff_cross(up, z));
    if (ff_len(x) < 1e-6f) { // forward trùng up → chọn trục phụ
        up = FFV3(0, 0, 1);
        x = ff_norm(ff_cross(up, z));
    }
    FFVec3 y = ff_cross(z, x);
    return ff_quat_from_axes(x, y, z);
}

static inline float ff_qdot(FFQuat a, FFQuat b) {
    return a.x * b.x + a.y * b.y + a.z * b.z + a.w * b.w;
}

// Slerp, tự lật dấu khi cần (tránh quay vòng dài)
static inline FFQuat ff_slerp(FFQuat a, FFQuat b, float t) {
    float d = ff_qdot(a, b);
    if (d < 0.0f) {
        b.x = -b.x; b.y = -b.y; b.z = -b.z; b.w = -b.w;
        d = -d;
    }
    if (d > 0.9995f) {
        FFQuat r = {a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t,
                    a.z + (b.z - a.z) * t, a.w + (b.w - a.w) * t};
        float l = sqrtf(r.x * r.x + r.y * r.y + r.z * r.z + r.w * r.w);
        if (l < 1e-6f) return b;
        r.x /= l; r.y /= l; r.z /= l; r.w /= l;
        return r;
    }
    float theta = acosf(d);
    float s = sinf(theta);
    float wa = sinf((1.0f - t) * theta) / s;
    float wb = sinf(t * theta) / s;
    FFQuat r = {a.x * wa + b.x * wb, a.y * wa + b.y * wb,
                a.z * wa + b.z * wb, a.w * wa + b.w * wb};
    return r;
}

static inline float ff_clampf(float v, float lo, float hi) {
    return v < lo ? lo : (v > hi ? hi : v);
}
