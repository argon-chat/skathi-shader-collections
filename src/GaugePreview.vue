<script setup lang="ts">
import { computed, onMounted, onUnmounted, ref } from "vue";
import type { Settings } from "./gallery";
import { gaugeProps } from "./shaders/progress-gauge";
import ProgressGauge from "./components/ProgressGauge.vue";

const props = defineProps<{
  settings: Settings;
  surface: Record<string, string>;
  paused: boolean;
  thumbnail: boolean;
}>();
const emit = defineEmits<{ zonechange: [detail: { from: string; zone: string }] }>();
const stage = ref<HTMLElement>();
const available = ref(0);
const width = computed(() => Math.min(parseFloat(props.surface.width), available.value));
const dial = computed(() => gaugeProps(props.settings));

let resize: ResizeObserver | undefined;
onMounted(() => {
  if (!stage.value) return;
  resize = new ResizeObserver(([entry]) => {
    const { width, height } = entry.contentRect;
    available.value = Math.floor(Math.min(width * 0.78, height * 0.84));
  });
  resize.observe(stage.value);
});
onUnmounted(() => resize?.disconnect());
</script>

<template>
  <div ref="stage" class="gauge-stage">
    <div class="gauge-card" :style="{
      backgroundColor: surface['background-color'], padding: width * 0.105 + 'px', borderRadius: width * 0.09 + 'px',
    }">
      <ProgressGauge v-bind="dial" class="sample-surface" :thumbnail="thumbnail" :paused="paused"
        :style="{ width: width + 'px' }" @zonechange="emit('zonechange', $event)" />
    </div>
  </div>
</template>

<style>
.gauge-stage {
  position: absolute;
  inset: 0;
  border-radius: inherit;
  background-color: #0606144d;
  display: flex;
  align-items: center;
  justify-content: center;
}
.gauge-card { box-shadow: 0 15px 44px #05031c55; outline: 1px solid #ffffff20; }
</style>
