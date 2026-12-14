import { createPlayer, pipelines } from "./gpu-player";
import source from "./star.slang";

type Uniforms = ReturnType<typeof source.structs.Star.writer>;
type Field = keyof typeof source.structs.Star.fields;
type FrameField = "size" | "viewport" | "seconds" | "spin" | "segments" | "regionCount" | "eventCount";
export type StarParameters = Record<Exclude<Field, FrameField> | "rotation", number>;
export type StarPlayer = Awaited<ReturnType<typeof starPlayer>>;

export const starPlayer = createPlayer<StarParameters, Uniforms>(() => source.structs.Star.writer(), device => {
  const { shader, bilinear, fullscreen, quads, post } = pipelines(device, source);
  const disc = fullscreen("disc", "discVertex");
  const plasma = quads("prominence", "strandVertex");
  const front = quads("front", "frontVertex");
  const rope = quads("prominence", "ropeVertex");
  const wind = fullscreen("corona");

  return {
    post,
    bind: (sun, image, glow) => shader.bindGroup("sun", { sun, image, glow, bilinear }),
    prepare({ width, height, uniforms, target, bind, scene, half: air }) {
      const segments = Math.min(192, Math.max(40, Math.ceil(Math.min(width, height) / 7)));
      const regionCount = 12;
      const strandsPerRegion = 96; // Twelve strands per fan in strandVertex.
      const plasmaSamples = regionCount * strandsPerRegion * segments;
      const eventCount = 4; // One primary and three secondary sources in launch().
      const ropeSamples = eventCount * 192 * segments; // 96 core, 72 mantle, 24 wake strands per event.
      uniforms.set("segments", segments).set("regionCount", regionCount).set("eventCount", eventCount);
      const strands = target(width, height);
      // Wind writes air.rg, fronts accumulate in air.ba. Bloom reuses air after composition.
      const atmosphere = bind(scene);
      const surface = bind(air, strands);
      return (draw, params) => {
        if (params.corona > 0) draw(air, wind, atmosphere);
        if (params.ejections > 0) draw(air, [[front, eventCount]], atmosphere, params.corona > 0);
        draw(strands, [
          [plasma, params.loops > 0 ? plasmaSamples : 0],
          [rope, params.ejections > 0 ? ropeSamples : 0],
        ], atmosphere);
        draw(scene, disc, surface);
      };
    },
  };
}, 0.042);

