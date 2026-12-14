import type { Preset, Settings, Shader } from "../gallery";

// Indices are the shape numbers in shaders/grain-gradient.slang.
const shapes = ["Corners", "Wave", "Dots", "Truchet", "Ripple", "Blob", "Sphere"];
const defaults = {
  speed: 1, scale: 1, softness: 0.5, intensity: 0.5, noise: 0.25,
  rotation: 0, offsetX: 0, offsetY: 0,
};

function preset(
  shape: string, colors: string[], background: string, values: Partial<typeof defaults> = {},
): Preset {
  return {
    name: shape === "Corners" ? "Default" : shape,
    settings: { shape, colors, background, values: { ...defaults, ...values } },
  };
}

function shading(settings: Settings, paused: boolean) {
  const { colors, background, shape, values } = settings;
  const { speed, scale, softness, intensity, noise, rotation, offsetX, offsetY } = values;
  // Keep the first four stops editable as CSS colors. Transparent trailing
  // slots and -1 for the three RGB24 slots denote unused colors.
  const extra = (index: number) => colors[index] ? parseInt(colors[index].slice(1), 16) : -1;
  const args = [
    colors[0], colors[1] ?? "#0000", colors[2] ?? "#0000", colors[3] ?? "#0000", background,
    shapes.indexOf(shape), paused ? 0 : speed, scale, softness, intensity, noise,
    rotation, offsetX, offsetY, extra(4), extra(5), extra(6),
  ];
  return `grain-gradient(${args.join(", ")})`;
}

export const grainGradient: Shader = {
  id: "grain-gradient",
  name: "Grain Gradient",
  reference: "https://shaders.paper.design/grain-gradient",
  maxColors: 7,
  shapes,
  shapeLabel: "Shape",
  shading,
  presets: [
    preset("Corners", ["#7300ff", "#eba8ff", "#00bfff", "#2a00ff"], "#000000"),
    preset("Wave", ["#d30c54", "#ff4935", "#ff9955", "#ffefa1"], "#210421",
      { rotation: -12, intensity: 0.8, scale: 1.15 }),
    preset("Dots", ["#004664", "#00ad96", "#50ffca", "#dcff98"], "#001719",
      { softness: 0.65, intensity: 0.1, noise: 0.15 }),
    preset("Truchet", ["#4c1ebb", "#8359ff", "#c5a5ff", "#ffe4ff"], "#120942",
      { softness: 0.7, intensity: 0, rotation: 25, scale: 1.2 }),
    preset("Ripple", ["#a20952", "#ee2466", "#ff81a2", "#fff1c7"], "#230023",
      { intensity: 0.25, noise: 0.18, scale: 0.85 }),
    preset("Blob", ["#f43b05", "#ff8200", "#ffce1f", "#fffad2"], "#2b0400",
      { scale: 1.12, speed: 1.4, softness: 0.75, intensity: 0.7 }),
    preset("Sphere", ["#0f35b5", "#1461ff", "#29deff", "#f0fff9"], "#030925",
      { softness: 0.8, intensity: 0, noise: 0.16, rotation: -130 }),
  ],
  groups: [
    {
      name: "Effect",
      sliders: [
        { key: "speed", label: "Speed", min: 0, max: 10, step: 0.01 },
        { key: "softness", label: "Softness", min: 0, max: 1, step: 0.01 },
        { key: "intensity", label: "Intensity", min: 0, max: 1, step: 0.01 },
        { key: "noise", label: "Noise", min: 0, max: 1, step: 0.01 },
      ],
    },
    {
      name: "Transform",
      sliders: [
        { key: "scale", label: "Scale", min: 0.01, max: 4, step: 0.01 },
        { key: "rotation", label: "Rotation", min: -360, max: 360, step: 1 },
        { key: "offsetX", label: "Offset X", min: -1, max: 1, step: 0.01 },
        { key: "offsetY", label: "Offset Y", min: -1, max: 1, step: 0.01 },
      ],
    },
  ],
};
