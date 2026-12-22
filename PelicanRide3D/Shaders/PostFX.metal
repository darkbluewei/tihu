#include <metal_stdlib>
using namespace metal;

// Full-screen post pass used through SCNTechnique (see Director.setTechnique).
// `sun` = (screen u, screen v, visibility). visibility is 0 when the sun is behind the camera,
// off screen, or occluded by geometry (CPU raycast), which switches the light shafts off.

struct FXVertexIn {
    float4 position [[attribute(0)]];
};

struct FXVertexOut {
    float4 position [[position]];
    float2 uv;
};

struct FXParams {
    float3 tint;
    float shafts;
    float vignette;
    float saturation;
    float chroma;
    float grain;
    float3 shaftColor;
    float sunDisc;
};

vertex FXVertexOut fxVertex(FXVertexIn in [[stage_in]]) {
    FXVertexOut out;
    out.position = float4(in.position.xy, 0.0, 1.0);
    out.uv = float2(in.position.x * 0.5 + 0.5, 1.0 - (in.position.y * 0.5 + 0.5));
    return out;
}

static float3 fxSample(texture2d<float, access::sample> t, float2 uv) {
    constexpr sampler s(filter::linear, address::clamp_to_edge);
    return t.sample(s, uv).rgb;
}

static float fxHash(float2 p) {
    return fract(sin(dot(p, float2(12.9898, 78.233))) * 43758.5453);
}

static half4 fxRun(FXVertexOut in, texture2d<float, access::sample> tex, float3 sun, float time, FXParams P) {
    float2 uv = in.uv;
    float2 toC = uv - 0.5;
    float aspect = float(tex.get_width()) / max(float(tex.get_height()), 1.0);

    float3 col;
    if (P.chroma > 0.0) {
        float2 off = toC * P.chroma;
        col = float3(fxSample(tex, uv + off).r, fxSample(tex, uv).g, fxSample(tex, uv - off).b);
    } else {
        col = fxSample(tex, uv);
    }

    // screen-space light shafts (radial blur of bright pixels towards the sun)
    if (sun.z > 0.001 && P.shafts > 0.0) {
        float2 sp = sun.xy;
        float2 delta = (sp - uv) / 40.0 * 0.95;
        float2 suv = uv;
        float decay = 1.0;
        float3 acc = float3(0.0);
        for (int i = 0; i < 40; i++) {
            suv += delta;
            float3 s = fxSample(tex, suv);
            float lum = dot(s, float3(0.299, 0.587, 0.114));
            float m = smoothstep(0.7, 1.3, lum);
            acc += s * m * decay;
            decay *= 0.955;
        }
        col += acc / 40.0 * P.shafts * sun.z * P.shaftColor;

        float2 dv = (uv - sp) * float2(aspect, 1.0);
        float d = length(dv);
        float glow = exp(-d * 8.0) * 0.45 + exp(-d * d * 1800.0) * P.sunDisc;
        col += P.shaftColor * glow * sun.z;
    }

    col *= P.tint;
    float l = dot(col, float3(0.299, 0.587, 0.114));
    col = mix(float3(l), col, P.saturation);

    float v = 1.0 - P.vignette * dot(toC, toC) * 2.2;
    col *= clamp(v, 0.0, 1.0);

    col += (fxHash(uv * 1000.0 + time) - 0.5) * P.grain;
    return half4(half3(col), 1.0h);
}

fragment half4 fx_day(FXVertexOut in [[stage_in]],
                      texture2d<float, access::sample> colorSampler [[texture(0)]],
                      constant float3& sun [[buffer(0)]],
                      constant float& time [[buffer(1)]]) {
    FXParams p;
    p.tint = float3(1.02, 1.0, 0.97);
    p.shafts = 0.9; p.vignette = 0.45; p.saturation = 1.08; p.chroma = 0.0; p.grain = 0.015;
    p.shaftColor = float3(1.0, 0.93, 0.78); p.sunDisc = 0.6;
    return fxRun(in, colorSampler, sun, time, p);
}

fragment half4 fx_warm(FXVertexOut in [[stage_in]],
                       texture2d<float, access::sample> colorSampler [[texture(0)]],
                       constant float3& sun [[buffer(0)]],
                       constant float& time [[buffer(1)]]) {
    FXParams p;
    p.tint = float3(1.06, 0.98, 0.95);
    p.shafts = 0.0; p.vignette = 0.6; p.saturation = 1.12; p.chroma = 0.0015; p.grain = 0.025;
    p.shaftColor = float3(1.0, 0.7, 0.4); p.sunDisc = 0.0;
    return fxRun(in, colorSampler, sun, time, p);
}

fragment half4 fx_cold(FXVertexOut in [[stage_in]],
                       texture2d<float, access::sample> colorSampler [[texture(0)]],
                       constant float3& sun [[buffer(0)]],
                       constant float& time [[buffer(1)]]) {
    FXParams p;
    p.tint = float3(0.92, 0.98, 1.08);
    p.shafts = 0.0; p.vignette = 0.7; p.saturation = 0.82; p.chroma = 0.0; p.grain = 0.04;
    p.shaftColor = float3(0.7, 0.8, 1.0); p.sunDisc = 0.0;
    return fxRun(in, colorSampler, sun, time, p);
}

fragment half4 fx_neon(FXVertexOut in [[stage_in]],
                       texture2d<float, access::sample> colorSampler [[texture(0)]],
                       constant float3& sun [[buffer(0)]],
                       constant float& time [[buffer(1)]]) {
    FXParams p;
    p.tint = float3(1.04, 0.96, 1.08);
    p.shafts = 0.0; p.vignette = 0.65; p.saturation = 1.3; p.chroma = 0.006; p.grain = 0.03;
    p.shaftColor = float3(1.0, 0.4, 0.9); p.sunDisc = 0.0;
    return fxRun(in, colorSampler, sun, time, p);
}

fragment half4 fx_dusk(FXVertexOut in [[stage_in]],
                       texture2d<float, access::sample> colorSampler [[texture(0)]],
                       constant float3& sun [[buffer(0)]],
                       constant float& time [[buffer(1)]]) {
    FXParams p;
    p.tint = float3(1.06, 0.97, 0.92);
    p.shafts = 1.7; p.vignette = 0.5; p.saturation = 1.15; p.chroma = 0.001; p.grain = 0.02;
    p.shaftColor = float3(1.0, 0.68, 0.38); p.sunDisc = 1.0;
    return fxRun(in, colorSampler, sun, time, p);
}
