import sk;
import sk.math;
import sk.noise;
import sk.color;

// Calculate the ribbon coordinates analytically. A noise field carried in
// those coordinates supplies the dust without a particle buffer or history.
[SkEffect("ring-field")]
[SkDoc("Folding rings of luminous dust. Set flow to 0 for outward, 1 for inward.")]
struct RingField : IEffect
{
    [SkColor] [SkDefault("#2f6fe0")] float4 outer;
    [SkColor] [SkDefault("#b8f3ff")] float4 inner;
    [SkRange(0.0, 1.0)] [SkDefault("0")] float flow;
    [SkAnimated] [SkRange(0.0, 4.0)] [SkDefault("1")] float speed;
    [SkRange(2.0, 24.0)] [SkDefault("6")] float rings;
    [SkRange(0.0, 0.8)] [SkDefault("0.34")] float thickness;
    [SkRange(1.0, 12.0)] [SkDefault("3")] float folds;
    [SkRange(0.0, 1.0)] [SkDefault("0.9")] float fold;
    [SkRange(0.0, 1.0)] [SkDefault("0.14")] float dust;
    [SkRange(0.0, 1.0)] [SkDefault("0.42")] float innerRadius;
    [SkRange(1.05, 2.5)] [SkDefault("1.3")] float outerRadius;
    [SkRange(0.0, 1.0)] [SkDefault("0.05")] float flowSpeed;
    [SkRange(0.0, 0.45)] [SkDefault("0.13")] float morph;
    [SkRange(0.0, 12.0)] [SkDefault("3")] float lobes;
    [SkRange(0.0, 1.0)] [SkDefault("0.45")] float turbulence;
    [SkRange(-2.0, 2.0)] [SkDefault("0.4")] float twist;
    [SkRange(0.5, 2.0)] [SkDefault("1")] float aspect;
    [SkRange(0.0, 75.0)] [SkDefault("0")] float tilt;
    [SkRange(0.0, 1.0)] [SkDefault("0.05")] float sparkle;
    [SkRange(0.0, 2.0)] [SkDefault("0.4")] float glow;
    [SkRange(0.0, 3.0)] [SkDefault("1")] float intensity;
    [SkPointer] float2 pointer;
    [SkDefault("0.5 0.5")] float2 origin;
    [SkAnimatedFor(1.6)] [SkDefault("-10")] float clickTime;

    float4 shade(EffectInput input)
    {
        float t = input.time * speed;
        float2 p = input.centered();
        float2 extent = input.size * 2.0 / max(1.0, min(input.size.x, input.size.y));
        float2 delta = (input.local - pointer) * extent;
        float age = input.time - clickTime;
        float wave = length((input.local - origin) * extent) - 1.68 * age;
        float hit = saturate(1.0 - age / 1.6) * exp(-wave * wave * 28.0);
        p -= delta * exp(-dot(delta, delta) * 5.0) * 0.58;
        p *= 1.0 + 0.12 * hit;
        float a = tilt * SK_PI / 180.0;
        p /= max(0.55, 1.0 + p.y * sin(a) * 0.32);
        p /= float2(aspect, cos(a));
        float r = length(p);
        float angle = safeAtan2(p.y, p.x) + 0.08 * t;
        float spin = angle - twist * r * 2.5;
        float ripples = sin(9.0 * spin + t * 0.45) + 0.5 * sin(15.0 * angle - t);
        float shape = sin(round(lobes) * spin + 0.49 * t) + 0.28 * turbulence * ripples;
        float u = (r - innerRadius) / (outerRadius - innerRadius);
        float envelope = saturate(4.0 * u * (1.0 - u));
        if (envelope <= 0.0) return 0.0;
        float v = u + morph * shape * 0.48 * envelope;
        float progress = t * flowSpeed * (flow < 0.5 ? 1.0 : -1.0);
        float lane = v * round(rings) - progress;
        float strand = abs(frac(lane + 0.5) - 0.5);
        float width = 0.024 + thickness * fold * abs(sin(round(folds) * angle + round(lane) * 1.63 + 0.56 * t));
        float band = exp(-strand * strand / (width * width)) / sqrt(width + 0.08);
        float2 grainUV = sk_rotate(p, t * 0.05) * 175.0 - 4.0 * t;
        float2 grains = hash2(grainUV);
        float points = pow(grains.x, 5.0) + 0.16 * hash(input.px);
        float glints = smoothstep(1.0 - max(0.0001, sparkle), 1.0, grains.y) * points;
        float light = intensity * envelope * (dust * points + band * (points + 0.16 * glow) + hit * 0.5);
        float3 tint = Color.fromSrgb(inner).mix(Color.fromSrgb(outer), saturate(u)).toSrgb().rgb;
        float3 color = tint * light + glints * envelope * band;
        return saturate(float4(color, max(light, max(color.r, max(color.g, color.b)))));
    }
};
