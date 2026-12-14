<script setup lang="ts">
import { onMounted, onUnmounted, ref, shallowRef, watchEffect } from "vue";
import type { GpuTimes } from "skathi:gpu";
import type { GPUItem, Settings } from "./gallery";
import { starPlayer } from "./shaders/star-player";
import { pulsarPlayer } from "./shaders/pulsar-player";

const props = defineProps<{ shader: GPUItem; settings: Settings; paused: boolean; interactive: boolean }>();
const emit = defineEmits<{ timing: [times: GpuTimes] }>();
const canvas = shallowRef<HTMLCanvasElement>();
const error = ref("");
const player = shallowRef<{ sync: () => void; destroy: () => void }>();
let disposed = false;
let drag: { id: number; x: number; y: number; phase: number; tilt: number; scale: number } | undefined;

function grab(event: PointerEvent) {
  const view = props.settings.values;
  const el = canvas.value;
  if (!el || !props.interactive || drag || event.button !== 0) return;
  const diameter = props.shader.id === "pulsar" ? 0.6 : view.zoom;
  const scale = 180 / (Math.min(el.clientWidth, el.clientHeight) * diameter);
  drag = { id: event.pointerId, x: event.clientX, y: event.clientY, phase: view.phase, tilt: view.tilt, scale };
  el.setPointerCapture(event.pointerId);
}

function rotate(event: PointerEvent) {
  if (!drag || drag.id !== event.pointerId) return;
  const wrap = (angle: number) => Math.round(angle - 360 * Math.floor((angle + 180) / 360));
  props.settings.values.phase = wrap(drag.phase + (event.clientX - drag.x) * drag.scale);
  props.settings.values.tilt = wrap(drag.tilt + (event.clientY - drag.y) * drag.scale);
}

function release(event: PointerEvent) {
  if (drag?.id === event.pointerId) drag = undefined;
}

function attach<P>(
  renderer: { update: (params: P, speed: number, restart: boolean) => void; destroy: () => void },
  parameters: (settings: Settings) => P,
) {
  let previous: Settings | undefined;
  return {
    sync() {
      const { settings, paused } = props;
      renderer.update(parameters(settings), paused ? 0 : settings.values.speed, settings !== previous);
      previous = settings;
    },
    destroy: renderer.destroy,
  };
}

watchEffect(() => player.value?.sync());
onMounted(async () => {
  if (!canvas.value) return;
  try {
    const report = props.interactive ? (times: GpuTimes) => emit("timing", times) : undefined;
    const shader = props.shader;
    const instance = shader.id === "star"
      ? attach(await starPlayer(canvas.value, report), shader.webgpu)
      : attach(await pulsarPlayer(canvas.value, report), shader.webgpu);
    if (disposed) instance.destroy();
    else player.value = instance;
  } catch (reason) {
    error.value = reason instanceof Error ? reason.message : String(reason);
  }
});
onUnmounted(() => {
  disposed = true;
  player.value?.destroy();
});
</script>

<template>
  <div class="gpu-view">
    <span v-if="error" class="gpu-error">{{ error }}</span>
    <canvas v-else ref="canvas" :aria-label="shader.id === 'star' ? 'Stellar photosphere' : 'Pulsar magnetosphere'"
      @pointerdown="grab" @pointermove="rotate" @pointerup="release" @pointercancel="release" />
  </div>
</template>

<style>
.gpu-view { position: relative; overflow: hidden; background: #020307; }
.gpu-view canvas { position: absolute; inset: 0; width: 100%; height: 100%; border-radius: inherit; }
.preview.gpu-view canvas { cursor: grab; }
.preview.gpu-view canvas:active { cursor: grabbing; }
.gpu-error { display: flex; padding: 18px; font-size: 13px; color: #febfa6; }
</style>
