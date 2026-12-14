import sk;
import sk.math;
import sk.noise;
import sk.sample;

// Put text, an SVG or an image on a transparent element. Its alpha supplies
// the mask, so the effect works with any font and any language.
[SkEffect("neon-logo")]
[SkContent]
[SkDoc("A thermal gradient over the element's alpha. Modes: plasma, chrome and outline.")]
struct NeonLogo : IEffect
{
    [SkColor] [SkDefault("#4421ff")] float4 cold;
    [SkColor] [SkDefault("#00efff")] float4 warm;
    [SkColor] [SkDefault("#ff55e6")] float4 hot;
    [SkColor] [SkDefault("#0a051d")] float4 background;
    [SkRange(0.0, 2.0)] [SkDefault("0")] float mode;
    [SkAnimated] [SkRange(0.0, 4.0)] [SkDefault("1")] float speed;
    [SkRange(0.0, 2.0)] [SkDefault("0.5")] float distortion;
    [SkRange(0.0, 3.0)] [SkDefault("1")] float frequency;
    [SkRange(0.0, 2.0)] [SkDefault("1")] float glow;
    [SkRange(0.0, 1.0)] [SkDefault("0.08")] float grain;
    [SkRange(0.0, 0.6)] [SkDefault("0.22")] float radius;
    [SkRange(0.0, 1.0)] [SkDefault("1")] float melt;
    [SkPointer] float2 pointer;

    float4 shade(EffectInput input)
    {
        float t = input.time * speed;
        float size = min(input.size.x, input.size.y);
        float2 p = input.centered();
        float2 delta = (input.local - pointer) * input.size / max(1.0, size);
        float n = Simplex.at(p * 2.6 + float2(0.18 * t, -0.5 * t));
        float d = length(delta) + 0.03 * n;
        float heat = melt * (1.0 - smoothstep(0.0, max(0.001, radius), d));
        float2 q = input.px - delta * (size * heat * 1.7);
        q.y += size * (distortion * n * 0.009 + heat * 0.1);
        float mask = input.contentAtPx(q).a;

        // Dither the wide halo to soften repeated edges on high-contrast type.
        float2 jitter = (hash2(input.px) - 0.5) * size * 0.014;
        float inner = disc<16>(Content(input), q + jitter * 0.15, size * 0.016).a;
        float outer = disc<20>(Content(input), q + jitter, size * 0.066).a;
        float lip = saturate(abs(inner - mask) * 1.9);
        float field = p.x * 2.8 - p.y * 3.4 + n * 1.2 + 1.7 * outer + 1.4 * inner;
        float v = 0.5 + 0.5 * sin(field * frequency + t * 1.6);
        if (mode > 0.5 && mode < 1.5) v = 0.5 + 0.5 * sin(2.0 * field * frequency - t);
        float3 rgb = lerp(cold.rgb, warm.rgb, smoothstep(0.0, 0.53, v));
        rgb = lerp(rgb, hot.rgb, smoothstep(0.51, 0.95, v));
        float core = mask * (mode > 1.5 ? lip : 1.0);
        float3 light = rgb * (0.32 * outer + 0.5 * inner + lip * 0.6) * glow;
        float3 result = lerp(background.rgb, rgb, core) + light;
        result += pow(v, 12.0) * mask * (mode > 1.5 ? lip : 0.48);
        result = lerp(result, background.rgb, smoothstep(0.35, 0.62, heat));
        result += grain * (hash(input.px) - 0.5) * (mask + outer);
        return float4(saturate(result), 1.0);
    }
};
