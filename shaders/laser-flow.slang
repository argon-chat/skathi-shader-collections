import sk;
import sk.math;
import sk.noise;
import sk.sdf;

[SkEffect("laser-flow")]
[SkDoc("A falling beam and a ribbon of light around a surface. Modes: panel, horizon, twin.")]
struct LaserFlow : IEffect
{
    [SkColor] [SkDefault("#5935ff")] float4 fog;
    [SkColor] [SkDefault("#ff66bd")] float4 beam;
    [SkColor] [SkDefault("#fff1fb")] float4 core;
    [SkRange(0.0, 2.0)] [SkDefault("0")] float mode;
    [SkAnimated] [SkRange(0.0, 4.0)] [SkDefault("1")] float speed;
    [SkRange(-0.75, 0.75)] [SkDefault("0.24")] float offsetX;
    [SkRange(-0.7, 0.8)] [SkDefault("0.15")] float impact;
    [SkRange(0.15, 3.0)] [SkDefault("1")] float width;
    [SkRange(0.2, 1.0)] [SkDefault("0.78")] float surface;
    [SkRange(0.0, 1.0)] [SkDefault("0.55")] float haze;
    [SkRange(0.0, 2.0)] [SkDefault("1")] float glow;
    [SkRange(0.0, 2.0)] [SkDefault("1")] float wisps;
    [SkRange(0.0, 1.0)] [SkDefault("0.55")] float tracking;
    [SkPointer] float2 pointer;

    float4 shade(EffectInput input)
    {
        float2 p = input.centered();
        float t = input.time * speed;
        float aspect = max(1.0, input.size.x / max(1.0, input.size.y));
        float halfWidth = mode > 0.5 && mode < 1.5 ? aspect + 1.0 : surface * aspect;
        float2 mouse = 2.0 * pointer - 1.0;
        float hover = 1.0 - smoothstep(0.88, 1.1, max(abs(mouse.x), abs(mouse.y)));
        float target = clamp(offsetX + mouse.x * hover * tracking, -0.92, 0.92) * halfWidth;
        if (mode > 0.5 && mode < 1.5) target *= aspect / halfWidth;
        float x = mode > 1.5 ? abs(p.x) - abs(target) : p.x - target;
        float y = p.y - impact;
        float panel = Sdf.roundedBox(float2(p.x, y - 1.5), float2(halfWidth, 1.5), 0.105);
        float dist = abs(panel);
        float flicker = 0.94 + 0.06 * sin(7.5 * t) + 0.035 * sin(15.1 * t);
        float w = width * (0.008 + 0.017 * exp(-abs(y) * 5.0));
        float splash = length(float2(x, y * 1.7));
        float d = abs(x) / w;
        float vertical = 1.0 - smoothstep(-0.02, 0.018, y);
        float spill = exp(-abs(x) * 1.28 - max(0.0, y) * 3.4);
        float travel = abs(x) + max(0.0, y);
        float ripple = 0.86 + 0.14 * sin(15.0 * travel - t * 5.8);
        float line = vertical * exp(-d * d * 1.12) + exp(-dist * 154.0) * spill * 3.1;
        float aura = vertical * (exp(-d * 0.26) + 0.23 * exp(-d * 0.052));
        aura += exp(-dist * 17.0) * spill * ripple * 2.0 + 1.6 * exp(-splash * 5.5);
        float cloud = sk_fbm(p * float2(3.2, 2.4) + float2(t * 0.26, -t * 0.31));
        float mist = (exp(-abs(x) * 2.2) + exp(-dist * 3.6)) * cloud * haze;

        // Thin moving streaks around the shaft.
        float strand = x * 124.0;
        float2 seed = hash2(strand);
        float head = frac(seed.y + t * (0.33 + seed.x * 0.81)) * 1.75 - 1.5;
        float sparks = exp(-abs(y - head) * 16.0 - abs(x) * 6.0 - abs(frac(strand) - 0.5) * 8.0);
        float3 rgb = fog.rgb * mist + beam.rgb * (aura * glow * flicker + sparks * wisps);
        rgb += core.rgb * (line * 1.8 + exp(-splash * 8.0));
        float inside = smoothstep(0.0, 0.012, -panel);
        rgb *= 1.0 - 0.86 * inside;
        rgb += inside * (fog.rgb * 0.042 + core.rgb * 0.022);
        float a = max(max(rgb.r, rgb.g), max(rgb.b, inside * 0.58));
        return saturate(float4(rgb, a));
    }
};
