import type { Shader, Slider } from "../gallery";

type Control = Slider & { initial: number };
type Variant = {
  name: string;
  colors: string[];
  shape?: string;
  background?: string;
  text?: string;
  values?: Record<string, number>;
};

export function slider(key: string, label: string, initial: number, min: number, max: number, step = 0.01): Control {
  return { key, label, initial, min, max, step };
}

// Each group lists fields in Slang declaration order. The first stops are
// CSS colors, followed by any RGB24 stops that share the 32-float budget.
export function defineEffect(config: {
  id: string;
  name: string;
  shapeLabel: string;
  shapes: string[];
  cssColors: number;
  interaction?: Shader["interaction"];
  reference?: string;
  groups: { name: string; sliders: Control[] }[];
  variants: Variant[];
}): Shader {
  const { id, name, shapes, shapeLabel, cssColors, interaction, groups, variants } = config;
  const maxColors = variants[0].colors.length;
  const fields = groups.flatMap(group => group.sliders);
  const defaults = Object.fromEntries(fields.map(field => [field.key, field.initial]));
  return {
    id, name, shapes, shapeLabel, groups, maxColors, interaction,
    reference: config.reference ?? `https://reactbits.dev/backgrounds/${id}`,
    presets: variants.map(variant => ({
      name: variant.name,
      settings: {
        colors: variant.colors,
        text: variant.text,
        background: variant.background ?? "#2d2836",
        shape: variant.shape ?? shapes[0],
        values: { ...defaults, ...variant.values },
      },
    })),
    shading({ colors, shape, values, text, background }, paused, gesture) {
      const args: (number | string)[] = [];
      for (let i = 0; i < maxColors; i++) {
        const hex = colors[Math.min(i, colors.length - 1)];
        args.push(i < cssColors ? hex : parseInt(hex.slice(1), 16));
      }
      if (text !== undefined) args.push(background);
      args.push(shapes.indexOf(shape));
      for (const { key } of fields) args.push(paused && key === "speed" ? 0 : values[key]);
      if (interaction === "wave") args.push(gesture?.x ?? 0.5, gesture?.y ?? 0.5, gesture?.time ?? -10);
      if (interaction === "drag") {
        args.push(gesture?.x ?? 0, gesture?.y ?? 0, gesture?.vx ?? 0, gesture?.vy ?? 0, gesture?.time ?? -10);
      }
      return `${id}(${args.join(", ")})`;
    },
  };
}
