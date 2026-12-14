import sk;
import sk.tone;

// Use the same material for the track and its shorter, brighter fill.
// Both layers read their backdrop before the label and number are drawn.
[SkEffect("glass-slider")]
[SkBackdrop]
[SkDoc("Frosted slider. Layer 0 is the dark track, 1 the light track, 2 the progress fill.")]
struct GlassSlider : IEffect
{
    [SkLength] [SkBackdropRadius] [SkDefault("14")] [SkRange(0.0, 40.0)] float blur;
    [SkLength] [SkBackdropReach] [SkDefault("14")] [SkRange(0.0, 40.0)] float reach;
    [SkDefault("1.4")] [SkRange(0.0, 3.0)] float saturation;
    [SkColor] [SkDefault("#ffffff")] float4 tint;
    [SkDefault("0.06")] [SkRange(0.0, 1.0)] float opacity;
    [SkDefault("0.14")] [SkRange(0.0, 1.0)] float rim;
    [SkDefault("0.9")] [SkRange(0.0, 2.0)] float glow;
    [SkOptional] [SkDefault("0")] [SkRange(0.0, 2.0)] float layer;
    [SkPointer] float2 pointer;
    [SkPointerTimes] [SkAnimatedFor(0.14)] float3 pointerTimes;

    float4 shade(EffectInput input)
    {
        float4 backdrop = input.backdrop;
        float luma = luminance709(backdrop.rgb);
        backdrop.rgb = clamp(lerp(float3(luma), backdrop.rgb, saturation), 0.0, backdrop.a);
        float edge = 1.0 - smoothstep(0.6, 1.4, -input.sd / input.scale);
        float top = 1.0 - smoothstep(0.0, 0.28, input.local.y);
        bool daylight = layer > 0.5 && layer < 1.5;
        float base = daylight ? saturate(opacity + 0.16 * (0.5 - input.local.y)) : opacity;
        float border = layer > 1.5 ? 0.0 : rim * (daylight ? 1.0 : 0.57);
        float specular = top * saturate(rim * (daylight ? 1.64 : 1.0));
        float shine = lerp(border, 1.0, specular);
        if (glow > 0.0 && edge > 0.0)
        {
            // The pointer can be outside the track. Fade by distance from the
            // nearest edge, keeping the small core and wide halo independent.
            float2 size = input.size / input.scale;
            float gap = length((pointer - saturate(pointer)) * size);
            float proximity = saturate(1.0 - gap / 120.0);
            float d = length((pointer - input.local) * size);
            float core = 0.60 - 0.18 * saturate(d / 18.0)
                       - 0.26 * saturate((d - 18.0) / 16.8) - 0.16 * saturate((d - 34.8) / 14.4);
            float halo = 0.60 - 0.33 * saturate(d / 84.0)
                       - 0.19 * saturate((d - 84.0) / 48.0) - 0.08 * saturate((d - 132.0) / 38.0);
            float light = lerp(halo, 1.0, core) * 0.63 * glow * proximity;
            shine = lerp(shine, 1.0, light * sk_pointer_presence(pointerTimes, input.time, 0.14));
        }
        float alpha = saturate(lerp(base, 1.0, edge * shine)) * tint.a;
        return sk_over(backdrop, sk_premultiply(float4(tint.rgb, alpha)));
    }
};
