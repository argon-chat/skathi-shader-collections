import sk;
import sk.math;
import sk.noise;

// Project a set of helical strands down the axis of a tunnel. Work in
// log-polar space so one distance evaluation covers every turn of a layer.
[SkEffect("line-spiral")]
[SkDoc("Luminous spirals. Direction 0 is clockwise, 1 is counterclockwise.")]
struct LineSpiral : IEffect
{
    [SkColor] [SkDefault("#ffffff")] float4 color1;
    [SkColor] [SkDefault("#f6ffff")] float4 color2;
    [SkRange(0.0, 16777215.0)] [SkDefault("6737919")] float rgb3;
    [SkRange(0.0, 1.0)] [SkDefault("0")] float direction;
    [SkAnimated] [SkRange(0.0, 4.0)] [SkDefault("1")] float speed;
    [SkRange(1.0, 16.0)] [SkDefault("5")] float lines;
    [SkRange(1.0, 6.0)] [SkDefault("3")] float layers;
    [SkRange(0.0, 3.0)] [SkDefault("1")] float twist;
    [SkRange(0.1, 5.0)] [SkDefault("1")] float thickness;
    [SkRange(0.0, 2.0)] [SkDefault("0.2")] float spin;
    [SkRange(0.0, 2.0)] [SkDefault("0.5")] float warp;
    [SkRange(0.0, 1.0)] [SkDefault("0.6")] float streaks;
    [SkRange(0.1, 3.0)] [SkDefault("1")] float depth;
    [SkRange(0.0, 2.0)] [SkDefault("0.35")] float blur;
    [SkRange(0.0, 2.0)] [SkDefault("0.6")] float glow;
    [SkRange(0.0, 3.0)] [SkDefault("1")] float brightness;
    [SkRange(0.0, 3.0)] [SkDefault("1")] float colorSpread;
    [SkRange(0.0, 1.0)] [SkDefault("0.15")] float colorSpeed;
    [SkRange(0.0, 1.0)] [SkDefault("0")] float grain;
    [SkRange(0.0, 1.0)] [SkDefault("0")] float fade;
    [SkRange(0.0, 1.0)] [SkDefault("0")] float variation;
    [SkPointer] float2 pointer;
    [SkDefault("0.5 0.5")] float2 origin;
    [SkAnimatedFor(1.6)] [SkDefault("-10")] float clickTime;

    float4 shade(EffectInput input)
    {
        float2 p = input.centered();
        float t = input.time * speed;
        float r = max(0.0001, length(p));
        float z = log(r) * depth;
        float angle = safeAtan2(p.y, p.x) * (direction < 0.5 ? 1.0 : -1.0);
        float2 aspect = input.size / max(1.0, input.size.y);
        float2 delta = (input.local - pointer) * aspect;
        float age = input.time - clickTime;
        float wave = length((input.local - origin) * aspect) - age * 0.86;
        float flash = 1.8 * exp(-wave * wave * 115.0) * saturate(1.0 - age / 1.6)
                    + 0.92 * exp(-dot(delta, delta) * 24.0);
        float px = 2.0 / max(1.0, min(input.size.x, input.size.y));
        float count = round(lines);
        float period = SK_TAU / count;
        float3 rgb = 0.0;
        float alpha = 0.0;
        uint bits = uint(rgb3);
        float3 tint = float3(bits >> 16, (bits >> 8) & 255u, bits & 255u) / 255.0;
        float3 base = tint * float3(0.8, 0.65, 1.0);
        float3 halo = base * base;

        for (int i = 0; i < int(round(layers)); ++i)
        {
            float layer = float(i);
            float seed = layer * 2.39996;
            float pitch = twist * (1.86 + 0.22 * sin(seed));
            float bend = sin(angle + seed + z * 1.25 - t * 0.45);
            float turn = angle + z * pitch - t * spin + warp * 0.38 * bend;
            turn += layer * period / layers + variation * 0.2 * sin(angle * 3.0 + seed + t);
            float lane = round(turn / period);
            float distance = abs(turn - lane * period) * r / sqrt(1.0 + pitch * pitch);
            // Periodic in the strand angle, including across the atan2 seam.
            float theta = lane * period;
            float glint = 0.5 + 0.5 * cos(z * 2.25 + theta + seed - t * 1.72);
            float pulse = lerp(0.37, glint * glint, streaks);
            float light = 0.25 + 0.64 * pulse + flash;
            float size = (0.17 + r) * (0.07 + 1.28 * pulse);
            float width = thickness * size * 0.008;
            float soft = 0.52 * px + width * blur * 0.7;
            float line = 1.0 - smoothstep(width - soft, width + soft, distance);
            float bloom = exp(-distance / (0.008 + width * 4.5)) * glow * light * light * 1.85;
            float bands = 0.5 + 0.5 * sin((z + cos(theta + seed)) * colorSpread + t * colorSpeed * SK_TAU);
            float3 core = lerp(color1.rgb, color2.rgb, bands);
            float3 color = lerp(base, core, smoothstep(0.35, 0.92, light));
            float strength = saturate(light * 1.85) * smoothstep(0.09, 0.5, r);
            rgb += (line * color + bloom * (halo + 0.11)) * strength;
            alpha += (line + bloom * 0.28) * strength;
        }
        float v = saturate(1.0 - r * 0.63 * fade);
        rgb *= brightness * (1.0 + grain * (hash(input.px) - 0.5));
        return float4(saturate(rgb), saturate(max(alpha, max(rgb.r, max(rgb.g, rgb.b))))) * v;
    }
};
