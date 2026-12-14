import { GpuTimer, loadShader, type GpuTimes, type ShaderDescriptor, type StructWriter } from "skathi:gpu";

const hdr = "rgba16float";
let sharedDevice: Promise<GPUDevice> | undefined;

async function requestDevice() {
  const adapter = await navigator.gpu?.requestAdapter({ powerPreference: "high-performance" });
  if (!adapter) throw new Error("Skathi could not find a GPU adapter");
  return adapter.requestDevice({
    requiredFeatures: adapter.features.has("timestamp-query") ? ["timestamp-query"] : [],
  });
}

function getDevice() {
  if (!sharedDevice) {
    const pending = requestDevice();
    sharedDevice = pending;
    const reset = () => { if (sharedDevice === pending) sharedDevice = undefined; };
    pending.then(device => device.lost.then(reset), reset);
  }
  return sharedDevice;
}

type Stage<D extends ShaderDescriptor, S extends "vertex" | "fragment"> = {
  [K in keyof D["entryPoints"]]: D["entryPoints"][K]["stage"] extends S ? K : never
}[keyof D["entryPoints"]] & string;

// Both scenes use the same fullscreen HDR bloom chain and canvas transform.
export function pipelines<D extends ShaderDescriptor>(device: GPUDevice, source: D) {
  const format = navigator.gpu.getPreferredCanvasFormat();
  const shader = loadShader(device, source);
  const bilinear = device.createSampler({ minFilter: "linear", magFilter: "linear" });
  const add: GPUBlendComponent = { operation: "add", srcFactor: "one", dstFactor: "one" };

  function make(fragment: string, vertex = "screen", instanced = false) {
    const target: GPUColorTargetState = { format: fragment === "display" ? format : hdr };
    if (instanced || fragment === "spread") target.blend = { color: add, alpha: add };
    return device.createRenderPipeline({
      label: fragment, layout: shader.pipelineLayout,
      vertex: { module: shader.module, entryPoint: vertex },
      fragment: { module: shader.module, entryPoint: fragment, targets: [target] },
      primitive: { topology: instanced ? "triangle-strip" : "triangle-list" },
    });
  }

  return {
    shader, bilinear,
    fullscreen: (frag: Stage<D, "fragment">, vert?: Stage<D, "vertex">) => make(frag, vert),
    quads: (frag: Stage<D, "fragment">, vert: Stage<D, "vertex">) => make(frag, vert, true),
    post: {
      extract: make("highlights"), reduce: make("reduceLight"),
      spread: make("spread"), display: make("display"),
    },
  };
}

type Bind = (image: GPUTextureView, glow?: GPUTextureView) => GPUBindGroup;
type Frame<U> = {
  width: number;
  height: number;
  uniforms: U;
  target: (w: number, h: number) => GPUTextureView;
  bind: Bind;
  scene: GPUTextureView;
  half: GPUTextureView;
};
type Batch = [pipeline: GPURenderPipeline, instances: number];
type Draw = (view: GPUTextureView, layer: GPURenderPipeline | Batch[], group: GPUBindGroup, accumulate?: boolean) => void;
type SettingsGPU = Record<string, number> & { rotation: number; bloom: number };
type Scene<P, U> = {
  post: ReturnType<typeof pipelines>["post"];
  bind: (uniforms: U, image: GPUTextureView, glow: GPUTextureView) => GPUBindGroup;
  prepare: (frame: Frame<U>) => (draw: Draw, parameters: P) => void;
};

function targets<P extends SettingsGPU, U extends StructWriter>(
  device: GPUDevice, gpu: Scene<P, U>, uniforms: U, width: number, height: number,
) {
  // Four samples per output pixel on smaller canvases. Cap the extra work
  // for larger windows and retain native resolution above that budget.
  const scale = Math.max(1, Math.min(2, Math.sqrt(2_400_000 / (width * height))));
  uniforms.set("viewport", [width, height]);
  width = Math.round(width * scale);
  height = Math.round(height * scale);
  uniforms.set("size", [width, height]);
  const textures: GPUTexture[] = [];
  function target(w: number, h: number) {
    const texture = device.createTexture({
      size: [w, h], format: hdr,
      usage: GPUTextureUsage.RENDER_ATTACHMENT | GPUTextureUsage.TEXTURE_BINDING,
    });
    textures.push(texture);
    return texture.createView();
  }
  const bind: Bind = (image, glow = image) => gpu.bind(uniforms, image, glow);
  const scene = target(width, height);
  const full = { width, height };
  const levels: { view: GPUTextureView; down: GPUBindGroup; up: GPUBindGroup }[] = [];
  let previous = scene;
  do {
    width = Math.max(1, Math.floor(width / 2));
    height = Math.max(1, Math.floor(height / 2));
    const level = target(width, height);
    levels.push({ view: level, down: bind(previous), up: bind(level) });
    previous = level;
  } while (Math.min(width, height) >= 16 && levels.length < 7);

  const renderScene = gpu.prepare({ ...full, uniforms, target, bind, scene, half: levels[0].view });
  const displayGroup = bind(scene, levels[0].view);
  return {
    render(output: GPUTextureView, params: P, timer?: GpuTimer) {
      const bloom = params.bloom > 0;
      const encoder = device.createCommandEncoder();
      const draw: Draw = (view, layer, group, accumulate = false) => {
        const first = Array.isArray(layer) ? layer.find(([, count]) => count > 0)?.[0] : layer;
        if (!first) return;
        const pass = encoder.beginRenderPass({
          ...timer?.pass(first.label),
          colorAttachments: [{ view, loadOp: accumulate ? "load" : "clear", storeOp: "store" }],
        });
        pass.setBindGroup(0, group);
        if (Array.isArray(layer)) {
          for (const [pipeline, count] of layer) {
            if (!count) continue;
            pass.setPipeline(pipeline);
            pass.draw(4, count);
          }
        } else {
          pass.setPipeline(layer);
          pass.draw(3);
        }
        pass.end();
      };
      renderScene(draw, params);
      for (let i = 0; bloom && i < levels.length; i++) {
        const level = levels[i];
        draw(level.view, i ? gpu.post.reduce : gpu.post.extract, level.down);
      }
      for (let i = levels.length - 1; bloom && i > 0; i--) {
        draw(levels[i-1].view, gpu.post.spread, levels[i].up, true);
      }
      draw(output, gpu.post.display, displayGroup);
      timer?.resolve(encoder);
      device.queue.submit([encoder.finish()]);
    },
    destroy() {
      for (const texture of textures) texture.destroy();
    },
  };
}

export function createPlayer<P extends SettingsGPU, U extends StructWriter>(
  writer: () => U, compile: (device: GPUDevice) => Scene<P, U>, spinScale = 1,
) {
  // The device is shared across the gallery, pipelines across instances of this shader.
  const compiled = new WeakMap<GPUDevice, Scene<P, U>>();
  return async (canvas: HTMLCanvasElement, report?: (times: GpuTimes) => void) => {
    const device = await getDevice();
    const gpu = compiled.get(device) ?? compile(device);
    compiled.set(device, gpu);
    const format = navigator.gpu.getPreferredCanvasFormat();
    const context = canvas.getContext("webgpu");
    if (!context) throw new Error("Skathi GPU canvas unavailable");
    const uniforms = writer();
    const timer = report && device.features.has("timestamp-query") ? new GpuTimer(device, { passes: 20 }) : undefined;
    let surfaces: ReturnType<typeof targets<P, U>> | undefined;
    let parameters: P | undefined;
    let raf = 0, last = 0, speed = 0, elapsed = 0, spin = 0, nextSample = 0;
    let visible = true, destroyed = false;

    const paint = (now: number) => {
      raf = 0;
      if (!visible || !surfaces || !parameters || destroyed) return;
      // Integrate speed so a rate change never jumps to a different longitude.
      const dt = last ? speed * Math.min((now - last) / 1000, 0.1) : 0;
      elapsed += dt;
      spin += dt * parameters.rotation * spinScale;
      last = speed ? now : 0;
      uniforms.set("seconds", elapsed).set("spin", spin).upload(device);
      const sample = now >= nextSample ? timer : undefined;
      surfaces.render(context.getCurrentTexture().createView(), parameters, sample);
      if (sample) {
        nextSample = now + 1000;
        void sample.collect().then(times => { if (times && !destroyed) report?.(times); });
      }
      if (speed) wake();
    };

    function wake() {
      if (!raf && visible && !destroyed) raf = requestAnimationFrame(paint);
    }

    const resize = new ResizeObserver(([entry]) => {
      const { width, height } = entry.contentRect;
      if (!width || !height || destroyed) return;
      const scale = Math.min(devicePixelRatio, 3840 / Math.max(width, height));
      const w = Math.max(1, Math.round(width * scale));
      const h = Math.max(1, Math.round(height * scale));
      if (surfaces && canvas.width === w && canvas.height === h) return;
      surfaces?.destroy();
      canvas.width = w;
      canvas.height = h;
      context.configure({ device, format, alphaMode: "opaque" });
      surfaces = targets(device, gpu, uniforms, w, h);
      wake();
    });
    const visibility = new IntersectionObserver(([entry]) => {
      visible = entry.isIntersecting;
      last = 0;
      if (visible) wake();
      else { cancelAnimationFrame(raf); raf = 0; }
    });
    resize.observe(canvas);
    visibility.observe(canvas);
    return {
      update(values: P, rate: number, restart = false) {
        if (restart) elapsed = spin = last = nextSample = 0;
        parameters = values;
        const { rotation, ...fields } = values;
        uniforms.setAll(fields);
        speed = rate;
        wake();
      },
      destroy() {
        destroyed = true;
        cancelAnimationFrame(raf);
        visibility.disconnect();
        resize.disconnect();
        timer?.destroy();
        surfaces?.destroy();
        uniforms.gpuBuffer(device).destroy();
        context.unconfigure();
      },
    };
  };
}
