import { createPlayer, pipelines } from "./gpu-player";
import source from "./pulsar.slang";

type Uniforms = ReturnType<typeof source.structs.Pulsar.writer>;
type Field = keyof typeof source.structs.Pulsar.fields;
type FrameField = "size" | "viewport" | "seconds" | "spin" | "segments";
export type PulsarParameters = Record<Exclude<Field, FrameField> | "rotation", number>;

export const pulsarPlayer = createPlayer<PulsarParameters, Uniforms>(() => source.structs.Pulsar.writer(), device => {
  const { shader, bilinear, fullscreen, quads, post } = pipelines(device, source);
  const environment = fullscreen("environment");
  const pulsar = fullscreen("pulsar");
  const field = quads("filament", "fieldVertex");
  const wisps = quads("filament", "wispVertex");
  const streams = quads("filament", "streamVertex");

  return {
    post,
    bind: (psr, image, glow) => shader.bindGroup("psr", { psr, image, glow, bilinear }),
    prepare({ width, height, uniforms, bind, scene, half }) {
      // Sample the equatorial apex of every closed line exactly.
      const segments = 2 * Math.max(24, Math.min(98, Math.ceil(Math.min(width, height) / 16)));
      uniforms.set("segments", segments);
      const volume = bind(scene);
      const body = bind(half);
      return (draw, params) => {
        if (params.plasma > 0 || params.wind > 0 || params.nebula > 0) draw(half, environment, volume);
        draw(scene, pulsar, body);
        draw(scene, [
          // One meridional slice. Six loops per side, four open lines per quadrant.
          [field, params.field > 0 ? 28 * segments : 0],
          [wisps, params.wind > 0 ? 288 * segments : 0],
          [streams, params.particles > 0 ? 1200 : 0],
        ], body, true);
      };
    },
  };
});
