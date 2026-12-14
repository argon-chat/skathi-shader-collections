import sk;
import sk.math;
import sk.noise;
import sk.sdf;

// An original alpine print with separate ink, diffraction and glitter layers.
float diamond(float2 p, float size)
{
    return 1.0 - smoothstep(size, size + 0.008, abs(p.x) + abs(p.y));
}

float3 alpinePrint(float2 p, float3 sky, float3 light, float3 gold, float t)
{
    float3 ink = sky * 0.16;
    float3 rgb = lerp(sky, light, smoothstep(-0.88, 0.24, p.y));
    float2 stars = p * 13.0;
    float3 h = hash3(stars);
    float2 star = frac(stars) - 0.16 - h.xy * 0.68;
    rgb += step(0.82, h.z) * exp(-dot(star, star) * 114.0) * 0.86;
    float2 moon = p - float2(0.0, -0.305);
    float d = length(moon);
    rgb += gold * exp(-3.4 * d) * 0.34;
    rgb = lerp(rgb, gold, 1.0 - smoothstep(0.291, 0.298, d));
    float rays = 0.5 + 0.5 * cos(64.0 * safeAtan2(moon.y, moon.x));
    rgb += gold * smoothstep(0.31, 0.32, d) * exp(-abs(d - 0.33) * 5.0) * pow(rays, 8.0) * 0.42;
    rgb += gold * 0.76 * exp(-abs(d - 0.325) * 310.0);
    for (int i = 0; i < 4; i++)
    {
        float layer = float(i);
        float x = p.x * 2.8 + layer * 9.0;
        float roughness = sk_fbm(float2(x * 3.0, layer)) - 0.5;
        float ridge = 0.04 + layer * 0.143 - abs(p.x) * 0.38 + 0.21 * sin(x * 1.65) + roughness * 0.22;
        float3 rock = lerp(sky * 1.2 + light * 0.24, ink, layer / 3.0);
        rock += light * 0.4 * saturate(1.0 - abs(p.y - ridge) * 6.0) * saturate(roughness * 6.0 + 0.2);
        rgb = lerp(rgb, rock, smoothstep(ridge - 0.006, ridge + 0.006, p.y));
    }
    if (p.y > 0.405)
    {
        float ripple = sk_value_noise(float2(p.x * 11.0, p.y * 140.0 + t));
        float path = exp(-abs(p.x + 0.12 * (ripple - 0.5)) * 6.6);
        rgb = lerp(ink, light * 0.65, ripple * 0.44);
        rgb += path * gold * (0.32 + ripple) * (1.0 - smoothstep(0.405, 0.84, p.y));
    }
    return rgb;
}

[SkEffect("holo-card")]
[SkDoc("Tilting collectible with a foil print. Finishes: spectrum, etched, glitter.")]
struct HoloCard : IEffect
{
    [SkColor] [SkDefault("#353485")] float4 ink;
    [SkColor] [SkDefault("#ff748c")] float4 sky;
    [SkColor] [SkDefault("#ffe695")] float4 sun;
    [SkRange(0.0, 2.0)] [SkDefault("0")] float finish;
    [SkAnimated] [SkRange(0.0, 4.0)] [SkDefault("1")] float speed;
    [SkRange(0.4, 1.1)] [SkDefault("0.84")] float scale;
    [SkRange(0.0, 1.0)] [SkDefault("0.65")] float tilt;
    [SkRange(-30.0, 30.0)] [SkDefault("-5")] float rotation;
    [SkRange(0.0, 2.0)] [SkDefault("1")] float foil;
    [SkRange(0.0, 2.0)] [SkDefault("0.85")] float glitter;
    [SkRange(0.0, 2.0)] [SkDefault("1")] float glare;
    [SkRange(0.0, 1.0)] [SkDefault("0.8")] float parallax;
    [SkPointer] float2 pointer;

    float4 shade(EffectInput input)
    {
        float t = input.time * speed;
        float2 mouse = 2.0 * pointer - 1.0;
        float hover = 1.0 - smoothstep(0.8, 1.04, max(abs(mouse.x), abs(mouse.y)));
        float2 lean = (mouse * hover + 0.44 * float2(sin(t), cos(t * 0.8))) * tilt;
        float2 p = sk_rotate(input.centered(), -rotation * (SK_PI / 180.0)) / scale;
        p /= max(0.5, 1.0 - 0.23 * dot(p, lean));
        p *= 1.0 + lean * lean * 0.17;
        float d = Sdf.roundedBox(p, float2(0.708, 1.0), 0.076);
        if (d > 0.0)
        {
            float shadow = Sdf.roundedBox(p - float2(0.01, 0.07), float2(0.69, 0.95), 0.084);
            return float4(0.0, 0.0, 0.0, 0.52 * exp(-max(shadow, 0.0) * 10.0));
        }
        float2 q = p + lean * parallax * 0.09;
        float3 art = alpinePrint(q, ink.rgb, sky.rgb, sun.rgb, t);
        float3 gilding = lerp(sun.rgb, float3(1.0), 0.23);
        float frame = Sdf.roundedBox(p, float2(0.594, 0.819), 0.25);
        float3 base = lerp(art, ink.rgb * 0.25, smoothstep(-0.008, 0.0, frame));
        float lines = min(abs(d + 0.046), min(abs(frame), abs(frame - 0.025)));
        base = lerp(base, gilding, 1.0 - smoothstep(0.003, 0.009, lines));
        if (d > -0.019) base = gilding;
        float2 corner = abs(p) - float2(0.545, 0.84);
        float ornament = diamond(corner, 0.063) + diamond(float2(p.x, abs(p.y) - 0.886), 0.049);
        ornament += diamond(float2(abs(p.x) - 0.114, abs(p.y) - 0.886), 0.022);
        base = lerp(base, gilding, saturate(ornament));

        float phase = p.x * 1.64 + p.y * 0.91 + dot(lean, float2(2.4, 1.4)) + t * 0.37;
        float3 spectrum = 0.52 + 0.48 * cos(SK_TAU * (phase + float3(0.0, 0.33, 0.67)));
        float groove = 0.5 + 0.5 * sin((p.x - p.y) * 217.0);
        float reflectance = pow(0.5 + 0.5 * sin(phase * 2.65), 2.0);
        float3 outColor = base + spectrum * foil * (0.115 + reflectance * 0.45) * (0.58 + 0.42 * groove);
        if (finish > 0.5 && finish < 1.5) outColor = base + gilding * foil * reflectance * groove * 0.46;
        float highlight = exp(-pow(abs(phase - 1.5 * sin(t * 0.37) - t * 0.37), 2.0) * 2.4);
        float fleck = hash(p * 132.0);
        float spark = pow(saturate(0.5 + 0.5 * sin(fleck * 340.0 + phase * 7.0)), 12.0);
        outColor += glitter * spark * step(finish > 1.5 ? 0.76 : 0.94, fleck) * (spectrum + 0.4);
        outColor += glare * highlight * 0.24;
        return float4(saturate(outColor), 1.0);
    }
};
