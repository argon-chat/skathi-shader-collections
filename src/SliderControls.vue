<script setup lang="ts">
import { computed } from "vue";
import type { Settings } from "./gallery";
import { sliderRange } from "./components/GlassSlider.vue";
import { sliderProps } from "./shaders/glass-slider";
import Icon from "./Icon.vue";

const props = defineProps<{ settings: Settings }>();
const range = computed(() => sliderRange(sliderProps(props.settings)));
const fields = [["min", "Min"], ["max", "Max"], ["steps", "Steps"]] as const;
const switches = [
  ["stepped", "Stepped"], ["showValue", "Show value"],
  ["disabled", "Disabled"], ["block", "Full width"],
] as const;

function commit(event: Event, key: "min" | "max" | "steps" | "value") {
  const field = event.target;
  if (!(field instanceof HTMLInputElement)) return;
  const v = props.settings.values;
  const raw = field.value.trim().replace(",", ".");
  const n = Number(raw);
  if (raw && Number.isFinite(n)) {
    if (key === "min") v.min = Math.min(v.max, n);
    if (key === "max") v.max = Math.max(v.min, n);
    if (key === "steps") v.steps = Math.max(2, Math.min(40, Math.round(n)));
    if (key === "value") v.value = range.value.normalize(n);
  }
  field.value = key === "value" ? range.value.format(v.value) : String(v[key]);
}
</script>

<template>
  <section class="group slider-controls">
    <div class="group-heading"><h3>Range</h3></div>
    <div class="control-row">
      <span>Value</span>
      <input v-model.number="settings.values.value" class="slider" type="range" aria-label="Value"
        :min="range.min" :max="range.max" :step="settings.stepped && range.step ? range.step : 'any'"
        :disabled="!range.span" :style="{ '--fill': range.percent(settings.values.value) + '%' }" />
      <input class="value" aria-label="Current value" type="text" :value="range.format(settings.values.value)"
        @blur="commit($event, 'value')" @keydown.enter="commit($event, 'value')" />
    </div>
    <div class="range-grid">
      <div v-for="[key, label] in fields" :key="key" class="range-field">
        <span>{{ label }}</span>
        <input class="value" type="text" :aria-label="label" :value="settings.values[key]"
          @blur="commit($event, key)" @keydown.enter="commit($event, key)" />
      </div>
      <div class="range-field">
        <span>Decimals</span>
        <div class="shape-field">
          <select v-model.number="settings.values.decimals" aria-label="Decimals">
            <option :value="-1">Auto</option>
            <option v-for="i in 7" :key="i" :value="i - 1">{{ i - 1 }}</option>
          </select>
          <Icon name="down" />
        </div>
      </div>
      <div v-for="[key, label] in switches" :key="key" class="range-field" :class="key + '-option'">
        <span>{{ label }}</span>
        <button role="switch" :aria-label="label" :aria-checked="settings[key]"
          :class="{ checked: settings[key] }" @click="settings[key] = !settings[key]"><span></span></button>
      </div>
    </div>
  </section>
</template>

<style>
.slider-controls .control-row .value { width: 82px; }
.range-grid {
  display: grid;
  grid-template-columns: minmax(0, 1fr) minmax(0, 1fr);
  column-gap: 22px;
  row-gap: 10px;
  margin-top: 6px;
}
.range-field { display: flex; align-items: center; justify-content: space-between; gap: 6px; min-height: 26px; }
.range-field .value { width: 80px; max-width: 62%; }
.range-field .shape-field { max-width: 80px; min-width: 0; }
.range-field select { height: 27px; padding: 0 7px; font-size: 12px; }
.range-field .shape-field .icon { top: 6px; right: 6px; }
.range-field button {
  width: 34px;
  height: 20px;
  border-radius: 10px;
  background-color: #44444d;
  justify-content: flex-start;
  padding: 3px;
}
.range-field button span { width: 14px; height: 14px; border-radius: 50%; background-color: white; }
.range-field .checked { justify-content: flex-end; background-color: var(--accent); }
.range-field .checked span { background-color: #211535; }
</style>
