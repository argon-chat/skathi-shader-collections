<script setup lang="ts">
import type { Settings } from "./gallery";
import { gaugeTheme } from "./shaders/progress-gauge";
import ColorField from "./ColorField.vue";

const props = defineProps<{ settings: Settings }>();
const switches = [["zones", "Zones"], ["demo", "Demo"]] as const;
const captions = [["unit", "Unit"], ["minLabel", "Min label"], ["maxLabel", "Max label"]] as const;
const limits = [["min", "Min"], ["max", "Max"]] as const;

function commit(event: Event, key: "min" | "max" | "value") {
  const field = event.target;
  if (!(field instanceof HTMLInputElement)) return;
  const v = props.settings.values;
  const n = Math.round(Number(field.value.trim()));
  if (field.value.trim() && Number.isFinite(n)) {
    if (props.settings.gauge && (v[key] !== n || event.type === "keydown")) props.settings.gauge.demo = false;
    if (key === "min") v.min = Math.min(v.max - 1, n);
    if (key === "max") v.max = Math.max(v.min + 1, n);
    v.value = Math.max(v.min, Math.min(v.max, key === "value" ? n : v.value));
  }
  field.value = String(v[key]);
}
</script>

<template>
  <template v-if="settings.gauge">
    <section class="group gauge-controls">
      <div class="group-heading"><h3>Reading</h3></div>
      <div class="control-row">
        <span>Value</span>
        <input v-model.number="settings.values.value" class="slider" type="range" aria-label="Value"
          @input="settings.gauge.demo = false"
          :min="settings.values.min" :max="settings.values.max" step="1"
          :style="{ '--fill': 100 * (settings.values.value - settings.values.min) / (settings.values.max - settings.values.min) + '%' }" />
        <input class="value" aria-label="Current value" type="text" :value="settings.values.value"
          @blur="commit($event, 'value')" @keydown.enter="commit($event, 'value')" />
      </div>
      <div class="range-grid">
        <div v-for="[key, label] in limits" :key="key" class="range-field">
          <span>{{ label }}</span>
          <input class="value" type="text" :aria-label="label" :value="settings.values[key]"
            @blur="commit($event, key)" @keydown.enter="commit($event, key)" />
        </div>
        <div v-for="[key, label] in switches" :key="key" class="range-field">
          <span>{{ label }}</span>
          <button role="switch" :aria-label="label" :aria-checked="settings.gauge[key]"
            :class="{ checked: settings.gauge[key] }" @click="settings.gauge[key] = !settings.gauge[key]"><span></span></button>
        </div>
      </div>
    </section>
    <section class="group">
      <div class="group-heading"><h3>Labels</h3></div>
      <div class="control-row shape-row">
        <span class="control-label">Label</span>
        <input v-model="settings.label" class="logo-input slider-caption" aria-label="Label" maxlength="24" type="text" />
      </div>
      <div v-for="[key, label] in captions" :key="key" class="control-row shape-row">
        <span class="control-label">{{ label }}</span>
        <input v-model="settings.gauge[key]" class="logo-input slider-caption" :aria-label="label" type="text"
          :maxlength="key === 'unit' ? 5 : 12"
          :placeholder="key === 'unit' ? 'None' : String(key === 'minLabel' ? settings.values.min : settings.values.max)" />
      </div>
      <div v-if="!settings.gauge.zones && settings.shape === 'Default'" class="control-row gauge-accent">
        <span class="control-label">Color</span>
        <ColorField :model-value="settings.background || gaugeTheme(settings).ink"
          label="Color" @update:model-value="settings.background = $event" />
      </div>
    </section>
  </template>
</template>

<style>
.gauge-controls .control-row .value { width: 80px; }
.gauge-accent { margin-top: 8px; }
.gauge-accent .color-field { flex: 1; }
</style>
