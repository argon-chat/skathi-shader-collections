import sk;
import sk.color;
import sk.tone;

[SkEffect("liquid-plus")]
[SkDoc("clear liquid glass with local darkening")]
[SkBackdrop]
struct LiquidPlus : IEffect
{
    [SkLength] [SkBackdropReach] [SkDefault("40")] [SkRange(0.0, 96.0)]
    float depth;

    [SkLength] [SkDefault("14")] [SkRange(1.0, 128.0)]
    float bevel;

    [SkDefault("0.08")] [SkRange(0.0, 0.5)]
    float dispersion;

    [SkLength] [SkDefault("3")] [SkRange(0.0, 16.0)]
    float edgeBlur;

    [SkDefault("0.6")] [SkRange(0.0, 2.0)]
    float specular;

    [SkLength] [SkDefault("1.25")] [SkRange(0.0, 16.0)]
    float blur;

    [SkDefault("0.5")] [SkRange(0.0, 1.0)]
    float localDark;

    [SkLength] [SkBackdropRadius] [SkDefault("24")] [SkRange(1.0, 96.0)]
    float localRadius;

    [SkDefault("1.25")] [SkRange(0.0, 3.0)]
    float saturation;

    [SkDefault("0.25")] [SkRange(0.0, 1.0)]
    float rimDark;

    [SkDefault("0")] [SkRange(0.0, 1.0)]
    float smoke;

    [SkDefault("0")] [SkRange(0.0, 1.0)]
    float spread;

    // 0 multiply (liquid-plus), 1 OKLab lightness, 2 neutral smoke, 3 OKLab lightness with yellows
    // turned toward gold.
    [SkDefault("0")] [SkRange(0.0, 3.0)]
    float mode;

    [SkDefault("0")] [SkRange(0.0, 1.0)]
    float wide;

    [SkDefault("0")] [SkRange(0.0, 1.0)]
    float levelMax;

    [SkDefault("0")] [SkRange(0.0, 1.0)]
    float edgeAware;

    [SkLength] [SkDefault("-100000")] [SkRange(-100000.0, 100000.0)]
    float contentLeft;

    [SkLength] [SkDefault("-100000")] [SkRange(-100000.0, 100000.0)]
    float contentTop;

    [SkLength] [SkDefault("100000")] [SkRange(-100000.0, 100000.0)]
    float contentRight;

    [SkLength] [SkDefault("100000")] [SkRange(-100000.0, 100000.0)]
    float contentBottom;

    [SkDefault("2")] [SkRange(0.0, 2.0)]
    float isolate;

    [SkQuality] float quality;

    float4 bd(EffectInput input, float2 px)
    {
        float2 m = 3.0 / sk_viewport_size;
        return input.rawBackdropAt(clamp(input.pxToUv(px), m, 1.0 - m));
    }

    float4 soft(EffectInput input, float2 px)
    {
        float2 m = 3.0 / sk_viewport_size;
        return input.backdropAt(clamp(input.pxToUv(px), m, 1.0 - m));
    }

    // Brightness around a pixel to the darkening's strength: liquid-plus's curve, or eased and wider
    // when `wide`.
    float curve(float v)
    {
        float b = lerp(smoothstep(0.35, 0.95, v), smoothstep(0.2, 1.0, v), wide);
        return lerp(b, b * b * (3.0 - 2.0 * b), wide);
    }

    // Luminance of a premultiplied backdrop sample.
    float lum(float4 c)
    {
        return luminance709(c.rgb / max(c.a, 1e-4));
    }

    float3 toOklab(float3 srgb)
    {
        float3 c = Srgb.decode(srgb);
        float l = 0.4122214708 * c.r + 0.5363325363 * c.g + 0.0514459929 * c.b;
        float m = 0.2119034982 * c.r + 0.6806995451 * c.g + 0.1073969566 * c.b;
        float s = 0.0883024619 * c.r + 0.2817188376 * c.g + 0.6299787005 * c.b;
        l = pow(max(l, 0.0), 1.0 / 3.0);
        m = pow(max(m, 0.0), 1.0 / 3.0);
        s = pow(max(s, 0.0), 1.0 / 3.0);
        return float3(0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
                      1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
                      0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s);
    }

    float3 fromOklab(float3 lab)
    {
        float l = lab.x + 0.3963377774 * lab.y + 0.2158037573 * lab.z;
        float m = lab.x - 0.1055613458 * lab.y - 0.0638541728 * lab.z;
        float s = lab.x - 0.0894841775 * lab.y - 1.2914855480 * lab.z;
        l = l * l * l;
        m = m * m * m;
        s = s * s * s;
        float3 c = float3(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
                          -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
                          -0.0041960863 * l - 0.7034186147 * m + 1.7076926071 * s);
        return saturate(Srgb.encode(c));
    }

    float2 stayOut(float2 p, float2 q, float margin)
    {
        if (p.y > contentBottom) q.y = max(q.y, contentBottom + margin);
        if (p.y < contentTop) q.y = min(q.y, contentTop - margin);
        if (p.x > contentRight) q.x = max(q.x, contentRight + margin);
        if (p.x < contentLeft) q.x = min(q.x, contentLeft - margin);
        return q;
    }

    float4 shade(EffectInput input)
    {
        float2 gradient = float2(ddx(input.sd), ddy(input.sd));
        float2 normal = gradient / max(length(gradient), 1e-4);

        float edge = 1.0 - saturate(-input.sd / max(bevel, 1.0));
        float e = min(edge, 0.97);
        float bend = saturate((e / sqrt(1.0 - e * e)) / 2.0);
        float2 shift = -normal * depth * bend;
        float r = max(blur, edgeBlur * edge);
        float2 at = stayOut(input.px, input.px + shift, r + 1.0);

        float4 c0 = bd(input, at);

        float r0 = localRadius * (1.0 + wide);
        float s0 = lum(soft(input, input.px));
        float4 sAxis = float4(lum(soft(input, input.px + float2(r0, 0.0))),
                              lum(soft(input, input.px - float2(r0, 0.0))),
                              lum(soft(input, input.px + float2(0.0, r0))),
                              lum(soft(input, input.px - float2(0.0, r0))));
        float around = s0 * 0.4 + dot(sAxis, float4(0.15));
        float sMax = max(max(sAxis.x, sAxis.y), max(sAxis.z, sAxis.w));
        float sMin = min(min(sAxis.x, sAxis.y), min(sAxis.z, sAxis.w));
        if (wide > 0.0)
        {
            float4 sDiag = float4(lum(soft(input, input.px + float2(r0, r0) * 0.7071)),
                                  lum(soft(input, input.px + float2(-r0, r0) * 0.7071)),
                                  lum(soft(input, input.px + float2(r0, -r0) * 0.7071)),
                                  lum(soft(input, input.px + float2(-r0, -r0) * 0.7071)));
            around = lerp(around, around * 0.6 + dot(sDiag, float4(0.1)), wide);
            sMax = max(sMax, max(max(sDiag.x, sDiag.y), max(sDiag.z, sDiag.w)));
            sMin = min(sMin, min(min(sDiag.x, sDiag.y), min(sDiag.z, sDiag.w)));
        }
        float isolated = 0.0;
        float lf = 0.0;
        float ringTop = 0.0;
        float peak = 0.0;
        if (edgeAware > 0.0)
        {
            float lc = lum(c0);
            float sum = lc;
            float wsum = 1.0;
            float nearMax = 0.0;
            float farMax = 0.0;
            int fieldStep = quality < 0.5 ? 1 : (quality < 1.5 ? 2 : 4);
            [loop] for (int k = 0; k < 16; k += fieldStep)
            {
                float t = k * 0.392699 + 0.19635;
                bool far = (k / fieldStep) % 2 == 0;
                float rr = far ? r0 : r0 * 0.5;
                float v = lum(bd(input, at + float2(cos(t), sin(t)) * rr));
                float d = (v - lc) / 0.12;
                float wt = exp(-d * d) * float(fieldStep);
                sum += v * wt;
                wsum += wt;
                if (far) farMax = max(farMax, v); else nearMax = max(nearMax, v);
            }
            around = lerp(around, sum / wsum, edgeAware);
            if (isolate > 0.5)
            {
                lf = lc * 0.2;
                lf += lum(bd(input, at + float2(5.0, 0.0))) * 0.2;
                lf += lum(bd(input, at - float2(5.0, 0.0))) * 0.2;
                lf += lum(bd(input, at + float2(0.0, 5.0))) * 0.2;
                lf += lum(bd(input, at - float2(0.0, 5.0))) * 0.2;
                if (isolate < 1.5)
                {
                    isolated = smoothstep(0.05, 0.15, lf - nearMax) * smoothstep(0.05, 0.15, lf - farMax) * edgeAware;
                    ringTop = max(nearMax, farMax);
                }
                else
                {
                    // 2: the same question put to the blurred picture alone, so that neighbouring pixels
                    // of one feature get one answer. Brighter than the blur r0 away in every direction;
                    // those eight directions alike (`uneven`: a line of text runs on to both sides, a
                    // busy picture differs all round); and smaller than the blur (`filled`: inside a
                    // large bright region the blur under the pixel is as bright as the pixel).
                    float uneven = (sMax - sMin) / max(s0 - sMin, 0.01);
                    float filled = (s0 - sMin) / max(lf - sMin, 1e-3);
                    isolated = smoothstep(0.05, 0.15, lf - sMax) * (1.0 - smoothstep(0.4, 0.8, uneven))
                        * (1.0 - smoothstep(0.35, 0.6, filled)) * edgeAware;
                    ringTop = sMax;
                }
            }
        }
        if (spread > 0.0 || levelMax > 0.0)
        {
            float mean = 0.0;
            float top = 0.0;
            // The 3x3 grid over the bar, or its corners and middle below full.
            int gridStep = quality < 0.5 ? 1 : 2;
            float count = 0.0;
            [loop] for (int q = 0; q < 9; q += gridStep)
            {
                float2 f = float2((q % 3) * 0.35 + 0.15, (q / 3) * 0.35 + 0.15);
                float v = lum(soft(input, f * input.size));
                mean += v;
                top = max(top, v);
                count += 1.0;
            }
            around = lerp(around, mean / count, spread);
            // The bar's level: the darkening eased toward one level from the brightest region, so a
            // large bright area does not darken as a blotch with its own edges. An isolated bright
            // feature may keep its own darkening where that is more (`isolate`).
            float level = lerp(around, top, levelMax);
            peak = max(around, level);
            around = level;
        }
        float bright = curve(around);

        // Inside: liquid-clear.
        float4 c = c0;
        if (r > 0.0)
        {
            float4 ring = c * 0.2;
            // Eight directions at full, four below it, each tap weighing as much more.
            int ringStep = quality < 0.5 ? 1 : 2;
            float w = 0.05 * ringStep;
            [loop] for (int i = 0; i < 8; i += ringStep)
            {
                float t = i * 0.785398 + 0.3927;
                float2 d = float2(cos(t), sin(t));
                ring += bd(input, at + d * r) * w;
                ring += bd(input, at + d * (0.5 * r)) * w;
            }
            c = ring;
        }
        float a = max(c.a, 1e-4);
        float3 rgb = saturate(c.rgb / a);
        if (dispersion > 0.0)
        {
            float4 cr = bd(input, stayOut(input.px, input.px + shift * (1.0 + dispersion), 1.0));
            float4 cb = bd(input, stayOut(input.px, input.px + shift * (1.0 - dispersion), 1.0));
            float a0 = max(c0.a, 1e-4);
            rgb.r += clamp(cr.r / max(cr.a, 1e-4) - c0.r / a0, -0.12, 0.12);
            rgb.b += clamp(cb.b / max(cb.a, 1e-4) - c0.b / a0, -0.12, 0.12);
        }

        float l = luminance709(rgb);
        float colourful = max(rgb.r, max(rgb.g, rgb.b)) - min(rgb.r, min(rgb.g, rgb.b));
        rgb = l + (rgb - l) * lerp(1.0, saturation, smoothstep(0.04, 0.20, colourful));

        float darken = localDark * bright;
        if (isolated > 0.0 && peak > around)
        {
            float own = localDark * curve(peak);
            float cap = (1.0 - ringTop * (1.0 - 0.85 * darken) / max(lf, 1e-3)) / 0.85;
            darken = lerp(darken, max(darken, min(own, cap)), isolated);
        }

        if (mode < 0.5)
        {
            rgb *= 1.0 - darken;
            float sm = smoke * darken;
            float mm = around * (1.0 - darken);
            float l2 = luminance709(rgb);
            float3 vivid = l2 + (rgb - l2) * (1.0 + 0.8 * sm);
            vivid = mm + (vivid - mm) * (1.0 + 0.6 * sm);
            rgb = lerp(rgb, saturate(vivid) * float3(0.97, 0.985, 1.02), saturate(smoke));
        }
        else
        {
            float3 lab = toOklab(saturate(rgb));
            // Lightness down by the darkening (as the multiply's luminance would), chroma kept
            // (mode 1) or eased toward a neutral cool smoke (mode 2).
            float keepL = 1.0 - darken * 0.85;
            lab.x *= keepL;
            if (mode > 2.5)
            {
                // Gold: yellows turn toward a warm gold as they darken (a darkened yellow reads as
                // olive), chroma kept.
                // atan2(0, 0) is undefined (NaN on Apple GPUs, measured); an exact neutral has no hue to turn.
                float ch = length(lab.yz);
                float hue = ch > 1e-6 ? atan2(lab.z, lab.y) : 0.0;
                // Half as wide on the green side: a yellow-green is a green, not a yellow to turn gold.
                // Squared by hand: pow() of a negative base (every hue below 110 deg) is undefined.
                float gw = (hue - 1.92) / (hue > 1.92 ? 0.22 : 0.45);
                float w = exp(-gw * gw);
                // Near the neutral axis chroma falls with lightness (what a multiply in linear light does, so
                // an off-white keeps its saturation and does not turn salmon) and the hue is left alone; a
                // vivid colour keeps its chroma and its gold turn as before.
                float vivid = smoothstep(0.02, 0.10, ch);
                hue -= 0.5 * darken * w * vivid;
                lab.yz = float2(cos(hue), sin(hue)) * ch * lerp(keepL, 1.0 + 0.1 * darken, vivid);
            }
            else if (mode > 1.5)
            {
                lab.yz *= 1.0 - 0.45 * darken;
                lab.yz += float2(-0.004, -0.012) * darken * smoke;
            }
            else
            {
                lab.yz *= 1.0 - 0.1 * darken * smoke;
            }
            rgb = fromOklab(lab);
        }
        rgb *= 1.0 - rimDark * edge * edge;

        float facing = dot(normal, float2(-0.6, -0.8));
        float line = saturate(1.0 - (-input.sd) / (1.5 * input.scale));
        float light = line * (0.30 + 0.70 * saturate(facing) + 0.40 * saturate(-facing));
        float glow = pow(edge, 4.0) * saturate(facing) * 0.18;
        rgb += specular * (light + glow);
        rgb = saturate(rgb);

        return float4(rgb * a, a);
    }
};
