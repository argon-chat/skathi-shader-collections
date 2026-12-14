import sk;
import sk.math;
import sk.noise;

// Projected dust grains move with the fluid, independently of the glass.
float dustLayer(float2 p, float t, float density)
{
    float2 q = p * 59.0;
    float3 h = hash3(q);
    float2 pos = frac(q) - 0.5 - (h.xy - 0.5) * 0.7;
    float spark = 0.68 + 0.32 * sin(t * 3.8 + h.z * 128.0);
    return h.z < density ? spark * exp(-dot(pos, pos) * 34.0) : 0.0;
}

[SkEffect("crystalized-ball")]
[SkDoc("Glowing dust in a glass sphere. Modes: swirl, orbit, storm.")]
struct CrystalizedBall : IEffect
{
    [SkColor] [SkDefault("#712bff")] float4 glass;
    [SkColor] [SkDefault("#ff54cf")] float4 particles;
    [SkColor] [SkDefault("#ffe1f5")] float4 edge;
    [SkRange(0.0, 2.0)] [SkDefault("0")] float mode;
    [SkAnimated] [SkRange(0.0, 4.0)] [SkDefault("1")] float speed;
    [SkRange(0.3, 1.25)] [SkDefault("0.8")] float radius;
    [SkRange(0.0, 2.0)] [SkDefault("1")] float swirl;
    [SkRange(0.0, 1.0)] [SkDefault("0.6")] float density;
    [SkRange(0.0, 2.0)] [SkDefault("1")] float current;
    [SkRange(0.0, 2.0)] [SkDefault("1")] float glow;
    [SkRange(0.0, 2.0)] [SkDefault("1")] float refraction;
    [SkRange(0.0, 2.0)] [SkDefault("1")] float attraction;
    [SkPointer] float2 pointer;

    float4 shade(EffectInput input)
    {
        float t = input.time * speed;
        float2 p = input.centered() / radius;
        float r = length(p);
        if (r > 1.48) return 0.0;
        float2 cursor = (pointer - 0.5) * input.size * 2.0 / max(1.0, min(input.size.x, input.size.y) * radius);
        float2 delta = p - cursor;
        float pull = exp(-dot(delta, delta) * 2.6) * attraction;
        float2 axis = p / max(r, 0.0001);
        float crackle = Simplex.at(axis * 14.0 + t * 0.61) + 0.48 * Simplex.at(axis * 41.0 - t);
        float rim = abs(r - 0.99 + current * 0.018 * crackle);
        float electric = exp(-rim * 128.0) * (1.1 + 1.4 * pull);
        float halo = exp(-rim * 11.0) * glow;
        float3 rgb = edge.rgb * electric + (particles.rgb * 0.65 + glass.rgb * 0.4) * halo;
        float alpha = electric + halo * 0.6;
        if (r < 1.0)
        {
            float z = sqrt(saturate(1.0 - r * r));
            float2 q = p * (1.0 + (1.0 - z) * 0.52 * refraction);
            q += (sk_rotate(delta, 1.7) - delta) * pull * 0.65;
            float flow = 0.27 * sin(t * 0.77 + q.x * 3.0) + 0.09 * sin(t + q.y * 6.0);
            float h = q.y - flow - 0.24;
            if (mode > 0.5) h = mode > 1.5 ? flow : 0.18 - abs(r - 0.6 + flow * 0.38);
            float cloud = smoothstep(-0.2, 0.34, h) + 0.57 * exp(-abs(h) * 15.0);
            float2 dust = sk_rotate(q, (1.0 - r) * swirl * (2.1 + sin(t)) + 0.22 * t);
            float specks = dustLayer(dust, t, density) + dustLayer(dust * 1.55 - t * 0.08, -t, density);
            float power = (cloud + 0.16 + 0.64 * pull) * (specks * 1.52 + 0.14);
            float shine = pow(saturate(dot(float3(p, z), normalize(float3(-0.5, -0.72, 0.4)))), 64.0);
            rgb += glass.rgb * (0.1 + 0.37 * pow(1.0 - z, 2.0));
            rgb += particles.rgb * power + edge.rgb * (shine * 0.63 + max(0.0, power - 0.8));
            alpha += 0.25 + power;
        }
        return float4(saturate(rgb), saturate(max(alpha, max(rgb.r, max(rgb.g, rgb.b)))));
    }
};
