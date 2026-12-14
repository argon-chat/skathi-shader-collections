import sk;
import sk.math;
import sk.noise;

// An independent interpretation of https://shaders.paper.design/grain-gradient.
// Each field returns a height. The same palette, edge softness and grain apply
// to every shape, including the small static previews in the gallery.
float superellipse(float2 p, float2 radius)
{
    float2 q = abs(p / radius);
    return pow(dot(q * q, q), 1.0 / 3.0);
}

float corners(float2 p, float t)
{
    float2 drift = float2(0.068 * sin(t), 0.12 * sin(t * 0.79));
    float a = superellipse(p - float2(-0.43, 0.42) - drift, float2(0.41, 0.62));
    float b = superellipse(p - float2(0.43, -0.46) - drift.yx * 0.6,
                           float2(0.41, 0.45 + 0.08 * sin(t * 1.23)));
    float h = (1.08 - min(a, b)) * 1.48;
    return min(h, 0.98 - 0.08 * max(0.0, h - 0.98));
}

float pattern(float2 p, int shape, float t)
{
    if (shape == 1) // Wave
    {
        float y = p.y + 0.24 * sin(3.55 * p.x + t) + 0.09 * cos(5.4 * p.x - t);
        return 1.0 - abs(y + 0.05) * 2.45;
    }
    if (shape == 2) // Dots
    {
        float2 grid = p * 3.25;
        grid.x += floor(grid.y + 0.5) * 0.5;
        float pulse = sin(t * 1.75 + 2.7 * p.x - 3.1 * p.y);
        return 1.1 - length(frac(grid + 0.5) - 0.5) * (2.65 + 0.65 * pulse);
    }
    if (shape == 3) // Truchet
    {
        float2 grid = p * 2.5 + float2(t * 0.23, 0.27);
        float2 cell = frac(grid);
        if (hash(grid) < 0.5) cell.x = 1.0 - cell.x;
        float arc = min(length(cell), length(1.0 - cell));
        return 1.04 - abs(arc - 0.5) * 4.65;
    }
    if (shape == 4) // Ripple
    {
        float r = length(p);
        return 0.45 + 0.55 * cos(r * 19.0 - t * 2.3) - 0.21 * r;
    }
    if (shape == 5) // Blob
    {
        float a = safeAtan2(p.y, p.x);
        float radius = 0.38 + 0.07 * sin(3.0 * a + t) + 0.045 * cos(2.0 * a - t);
        return 1.16 - length(p) / radius;
    }

    // Sphere
    float2 xy = p * 2.48;
    float z = sqrt(saturate(1.0 - dot(xy, xy)));
    float3 light = normalize(float3(cos(t), sin(t), 0.55));
    float diffuse = dot(float3(xy, z), light);
    return lerp(-0.3, 0.61 + 0.43 * diffuse, smoothstep(0.0, 0.48, z));
}

// The 32-float effect block holds four CSS stops and the background as RGBA.
// Optional stops 5..7 fit losslessly as one RGB24 integer each. -1 means absent.
float4 unpackStop(float rgb)
{
    uint bits = uint(max(0.0, rgb));
    return float4(float3(bits >> 16, (bits >> 8) & 255u, bits & 255u) / 255.0, 1.0);
}

[SkEffect("grain-gradient")]
[SkDoc("A multicolor grain gradient. Shapes 0..6: corners, wave, dots, Truchet, ripple, blob, sphere.")]
struct GrainGradient : IEffect
{
    [SkColor] [SkDefault("#7300ff")] float4 color1;
    [SkColor] [SkDefault("#eba8ff")] float4 color2;
    [SkColor] [SkDefault("#00bfff")] float4 color3;
    [SkColor] [SkDefault("#2a00ff")] float4 color4;
    [SkColor] [SkDefault("#000000")] float4 background;
    [SkRange(0.0, 6.0)] [SkDefault("0")] float shape;
    [SkAnimated] [SkRange(0.0, 10.0)] [SkDefault("1")] float speed;
    [SkRange(0.01, 4.0)] [SkDefault("1")] float scale;
    [SkRange(0.0, 1.0)] [SkDefault("0.5")] float softness;
    [SkRange(0.0, 1.0)] [SkDefault("0.5")] float intensity;
    [SkRange(0.0, 1.0)] [SkDefault("0.25")] float noise;
    [SkRange(-360.0, 360.0)] [SkDefault("0")] float rotation;
    [SkRange(-1.0, 1.0)] [SkDefault("0")] float offsetX;
    [SkRange(-1.0, 1.0)] [SkDefault("0")] float offsetY;
    [SkRange(-1.0, 16777215.0)] [SkDefault("-1")] float rgb5;
    [SkRange(-1.0, 16777215.0)] [SkDefault("-1")] float rgb6;
    [SkRange(-1.0, 16777215.0)] [SkDefault("-1")] float rgb7;

    float4 palette(float h)
    {
        float count = rgb7 >= 0.0 ? 7.0 : rgb6 >= 0.0 ? 6.0 : rgb5 >= 0.0 ? 5.0 :
                      color4.a > 0.0 ? 4.0 : color3.a > 0.0 ? 3.0 : color2.a > 0.0 ? 2.0 : 1.0;
        // The narrow first band is a halo of the first stop over the background.
        float x = h * (count - 0.5);
        float width = max(softness, 0.002);
        float4 result = sk_premultiply(background);
        float4 stops[7] = { color1, color2, color3, color4, unpackStop(rgb5), unpackStop(rgb6), unpackStop(rgb7) };
        [unroll]
        for (int i = 0; i < 7; ++i)
        {
            float center = i == 0 ? 0.28 : float(i) - 0.38;
            float w = i == 0 ? width : width * 1.45;
            float weight = smoothstep(center - w, center + w, x);
            if (float(i) < count)
                result = lerp(result, sk_premultiply(stops[i]), weight);
        }
        return result;
    }

    float4 shade(EffectInput input)
    {
        float t = input.time * speed * 0.86;
        float2 extent = input.size / max(1.0, min(input.size.x, input.size.y));
        float2 p = (input.local - 0.5 - float2(offsetX, offsetY)) * extent;
        p = sk_rotate(p, -rotation * (SK_PI / 180.0)) / scale;
        int mode = int(round(shape));
        // Corners follow the edges. Circles and tiles retain their proportions.
        if (mode == 0) p /= extent;
        p += intensity * 0.045 * sin(p.yx * float2(7.5, 6.0) + float2(t, -t));
        float h = mode == 0 ? corners(p, t) : pattern(p, mode, t);

        // Anchor the noise to device pixels so the grain stays fine at any zoom.
        float2 random = hash2(input.px);
        float grain = triangular(random.x);
        float4 color = palette(h + grain * noise * 0.35);
        color.rgb = clamp(color.rgb + triangular(random.y) * noise * color.a * 0.32, 0.0, color.a);
        return color;
    }
};
