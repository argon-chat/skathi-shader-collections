import sk;
import sk.math;
import sk.light;
import sk.sdf;

float silhouette(float2 p, float shape)
{
    if (shape > 1.5) return length(p) - 0.9;
    float a = safeAtan2(p.y, p.x);
    if (shape > 0.5) return length(p) - 0.805 - 0.16 * cos(5.0 * a + SK_PI * 0.5);
    return length(p) - 0.873 - 0.082 * cos(9.0 * a);
}

[SkEffect("sticker-peel")]
[SkDoc("A die-cut sticker with a curling edge. Shapes: flower, star, disc. Drag the center and release.")]
struct StickerPeel : IEffect
{
    [SkColor] [SkDefault("#ffcf28")] float4 face;
    [SkColor] [SkDefault("#231833")] float4 ink;
    [SkColor] [SkDefault("#fffdf8")] float4 paper;
    [SkRange(0.0, 2.0)] [SkDefault("0")] float shape;
    [SkAnimated] [SkRange(0.0, 4.0)] [SkDefault("1")] float speed;
    [SkRange(0.3, 0.95)] [SkDefault("0.74")] float scale;
    [SkRange(-90.0, 90.0)] [SkDefault("-12")] float rotation;
    [SkRange(0.0, 1.0)] [SkDefault("0.3")] float peel;
    [SkRange(0.0, 1.0)] [SkDefault("0.65")] float gloss;
    [SkRange(0.0, 1.0)] [SkDefault("0.07")] float foil;
    [SkRange(0.0, 1.0)] [SkDefault("0.68")] float shadow;
    [SkRange(0.0, 1.0)] [SkDefault("0.64")] float swing;
    [SkPointer] float2 pointer;
    [SkDefault("0 0")] float2 anchor;
    [SkDefault("0 0")] float2 velocity;
    [SkAnimatedFor(1.7)] [SkDefault("-10")] float released;

    float4 shade(EffectInput input)
    {
        float2 extent = input.size / max(1.0, min(input.size.x, input.size.y));
        float2 mouse = (pointer * 2.0 - 1.0) * extent;
        float t = input.time * speed;
        bool held = released == -1.0;
        // A damped spring with initial position and velocity from pointerup.
        float dt = clamp(input.time - released, 0.0, 1.7);
        float falloff = exp(-4.9 * dt);
        float2 travel = anchor * cos(dt * 8.0) + (velocity + 4.9 * anchor) * (sin(dt * 8.0) / 8.0);
        float2 offset = held ? mouse - anchor : travel * falloff;
        offset = clamp(offset, -extent + 0.3, extent - 0.3);
        float turn = rotation * SK_PI / 180.0 + swing * (0.13 * sin(t * 1.35) + offset.x * 0.45);
        float2 p = sk_rotate(input.centered() - offset, -turn) / scale;
        float2 cursor = sk_rotate(mouse - offset, -turn) / scale;
        float hover = held ? 0.0 : smoothstep(0.28, 0.77, length(cursor)) * (1.0 - smoothstep(1.0, 1.45, length(cursor)));
        float2 idle = float2(0.73 + 0.16 * sin(t), -0.78);
        float2 axis = lerp(idle, cursor, hover);
        axis /= max(0.001, length(axis));
        float fold = 1.0 - peel * (0.9 + 0.2 * sin(1.7 * t)) - hover * 0.36;
        float along = dot(p, axis) - fold;
        float2 reflected = p - axis * (2.0 * along);
        float front = max(silhouette(p, shape), along);
        float back = max(silhouette(reflected, shape), along);
        float aa = 2.0 / max(1.0, min(input.size.x, input.size.y) * scale);
        float2 shadowPoint = p - float2(0.018, 0.058);
        float cast = max(silhouette(shadowPoint, shape), dot(shadowPoint, axis) - fold);
        float4 result = float4(0.0, 0.0, 0.0, shadow * dropShadow(cast, 0.16));

        float3 rgb = face.rgb;
        float2 eye = float2(abs(p.x) - 0.206, (p.y + 0.13) * 0.52);
        float smile = Sdf.arc(-p - float2(0.0, 0.036), 0.35, 1.03, 0.072);
        float print = min(length(eye) - 0.063, smile);
        rgb = lerp(rgb, ink.rgb, 1.0 - smoothstep(-aa, aa, print));
        float3 sheen = 0.5 + 0.5 * cos(6.5 * (p.x + p.y) + t + float3(0, 2.1, 4.2));
        float shine = exp(-pow(abs(p.x + p.y * 0.48 - sin(t * 0.86)), 2.0) * 19.0);
        rgb += (0.3 + shine) * sheen * foil + gloss * shine * 0.31;
        rgb = lerp(rgb, paper.rgb, smoothstep(-0.111, -0.103, front));
        rgb *= 1.0 - shadow * 0.66 * exp(-max(0.0, back) * 17.0);
        result = sk_over(result, sk_premultiply(float4(saturate(rgb), 1.0 - smoothstep(-aa, aa, front))));
        float curl = exp(-abs(along) * 11.0);
        float3 underside = paper.rgb * (0.98 - 0.35 * curl) + gloss * 0.14 * sin(along * 24.0);
        return sk_over(result, sk_premultiply(float4(saturate(underside), 1.0 - smoothstep(-aa, aa, back))));
    }
};
