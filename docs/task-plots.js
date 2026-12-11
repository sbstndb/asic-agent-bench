"use strict";

const plotNumber = new Intl.NumberFormat("en-US", { maximumSignificantDigits: 4 });
const scientificNumber = new Intl.NumberFormat("en-US", {
  notation: "scientific",
  maximumSignificantDigits: 3,
});

function labelNumber(value) {
  const magnitude = Math.abs(value);
  return magnitude >= 10000 || (magnitude > 0 && magnitude < 0.001)
    ? scientificNumber.format(value)
    : plotNumber.format(value);
}

function readPoints(source = "") {
  const points = [];
  for (const pair of source.split(";")) {
    if (!pair.trim()) continue;
    const coordinates = pair.split(",").map((coordinate) => coordinate.trim());
    if (coordinates.length !== 2 || coordinates.some((coordinate) => !coordinate)) return [];
    const point = coordinates.map(Number);
    if (!point.every(Number.isFinite)) return [];
    points.push(point);
  }
  return points;
}

function scaleFor(values) {
  let min = Math.min(...values);
  let max = Math.max(...values);
  if (min === max) {
    const padding = Math.abs(min) * 0.1 || 1;
    min -= padding;
    max += padding;
  }
  return { min, max, range: max - min };
}

function ticksFor(scale, count) {
  // Start with exact bounds, then choose a whole-number tick step when
  // sampling integral counts such as cycle indices or FIFO occupancy.
  if (Number.isInteger(scale.min) && Number.isInteger(scale.max)) {
    const ticks = [];
    const step = Math.max(1, Math.ceil(scale.range / count));
    for (let index = 0; index * step <= scale.range; index++) {
      ticks.push(scale.min + index * step);
    }
    return ticks;
  }
  return Array.from({ length: count + 1 }, (_, index) =>
    scale.min + (index * scale.range) / count);
}

function drawPlot(canvas, series, options = {}) {
  const points = series.flatMap(({ points }) => points);
  const context = canvas.getContext("2d");
  const width = canvas.clientWidth;
  const height = canvas.clientHeight;
  if (!context || width < 100 || height < 100) return;

  const ratio = window.devicePixelRatio || 1;
  canvas.width = Math.round(width * ratio);
  canvas.height = Math.round(height * ratio);
  context.setTransform(ratio, 0, 0, ratio, 0, 0);
  const colors = getComputedStyle(canvas);
  const ink = colors.getPropertyValue("--ink") || "#131d2b";
  const muted = colors.getPropertyValue("--muted") || "#46596c";
  const line = colors.getPropertyValue("--line") || "#cdd7db";
  const accent = colors.getPropertyValue("--link") || "#075853";

  const x = options.budget == null
    ? scaleFor(points.map(([value]) => value))
    : { min: 0, max: options.budget, range: options.budget };
  const yValues = points.map(([, value]) => value);
  if (Number.isFinite(options.reference)) yValues.push(options.reference);
  const y = scaleFor(yValues);
  const xTicks = ticksFor(x, width > 500 ? 5 : 3);
  const yTicks = ticksFor(y, 4);

  context.font = "12px system-ui, sans-serif";
  const labelWidth = Math.max(...yTicks.map((value) => context.measureText(labelNumber(value)).width));
  const left = Math.ceil(labelWidth + 32);
  const right = width - 25;
  const top = 14;
  const bottom = height - 46;
  if (right <= left) return;

  const atX = (value) => left + ((value - x.min) / x.range) * (right - left);
  const atY = (value) => bottom - ((value - y.min) / y.range) * (bottom - top);

  context.textBaseline = "middle";
  context.fillStyle = muted;
  context.strokeStyle = line;
  context.lineWidth = 1;

  context.beginPath();
  context.textAlign = "right";
  for (const value of yTicks) {
    const row = atY(value);
    context.moveTo(left, row);
    context.lineTo(right, row);
    context.fillText(labelNumber(value), left - 8, row);
  }
  context.textAlign = "center";
  for (const value of xTicks) {
    const column = atX(value);
    context.moveTo(column, top);
    context.lineTo(column, bottom);
    context.fillText(labelNumber(value), column, bottom + 12);
  }
  context.stroke();

  context.strokeStyle = muted;
  context.beginPath();
  context.moveTo(left, top);
  context.lineTo(left, bottom);
  context.lineTo(right, bottom);
  context.stroke();

  context.fillStyle = ink;
  context.font = "600 12px system-ui, sans-serif";
  context.fillText(canvas.dataset.x || "X", (left + right) / 2, height - 13, right - left);
  context.save();
  context.translate(9, (top + bottom) / 2);
  context.rotate(-Math.PI / 2);
  context.fillText(canvas.dataset.y || "Y", 0, 0, bottom - top);
  context.restore();

  if (Number.isFinite(options.reference)) {
    const row = atY(options.reference);
    context.strokeStyle = muted;
    context.setLineDash([6, 4]);
    context.beginPath();
    context.moveTo(left, row);
    context.lineTo(right, row);
    context.stroke();
  }

  for (const trace of series) {
    context.setLineDash(trace.dash || []);
    context.strokeStyle = trace.color || accent;
    context.fillStyle = trace.color || accent;
    context.lineWidth = 2;
    context.lineJoin = "round";
    context.beginPath();
    trace.points.forEach(([px, py], index) => {
      const column = atX(px);
      const row = atY(py);
      if (!index) context.moveTo(column, row);
      else {
        if (canvas.dataset.step === "true") context.lineTo(column, atY(trace.points[index - 1][1]));
        context.lineTo(column, row);
      }
    });
    if (trace.extend) context.lineTo(atX(options.budget), atY(trace.points.at(-1)[1]));
    context.stroke();

    for (const [px, py] of trace.points) {
      context.beginPath();
      context.arc(atX(px), atY(py), 3, 0, Math.PI * 2);
      context.fill();
    }
  }
  context.setLineDash([]);

}

const plotObservers = new WeakMap();

function observePlot(canvas, series, options) {
  plotObservers.get(canvas)?.disconnect();
  const observer = new ResizeObserver(() => drawPlot(canvas, series, options));
  plotObservers.set(canvas, observer);
  observer.observe(canvas);
}

function attachTaskPlot(canvas) {
  const points = readPoints(canvas.dataset.points);
  if (!points.length) return;

  const xLabel = canvas.dataset.x || "X";
  const yLabel = canvas.dataset.y || "Y";
  const samples = points.map(([x, y]) => `(${labelNumber(x)} ; ${labelNumber(y)})`).join(", ");
  canvas.setAttribute("role", "img");
  if (!canvas.hasAttribute("aria-label") && !canvas.hasAttribute("aria-labelledby")) {
    canvas.setAttribute("aria-label", `${yLabel} vs. ${xLabel}`);
  }
  if (!canvas.textContent.trim()) canvas.textContent = samples;
  if (!canvas.hasAttribute("aria-description") && !canvas.hasAttribute("aria-describedby")) {
    canvas.setAttribute("aria-description", `Points listed as ${xLabel}, ${yLabel}: ${samples}`);
  }

  observePlot(canvas, [{ points }]);
}

for (const canvas of document.querySelectorAll("canvas.task-plot")) attachTaskPlot(canvas);
