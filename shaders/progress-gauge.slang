import sk;
import sk.math;

float2 gaugeDirection(float fraction)
{
    float angle = (fraction - 0.5) * (SK_TAU * 2.0 / 3.0);
    return float2(sin(angle), -cos(angle));
}

float3 gaugeZone(float fraction)
{
    if (fraction < 0.4) return float3(255, 107, 107) / 255.0;
    if (fraction < 0.7) return float3(245, 166, 35) / 255.0;
    return float3(62, 207, 142) / 255.0;
}

[SkEffect("progress-gauge")]
[SkDoc("240 degree meter. Progress is a percentage. Zones 0 off, 1 automatic, 2 fixed accent.")]
struct ProgressGauge : IEffect
{
    [SkDefault("50")] [SkRange(0.0, 100.0)] float progress;
    [SkDefault("35")] [SkRange(0.0, 120.0)] float ticks;
    [SkDefault("0")] [SkRange(0.0, 2.0)] float zones;
    [SkColor] [SkDefault("#ededed")] float4 accent;
    [SkColor] [SkDefault("#ededed")] float4 ink;
    [SkColor] [SkDefault("#a1a1a1")] float4 secondary;
    [SkColor] [SkDefault("#666666")] float4 muted;
    [SkColor] [SkDefault("#16161b")] float4 paper;

    float4 shade(EffectInput input)
    {
        float2 p = input.local * float2(200.0, 168.0) - 100.0;
        float aa = 110.0 / max(input.size.x, 1.0);
        float radius = length(p);
        if (radius < 68.0 - aa || radius > 97.0 + aa) return paper;

        float value = saturate(progress * 0.01);
        float u = atan2(p.x, -p.y) / (SK_TAU * 2.0 / 3.0) + 0.5;
        float t = saturate(u);
        float3 rgb = paper.rgb;

        float count = round(ticks);
        if (count > 0.0 && radius > 88.0 - aa)
        {
            float index = round(t * count);
            float f = index / count;
            float2 dir = gaugeDirection(f);
            bool major = int(index) % 5 == 0;
            float2 nearest = dir * clamp(dot(p, dir), 90.0, major ? 96.0 : 93.5);
            float d = length(p - nearest) - (major ? 1.0 : 0.7);
            float3 color = f <= value + 0.0001 ? secondary.rgb : lerp(paper.rgb, muted.rgb, 0.55);
            rgb = lerp(rgb, color, 1.0 - smoothstep(-aa, aa, d));
        }

        float track = length(p - 78.0 * gaugeDirection(t)) - 6.0;
        float3 base = lerp(paper.rgb, ink.rgb, 0.1);
        if (zones > 0.5 && u == t) base = lerp(base, gaugeZone(t), 0.2);
        rgb = lerp(rgb, base, 1.0 - smoothstep(-aa, aa, track));

        float3 color = abs(zones - 1.0) < 0.5 ? gaugeZone(value) : accent.rgb;
        if (progress >= 0.05)
        {
            float arc = length(p - 78.0 * gaugeDirection(min(t, value))) - 6.0;
            rgb = lerp(rgb, color, 1.0 - smoothstep(-aa, aa, arc));
        }

        float knob = length(p - 78.0 * gaugeDirection(value));
        rgb = lerp(rgb, paper.rgb, 1.0 - smoothstep(9.25 - aa, 9.25 + aa, knob));
        rgb = lerp(rgb, color, 1.0 - smoothstep(5.75 - aa, 5.75 + aa, knob));
        return float4(rgb, 1.0);
    }
};
