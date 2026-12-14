import sk;
import sk.math;
import sk.noise;

// Original 4x6 alphabet. Each hexadecimal digit encodes one row, top to bottom.
static const uint GLYPHS[36] = {
    0x699f99u, 0xe9e99eu, 0x698896u, 0xe9999eu, 0xf8e88fu, 0xf8e888u,
    0x698b96u, 0x99f999u, 0xe4444eu, 0x311196u, 0x9aca99u, 0x88888fu,
    0x9ff999u, 0x9dbb99u, 0x699996u, 0xe99e88u, 0x6999b7u, 0xe99ea9u,
    0x78861eu, 0xf44444u, 0x999996u, 0x999966u, 0x999ff9u, 0x996699u,
    0x996444u, 0xf1248fu, 0x699996u, 0x262227u, 0x69124fu, 0xe1611eu,
    0x99f111u, 0xf8e11eu, 0x68e996u, 0xf12244u, 0x696996u, 0x699716u
};

float ink(uint mask, int2 cell)
{
    int bit = 23 - cell.x - cell.y * 4;
    return all(cell >= 0) && all(cell < int2(4, 6)) ? float((mask >> uint(clamp(bit, 0, 23))) & 1u) : 0.0;
}

float glyph(uint mask, float2 p)
{
    float2 pos = p * 13.0 + float2(1.5, 2.5);
    int2 cell = int2(floor(pos));
    float2 f = smoothstep(0.12, 0.88, frac(pos));
    float a = lerp(ink(mask, cell), ink(mask, cell + int2(1, 0)), f.x);
    float b = lerp(ink(mask, cell + int2(0, 1)), ink(mask, cell + int2(1, 1)), f.x);
    return lerp(a, b, f.y);
}

float3 rgb24(float rgb)
{
    uint bits = uint(rgb);
    return float3(bits >> 16, (bits >> 8) & 255u, bits & 255u) / 255.0;
}

[SkEffect("neon-glyphs")]
[SkDoc("A field of luminous characters. Modes 0..3: letters, digits, mixed, binary.")]
struct NeonGlyphs : IEffect
{
    [SkColor] [SkDefault("#ffffff")] float4 color1;
    [SkColor] [SkDefault("#ffdcff")] float4 color2;
    [SkColor] [SkDefault("#dcfdff")] float4 color3;
    [SkRange(0.0, 16777215.0)] [SkDefault("16754431")] float rgb4;
    [SkRange(0.0, 16777215.0)] [SkDefault("11992063")] float rgb5;
    [SkRange(0.0, 3.0)] [SkDefault("0")] float characters;
    [SkAnimated] [SkRange(0.0, 2.0)] [SkDefault("0.15")] float speed;
    [SkRange(-65.0, 65.0)] [SkDefault("25")] float tilt;
    [SkRange(-65.0, 65.0)] [SkDefault("0")] float turn;
    [SkRange(-180.0, 180.0)] [SkDefault("0")] float rotation;
    [SkRange(20.0, 110.0)] [SkDefault("60")] float perspective;
    [SkRange(1.0, 20.0)] [SkDefault("12")] float depth;
    [SkRange(0.0, 2.0)] [SkDefault("0.5")] float sway;
    [SkRange(6.0, 56.0)] [SkDefault("16")] float cellSize;
    [SkRange(0.0, 1.0)] [SkDefault("0.1")] float density;
    [SkRange(0.0, 1.0)] [SkDefault("0.25")] float trails;
    [SkRange(0.0, 2.0)] [SkDefault("0.75")] float glow;
    [SkRange(0.0, 1.0)] [SkDefault("0.5")] float flicker;
    [SkRange(0.0, 1.0)] [SkDefault("0.5")] float scramble;
    [SkRange(0.0, 3.0)] [SkDefault("1")] float brightness;
    [SkRange(0.0, 2.0)] [SkDefault("1")] float split;
    [SkRange(0.0, 1.0)] [SkDefault("0.6")] float fade;
    [SkQuality] float quality;

    float4 shade(EffectInput input)
    {
        float2 uv = input.local * 2.0 - 1.0;
        float t = input.time * speed;
        float travel = t * 3.0;
        float2 p = sk_rotate(input.centered(), -rotation * (SK_PI / 180.0));
        float lens = 1.73205 * tan(perspective * (SK_PI / 360.0));
        float2 slope = sin(float2(turn, tilt) * (SK_PI / 180.0));
        float2 ray = p * lens / max(0.48, 1.0 + dot(p, slope) * 0.27);
        ray *= 1.0 + 0.17 * dot(uv, uv);
        float height = min(input.size.x, input.size.y) / input.scale;
        float cells = height / (2.0 * max(5.5, cellSize * clamp(height / 510.0, 0.28, 1.0)));
        float2 drift = float2(sin(t * 1.6), cos(t * 1.1)) * sway;
        float edge = max(abs(uv.x), abs(uv.y));
        float vignette = 1.0 - smoothstep(1.0 - fade * 0.65, 1.025, edge);
        float fringe = smoothstep(0.56, 0.98, edge) * split;
        int planes = int(min(round(depth), quality > 1.5 ? 4.0 : quality > 0.5 ? 8.0 : 20.0));
        int mode = int(round(characters));
        float3 rgb = 0.0;

        for (int i = 0; i < planes; ++i)
        {
            // The plane id stays fixed while approaching the camera. Only
            // the fully faded near plane is recycled at the far end.
            float id = float(i) + floor(travel);
            float z = (float(i) + 1.0 - frac(travel)) / float(planes);
            float2 grid = ray * cells * (0.48 + 1.07 * z) + drift + id * float2(3.21, 2.53);
            float3 seed = float3(floor(grid), id);
            float3 rnd = hash3(seed);
            if (rnd.x >= density) continue;

            float2 local = frac(grid) - 0.5 + (rnd.yz - 0.5) * 0.21;
            float3 style = hash3(seed + 47.0);
            float tick = floor(t * scramble * 9.0 + style.z);
            float pick = hash(seed + float3(0.0, 0.0, tick + 151.0));
            int index = mode == 0 ? int(pick * 26.0) : mode == 1 ? 26 + int(pick * 10.0) :
                        mode == 2 ? int(pick * 36.0) : 26 + int(pick * 2.0);
            uint mask = GLYPHS[index];
            float2 offset = uv * (0.006 + 0.125 * fringe);
            float3 letter = float3(glyph(mask, local - offset), glyph(mask, local), glyph(mask, local + offset));
            float3 color = style.x < 0.2 ? color1.rgb : style.x < 0.4 ? color2.rgb :
                           style.x < 0.6 ? color3.rgb : style.x < 0.8 ? rgb24(rgb4) : rgb24(rgb5);
            float spark = pow(style.y, 22.0);
            float lum = (1.0 - flicker * 0.52 * (1.0 + sin(43.0 * t + rnd.y * SK_TAU)));
            lum *= smoothstep(0.0, 0.22, z) * (1.0 - smoothstep(0.66, 1.0, z));
            float2 smear = local - uv * dot(uv, local) * (0.37 * trails);
            float d = dot(smear, smear);
            float light = glow * (exp(-d * 16.0) * (0.84 + spark * 5.5) + exp(-d * 74.0) * 0.85);
            float3 halo = color * color * color * float3(0.88, 0.93, 1.0);
            rgb += lum * (letter * color * 1.6 + light * halo * saturate(1.0 - 0.88 * fringe));
        }
        rgb = saturate(rgb * brightness) * vignette;
        return float4(rgb, max(rgb.r, max(rgb.g, rgb.b)));
    }
};
