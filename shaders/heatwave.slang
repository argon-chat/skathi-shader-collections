import sk;
import sk.math;
import sk.noise;

// Expanding wavefronts viewed through a cone of hot air.
float3 rgb24(float rgb)
{
    uint bits = uint(rgb);
    return float3(bits >> 16, (bits >> 8) & 255u, bits & 255u) / 255.0;
}

[SkEffect("heatwave")]
[SkDoc("Radiating heat arcs. Sources 0..4: bottom, top, left, right, center.")]
struct Heatwave : IEffect
{
    [SkColor] [SkDefault("#957aff")] float4 color1;
    [SkColor] [SkDefault("#ffffff")] float4 color2;
    [SkRange(0.0, 16777215.0)] [SkDefault("14352256")] float rgb3;
    [SkRange(0.0, 16777215.0)] [SkDefault("16777215")] float rgb4;
    [SkRange(0.0, 16777215.0)] [SkDefault("16777215")] float rgb5;
    [SkRange(0.0, 4.0)] [SkDefault("0")] float source;
    [SkAnimated] [SkRange(0.0, 4.0)] [SkDefault("1")] float speed;
    [SkRange(-90.0, 90.0)] [SkDefault("0")] float tilt;
    [SkRange(0.4, 2.5)] [SkDefault("1")] float spacing;
    [SkRange(0.2, 2.0)] [SkDefault("1")] float spread;
    [SkRange(0.2, 2.0)] [SkDefault("1")] float stretch;
    [SkRange(0.1, 3.0)] [SkDefault("1")] float sharpness;
    [SkRange(0.0, 2.0)] [SkDefault("1")] float heat;
    [SkRange(0.0, 1.0)] [SkDefault("0.3")] float fill;
    [SkRange(0.0, 1.0)] [SkDefault("0.25")] float haze;
    [SkRange(0.0, 1.0)] [SkDefault("0")] float shimmer;
    [SkRange(0.0, 1.0)] [SkDefault("0.25")] float grain;
    [SkRange(0.0, 1.0)] [SkDefault("0")] float fade;
    [SkRange(0.0, 1.0)] [SkDefault("1")] float opacity;
    [SkRange(0.0, 2.0)] [SkDefault("1")] float mouseStrength;
    [SkPointer] float2 pointer;
    [SkDefault("0.5 0.5")] float2 origin;
    [SkAnimatedFor(1.6)] [SkDefault("-10")] float clickTime;

    float4 shade(EffectInput input)
    {
        float t = input.time * speed;
        float2 uv = input.local - 0.5;
        float2 aspect = input.size / max(1.0, input.size.y);
        float2 p = uv * aspect;
        int side = int(round(source));
        if (side == 1) p = -p;
        if (side == 2 || side == 3)
            p = float2(p.y, -p.x) * (side == 2 ? 1.0 : -1.0) / max(0.001, aspect.x);
        p.y = (side == 4 ? 0.0 : 0.45) - p.y;
        p = sk_rotate(p, tilt * SK_PI / 180.0);
        p /= float2(spread, stretch);
        if (side != 4) p.x *= 0.64;
        float r = max(0.001, length(p));
        float cone = side == 4 ? 1.0 : saturate(p.y / r);
        float age = input.time - clickTime;
        float wave = length((input.local - origin) * aspect) - age * 0.88;
        float pulse = exp(-wave * wave * 115.0) * saturate(1.0 - age / 1.6);
        float2 delta = (input.local - pointer) * aspect;
        float hover = mouseStrength * exp(-dot(delta, delta) * 29.0);

        // A sublinear phase expands the separation between consecutive arcs.
        float phase = 6.35 * pow(r, 0.65) / spacing - 0.83 * t - 0.39;
        phase += shimmer * 0.14 * Simplex.at(p * 7.0 + float2(t, -t)) - 0.19 * pulse;
        float d = abs(frac(phase + 0.5) - 0.5);
        float band = exp(-d * d * (1.7 + 1.3 * sharpness) / (0.055 + fill * 0.54));
        float power = (band + haze * (0.04 + 2.45 * r * r)) * heat;
        power *= cone * smoothstep(0.0, 0.14, r);
        power += hover * (0.16 + band * 0.32) + 1.1 * pulse;
        float n = hash(input.px + floor(t * 15.0) * float2(13.0, 71.0)) - 0.5;
        power *= 1.0 + grain * n * 0.68;
        float3 rgb = lerp(color1.rgb * float3(0.76, 0.74, 1.0), color2.rgb, smoothstep(0.30, 0.68, power));
        rgb = lerp(rgb, rgb24(rgb3), smoothstep(0.7, 0.91, power));
        rgb = lerp(rgb, rgb24(rgb4), smoothstep(0.94, 1.1, power));
        rgb = lerp(rgb, rgb24(rgb5), smoothstep(1.13, 1.49, power));
        float alpha = smoothstep(0.01, 0.45, power + grain * n * 0.45) * opacity * saturate(1.0 - r * fade);
        return sk_premultiply(float4(saturate(rgb * (0.98 + power * 0.08 + grain * n)), alpha));
    }
};
