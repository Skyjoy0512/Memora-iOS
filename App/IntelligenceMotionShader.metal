#include <metal_stdlib>
using namespace metal;

// B — Flow: a continuous color field in OKLab whose four anisotropic fields
// drift, breathe and rotate at unrelated slow frequencies. The field is masked
// by an asymmetric vertical falloff and composited over the linear-light page
// background with premultiplied alpha. No angular/radial presets or white
// bloom are involved. All palette preprocessing happens once on the CPU.

inline float imHash21(float2 p) {
    p = fract(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

inline float imValueNoise(float2 p) {
    float2 i = floor(p);
    float2 f = fract(p);
    float2 u = f * f * (3.0 - 2.0 * f);
    float a = imHash21(i);
    float b = imHash21(i + float2(1.0, 0.0));
    float c = imHash21(i + float2(0.0, 1.0));
    float d = imHash21(i + float2(1.0, 1.0));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

inline float3 imOklabToLinear(float3 lab) {
    float l_ = lab.x + 0.3963377774 * lab.y + 0.2158037573 * lab.z;
    float m_ = lab.x - 0.1055613458 * lab.y - 0.0638541728 * lab.z;
    float s_ = lab.x - 0.0894841775 * lab.y - 1.2914855480 * lab.z;
    float l = l_ * l_ * l_;
    float m = m_ * m_ * m_;
    float s = s_ * s_ * s_;
    return float3(
        4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
        -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
        -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
    );
}

inline float3 imLinearToSRGB(float3 c) {
    c = clamp(c, 0.0, 1.0);
    float3 threshold = step(float3(0.0031308), c);
    float3 high = 1.055 * pow(max(c, 0.0), float3(1.0 / 2.4)) - 0.055;
    return mix(c * 12.92, high, threshold);
}

constant float4 kBase[4] = {
    float4(0.53, 0.28, 0.42, 0.33),
    float4(0.23, 0.27, 0.38, 0.35),
    float4(0.77, 0.46, 0.34, 0.29),
    float4(0.91, 0.15, 0.19, 0.16)
};

constant float4 kX1[4] = {
    float4(0.065, 0.121, 0.4, 0.0),
    float4(0.055, 0.097, 2.7, 0.0),
    float4(0.070, 0.107, 4.3, 0.0),
    float4(0.035, 0.089, 1.2, 0.0)
};

constant float4 kX2[4] = {
    float4(0.025, 0.079, 2.1, 0.0),
    float4(0.020, 0.067, 0.8, 0.0),
    float4(0.025, 0.071, 1.7, 0.0),
    float4(0.012, 0.057, 3.5, 0.0)
};

constant float4 kY1[4] = {
    float4(0.050, 0.093, 1.2, 0.0),
    float4(0.055, 0.083, 0.2, 0.0),
    float4(0.045, 0.089, 2.8, 0.0),
    float4(0.035, 0.077, 3.3, 0.0)
};

constant float4 kY2[4] = {
    float4(0.022, 0.061, 4.0, 0.0),
    float4(0.025, 0.053, 3.1, 0.0),
    float4(0.020, 0.059, 0.9, 0.0),
    float4(0.015, 0.049, 0.4, 0.0)
};

// baseAngle, angle amplitude, angle frequency, angle phase.
constant float4 kShape[4] = {
    float4(0.25, 0.30, 0.057, 0.6),
    float4(-0.38, 0.34, 0.063, 1.4),
    float4(0.55, 0.30, 0.053, 2.2),
    float4(-0.20, 0.25, 0.061, 0.8)
};

// sigma amplitude, frequency, phase, unused.
constant float4 kSigmaX[4] = {
    float4(0.10, 0.073, 1.1, 0.0),
    float4(0.12, 0.081, 0.3, 0.0),
    float4(0.10, 0.071, 1.8, 0.0),
    float4(0.09, 0.067, 2.5, 0.0)
};

constant float4 kSigmaY[4] = {
    float4(0.09, 0.049, 2.3, 0.0),
    float4(0.10, 0.059, 2.9, 0.0),
    float4(0.09, 0.047, 0.5, 0.0),
    float4(0.08, 0.043, 1.3, 0.0)
};

[[ stitchable ]] half4 intelligenceFlow(
    float2 position,
    half4 ignoredColor,
    float2 size,
    float4 base,   // linear RGB of the page background, w = display scale
    float4 p0,     // time, presence, spread, colorIntensity
    float4 p1,     // saturation, brightness, contrast, horizontalDistribution
    float4 p2,     // fieldPosition, diffusion, domainWarp, dithering
    float4 c0,     // OKLab + compact field weight
    float4 c1,
    float4 c2,
    float4 c3
) {
    float2 resolvedSize = max(size, float2(1.0));
    // The flow rises from the bottom edge: y is 0 there and 1 where it ends.
    float2 uv = float2(position.x, resolvedSize.y - position.y) / resolvedSize;
    float aspect = resolvedSize.x / max(resolvedSize.y, 1.0);
    float t = p0.x;
    float presence = saturate(p0.y);
    float spread = saturate(p0.z);
    float colorIntensity = saturate(p0.w);

    // Subtle low-frequency domain warp. It bends the field's coordinates so
    // the composition changes as a space, without producing visible waves.
    float2 warpInput = uv * float2(1.55, 1.75) + float2(t * 0.028, -t * 0.021);
    float2 warpNoise = float2(imValueNoise(warpInput), imValueNoise(warpInput + float2(3.1, 7.4)));
    float2 warpDrift = float2(sin(uv.y * 2.4 + t * 0.055), cos(uv.x * 2.15 - t * 0.045));
    float2 warp = (warpNoise - 0.5) * float2(1.25, 0.85) + warpDrift * 0.22;
    float2 p = uv + warp * (p2.z * 0.065);

    float spreadEase = smoothstep(0.0, 1.0, spread);
    float horizontalScale = mix(0.72, 1.28, saturate(p1.w));
    float entryScale = mix(0.72, 1.0, spreadEase);
    float fieldShift = (p2.x - 0.42) * 0.52;
    float diffusionScale = mix(0.72, 1.55, saturate(p2.y));

    float4 palette[4] = { c0, c1, c2, c3 };
    float3 lab = float3(0.0);
    float totalWeight = 0.0;
    for (int i = 0; i < 4; ++i) {
        float4 spec = kBase[i];
        float driftX = kX1[i].x * sin(t * kX1[i].y + kX1[i].z)
            + kX2[i].x * sin(t * kX2[i].y + kX2[i].z);
        float driftY = kY1[i].x * cos(t * kY1[i].y + kY1[i].z)
            + kY2[i].x * sin(t * kY2[i].y + kY2[i].z);
        float2 center = spec.xy + float2(driftX, driftY + fieldShift);
        center.x = 0.5 + (center.x - 0.5) * horizontalScale * entryScale;

        float angle = kShape[i].x + kShape[i].y * sin(t * kShape[i].z + kShape[i].w);
        float sigmaX = spec.z * aspect * diffusionScale
            * (1.0 + kSigmaX[i].x * sin(t * kSigmaX[i].y + kSigmaX[i].z));
        float sigmaY = spec.w * diffusionScale
            * (1.0 + kSigmaY[i].x * cos(t * kSigmaY[i].y + kSigmaY[i].z));
        float cs = cos(angle);
        float sn = sin(angle);
        float2 delta = float2((p.x - center.x) * aspect, p.y - center.y);
        float2 rotated = float2(cs * delta.x + sn * delta.y, -sn * delta.x + cs * delta.y);
        float q = (rotated.x * rotated.x) / max(sigmaX * sigmaX, 1e-5)
            + (rotated.y * rotated.y) / max(sigmaY * sigmaY, 1e-5);
        float weight = exp(-0.5 * q) * palette[i].w;
        totalWeight += weight;
        lab += palette[i].rgb * weight;
    }
    lab /= max(totalWeight, 1e-5);

    // Perceptual tuning in OKLab: saturation on the chroma axes, contrast
    // around a pastel mid-lightness, then brightness on lightness.
    lab.yz *= p1.x;
    lab.x = clamp((lab.x - 0.62) * p1.z + 0.62, 0.05, 0.96);
    lab.x = clamp(lab.x * p1.y, 0.05, 0.98);
    float3 fieldLinear = clamp(imOklabToLinear(lab), 0.0, 1.0);

    // The colored region starts at the bottom and expands up and out from the
    // lower centre. At spread == 1 it reaches zero exactly at the surface end,
    // which is itself blended into the page background. The gentle x term
    // keeps the upper dissolution from reading as a horizontal line.
    float verticalScale = mix(0.36, 1.0, spreadEase)
        * (0.94 + 0.06 * sin(uv.x * 3.4 + t * 0.06 + 0.7));
    float yEff = uv.y / max(verticalScale, 0.05);
    float verticalMask = 1.0 - smoothstep(0.0, 1.0, yEff);
    float coverage = saturate(presence * colorIntensity * verticalMask);

    // Premultiplied source-over in linear light: field * coverage + base * (1 - coverage).
    float3 premultiplied = fieldLinear * coverage;
    float3 finalLinear = premultiplied + base.rgb * (1.0 - coverage);
    float3 srgb = imLinearToSRGB(finalLinear);

    // Static triangular dither, keyed by device pixel and never by time. It
    // breaks 8-bit banding in the soft falloff without a moving grain layer.
    float scale = max(base.w, 1.0);
    float2 pixel = floor(position * scale);
    float dither = imHash21(pixel) + imHash21(pixel + float2(17.0, 31.0)) - 1.0;
    // Scale the dither out with coverage so the top of the surface meets
    // the plain page background exactly, including at high dither values.
    float ditherStrength = p2.w * smoothstep(0.0, 0.08, coverage);
    srgb += dither * (ditherStrength * (0.85 / 255.0));
    return half4(half3(clamp(srgb, 0.0, 1.0)), 1.0h);
}
