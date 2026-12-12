"use strict";

const columns = [
  ["task", "Test case"],
  ["harness", "Harness"],
  ["model", "Model"],
  ["execution", "Execution"],
  ["verdict", "Grader verdict"],
  ["wall_seconds", "Agent (s)"],
  ["grader_wall_seconds", "Grader (s)"],
  ["cpu_seconds", "CPU (s)"],
  ["cost_usd", "Reported cost (USD)"],
  ["turns", "Agent steps"],
];

function create(tag, text) {
  const element = document.createElement(tag);
  if (text !== undefined) element.textContent = text;
  return element;
}

const number = new Intl.NumberFormat("en-US", { maximumFractionDigits: 6 });

function display(value) {
  if (typeof value === "number") return number.format(value);
  return value ?? "—";
}

function checkpointTable(run) {
  const wrapper = create("div");
  wrapper.className = "table-wrap";
  wrapper.tabIndex = 0;
  wrapper.setAttribute("role", "region");
  wrapper.setAttribute("aria-label", "Evaluated checkpoints");
  const table = create("table");
  const head = table.createTHead().insertRow();
  const extra = [];
  if (run.proof_progress) extra.push(["proved", "Proved"], ["best_proved", "Best observed"],
    ["obligations", "Total"], ["verification_seconds", "Check time (s)"], ["peak_rss_kib", "Peak RSS (KiB)"]);
  if (run.trajectory.some(p => Number.isFinite(p.logged_requests))) {
    extra.push(["logged_requests", "Logged requests"], ["logged_cost_usd", "Logged cost (USD)"]);
  }
  for (const label of ["Wall time (s)", "Cumulative CPU time (s)", "Qualification", run.metric_label || "Score", ...extra.map(column => column[1])]) {
    const cell = create("th", label);
    cell.scope = "col";
    head.append(cell);
  }
  const body = table.createTBody();
  for (const point of run.trajectory) {
    const row = body.insertRow();
    const verdict = point.qualified ? "Valid" : "Invalid";
    for (const value of [point.wall_seconds, point.cpu_seconds, verdict, point.qualified ? point.quality : null, ...extra.map(([key]) => point[key])]) {
      row.append(create("td", display(value)));
    }
  }
  wrapper.append(table);
  return wrapper;
}

function renderTrajectory(run) {
  const proof = run.proof_progress;
  const valid = run.trajectory.filter(point => proof ? Number.isFinite(point.proved)
    : point.qualified && Number.isFinite(point.quality));
  const details = create("details");
  details.className = "run-trajectory";
  details.append(create("summary", `${run.task} · ${run.harness} · ${run.model}`));
  const checkpoints = checkpointTable(run);
  if (proof) details.append(create("p", "Final verified prefix " + display(proof.final.proved) +
    " / " + display(proof.final.obligations) + " · " + proof.regressions + " observed drops."));
  if (!valid.length) {
    details.append(checkpoints);
    return details;
  }
  const options = create("label", "Horizontal axis ");
  const axis = create("select");
  for (const [value, title] of [["wall_seconds", "Wall time (s)"], ["cpu_seconds", "Cumulative CPU time (s)"]]) {
    const option = create("option", title);
    option.value = value;
    axis.append(option);
  }
  if (valid.length && valid.every(p => Number.isFinite(p.logged_cost_usd))) {
    const cost = create("option", "Logged inference cost (USD)");
    cost.value = "logged_cost_usd";
    axis.append(cost);
  }
  options.append(axis);
  details.append(options);
  const caption = create("figcaption",
    proof ? "Verified prefix at each measured checkpoint and best count so far. Partial proofs do not pass." :
    `${valid.length} of ${run.trajectory.length} checkpoints passed. Validated points and best result so far.`);
  const figure = create("figure");
  const actual = create("canvas");
  const best = create("canvas");
  actual.className = best.className = "task-plot";
  figure.append(actual, best, caption);
  details.append(figure, checkpoints);
  const axisTitle = proof ? "Verified obligations" : run.metric_label || "Score";
  const refresh = () => {
    const key = axis.value;
    const points = valid.filter((point) => Number.isFinite(point[key]))
      .map((point) => [point[key], proof ? point.proved : point.quality]);
    const compare = run.metric_direction === "min" ? Math.min : Math.max;
    let extremum = points[0]?.[1];
    const record = points.map(([t, quality]) => [t, extremum = compare(extremum, quality)]);
    for (const [plot, rows, label] of [[actual, points, axisTitle], [best, record, `Best so far · ${axisTitle}`]]) {
      plot.dataset.points = rows.map((row) => row.join(",")).join(";");
      plot.dataset.x = axis.selectedOptions[0].textContent;
      plot.dataset.y = label;
      plot.dataset.step = String(Boolean(proof) || plot === best);
      plot.textContent = "";
      plot.removeAttribute("aria-label");
      plot.removeAttribute("aria-description");
      attachTaskPlot(plot);
    }
  };
  axis.addEventListener("change", refresh);
  refresh();
  return details;
}

function runTelemetry(run) {
  const values = [
    ["Provider", run.provider],
    ["Input tokens", run.input_tokens],
    ["Cached tokens", run.cached_tokens],
    ["Output tokens", run.output_tokens],
    ["Model requests", run.model_requests],
    ["Tool calls", run.tool_calls],
    ["First validated checkpoint (wall s)", run.first_qualified_wall_seconds],
    ["First validated checkpoint (CPU s)", run.first_qualified_cpu_seconds],
  ].filter(([, value]) => value != null);
  if (!values.length) return null;
  const details = create("details");
  details.className = "run-trajectory";
  details.append(create("summary", `Telemetry · ${run.task} · ${run.harness} · ${run.model} #${run.repeat}`));
  const measurements = create("dl");
  for (const [label, value] of values) {
    measurements.append(create("dt", label), create("dd", display(value)));
  }
  details.append(measurements);
  return details;
}

const comparisonColors = ["#075853", "#9d4418", "#304ca3", "#8c416c", "#405a19", "#6a4934"];

function renderComparison(runs) {
  const block = create("details");
  block.className = "run-trajectory trajectory-comparison";
  const first = runs[0];
  const { vm, budget, eda_threads: threads } = first.comparison;
  block.append(create("summary", first.task + " · Compare " + runs.length + " trajectories"));
  const conditions = [
    vm.vcpus + " vCPUs", vm.ram_mib + " MiB RAM", threads + " EDA threads",
    vm.acceleration + "/" + vm.cpu_model, "agent limit " + display(budget.agent_seconds) + " s",
    "CPU limit " + (budget.cpu_seconds == null ? "none" : display(budget.cpu_seconds) + " s"),
    "checkpoint interval " + display(budget.checkpoint_seconds) + " s",
  ];
  block.append(create("p", conditions.join(" · ")));

  const options = create("label", "Horizontal axis ");
  const axis = create("select");
  for (const [key, title] of [["wall_seconds", "Wall time (s)"], ["cpu_seconds", "Cumulative CPU time (s)"]]) {
    const option = create("option", title);
    option.value = key;
    axis.append(option);
  }
  if (Number.isFinite(budget.cpu_seconds)) axis.value = "cpu_seconds";
  options.append(axis);
  block.append(options);

  const figure = create("figure");
  const legend = create("ul");
  legend.className = "comparison-legend";
  const canvas = create("canvas");
  canvas.className = "task-plot";
  canvas.dataset.step = "true";
  canvas.dataset.y = "Best validated · " + (first.metric_label || "Score");
  canvas.setAttribute("role", "img");
  const caption = create("figcaption");
  caption.setAttribute("role", "status");
  figure.append(legend, canvas, caption);
  block.append(figure);

  const refresh = () => {
    legend.replaceChildren();
    const key = axis.value;
    const sampled = runs.map((run) => run.trajectory
      .filter((point) => Number.isFinite(point[key]) && point[key] >= 0)
      .sort((a, b) => a[key] - b[key]));
    const shared = Math.min(...sampled.map((points) => points.at(-1)?.[key] ?? 0));
    const series = [];
    const reference = runs.every((run) => run.metric_reference === first.metric_reference)
      ? first.metric_reference : null;
    runs.forEach((run, index) => {
      const compare = run.metric_direction === "min" ? Math.min : Math.max;
      const withinBudget = sampled[index].filter((point) => point[key] <= shared);
      let best;
      const points = [];
      let invalid = 0;
      for (const point of withinBudget) {
        if (!point.qualified) invalid++;
        if (point.qualified && Number.isFinite(point.quality)) {
          best = best === undefined ? point.quality : compare(best, point.quality);
          points.push([point[key], best]);
        }
      }
      const color = comparisonColors[index % comparisonColors.length];
      const dash = index < comparisonColors.length ? [] : [2 + 2 * Math.floor(index / comparisonColors.length), 4];
      const model = [run.model, [run.harness, run.harness_version].filter(Boolean).join(" "), "run " + run.repeat];
      const detail = points.length ? "best " + display(best) : "no validated score";
      const item = create("li", [...model, detail, invalid + " invalid"].join(" · "));
      if (points.length) {
        item.style.setProperty("--series-color", color);
        if (dash.length) item.className = "dashed-series";
        series.push({ points, color, dash, extend: true });
      }
      legend.append(item);
    });

    canvas.hidden = shared <= 0 || !series.length;
    const referenceLabel = Number.isFinite(reference) ? " Dashed reference: " + display(reference) + "." : "";
    caption.textContent = shared > 0
      ? "Common observed budget: " + display(shared) + " s." + referenceLabel + " Full checkpoint tables are available below."
      : "No shared checkpoint interval on this axis.";
    if (!canvas.hidden) {
      canvas.dataset.x = axis.selectedOptions[0].textContent;
      canvas.setAttribute("aria-label", canvas.dataset.y + " versus " + canvas.dataset.x + ", through " + display(shared) + " seconds");
      observePlot(canvas, series, { budget: shared, reference });
    }
  };
  axis.addEventListener("change", refresh);
  refresh();
  return block;
}

function appendComparisons(section, runs) {
  const groups = new Map();
  for (const run of runs) {
    if (!run.comparison?.id || !run.trajectory?.length) continue;
    const key = JSON.stringify([run.task, run.comparison.id, run.metric_key, run.metric_label, run.metric_direction]);
    if (!groups.has(key)) groups.set(key, []);
    groups.get(key).push(run);
  }
  for (const group of groups.values()) {
    if (group.length > 1) section.append(renderComparison(group));
  }
}

function coverageTable(runs) {
  const box = create("div");
  box.className = "table-wrap";
  box.tabIndex = 0;
  const table = create("table");
  const head = table.createTHead().insertRow();
  for (const title of ["Difficulty", "Passed", "Median agent time", "Tool calls", "Inference cost"]) {
    const cell = create("th", title);
    cell.scope = "col";
    head.append(cell);
  }
  const body = table.createTBody();
  for (const level of ["very-easy", "easy", "medium"]) {
    const group = runs.filter(r => r.difficulty === level);
    if (!group.length) continue;
    const durations = group.map(r => r.wall_seconds).filter(Number.isFinite).sort((a,b) => a-b);
    const mid = Math.floor(durations.length / 2);
    const median = durations.length % 2 ? durations[mid] : (durations[mid-1]+durations[mid])/2;
    const row = body.insertRow();
    const label = create("th", level[0].toUpperCase()+level.slice(1).replace("-", " "));
    label.scope = "row";
    row.append(label);
    const cost = group.every(r => r.cost_source && r.cost_coverage === r.provider_requests)
      ? "$" + group.reduce((v,r) => v+r.cost_usd, 0).toFixed(5) : "Partial";
    for (const value of [group.filter(r => r.verdict === "Valid").length + " / " + group.length,
      Number.isFinite(median) ? median.toFixed(1) + " s" : "—",
      display(group.reduce((v,r) => v+r.tool_calls, 0)), cost]) row.append(create("td", value));
  }
  box.append(table);
  return box;
}

function renderPilot(section, {runs, finding, kind}) {
  const full = kind === "inkling-through-medium-v1";
  const total = key => runs.reduce((n, r) => n + r[key], 0);
  const passed = runs.filter(r => r.verdict === "Valid").length;
  const complete = runs.every(r => r.cost_source && r.cost_coverage === r.provider_requests);
  section.append(create("p", full
    ? "One attempt on each of 32 cases · Codex 0.177.1 · 2 vCPUs and 4 GiB per guest · 30 s sampling plus explicit submissions. Eight cases use private grading variants. The other 24 use the repository graders. All grading runs outside the agent VM. The earlier pilot is separate."
    : "One attempt per case · very easy through medium · private grading variants · 2 vCPUs and 4 GiB per guest. This pilot measures individual attempts. It cannot establish repeatability or rank models."));
  const metrics = create("dl");
  metrics.className = "pilot-stats";
  for (const [label, value] of [
    ["Final passes", passed + " / " + runs.length],
    ["Agent time", (total("wall_seconds") / 60).toFixed(1) + " min"],
    ["Tool calls", total("tool_calls")],
    ["Inference cost", complete ? "$" + total("cost_usd").toFixed(5) : "Partial"]
  ]) {
    const pair = create("div");
    pair.append(create("dt", label), create("dd", value));
    metrics.append(pair);
  }
  section.append(metrics);
  if (full) section.append(coverageTable(runs));
  section.append(create("p", "Each square represents one graded snapshot in capture order. Green squares passed and striped squares failed. Spacing shows order only. Open a row for timestamps and usage."));
  for (const run of runs) {
    const details = create("details");
    details.className = "pilot-case";
    const summary = create("summary");
    const path = "tasks/" + encodeURIComponent(run.task) + ".html";
    const entry = document.querySelector('a[href="' + path + '"]');
    const title = create("strong", entry?.textContent || run.task);
    title.append(create("small", entry?.closest("article")?.dataset.difficulty?.replace("-", " ")));
    const strip = create("span");
    strip.className = "pilot-strip";
    strip.setAttribute("aria-label", run.valid_checkpoints + " of " + run.checkpoint_count + " snapshots passed");
    strip.setAttribute("role", "img");
    for (const point of run.trajectory) {
      const square = create("i");
      square.title = point.wall_seconds + " s · " + (point.qualified ? "Pass" : "Fail");
      if (point.qualified) square.className = "passed";
      strip.append(square);
    }
    if (!run.trajectory.length) strip.textContent = "No sample";
    summary.append(title, strip, create("span", Number.isFinite(run.wall_seconds) ? run.wall_seconds.toFixed(1) + " s" : "—"),
      create("span", run.cost_source ? "$" + run.cost_usd.toFixed(5) : "—"),
      create("b", run.verdict === "Valid" ? "Pass" : run.verdict === "Grader failed" ? "Fail" : run.verdict));
    const link = create("a", "Read the case ↗");
    link.href = path;
    details.append(summary, link);
    if (run.finding) details.append(create("p", run.finding));
    details.append(
      create("p", [run.execution, run.native_turns + " Codex turn(s)", run.turns + " agent steps",
        run.tool_calls + " tool calls", run.cost_coverage + "/" + run.provider_requests + " generation receipts",
        display(run.input_tokens) + " input tokens (" + display(run.cached_tokens) + " cached)",
        display(run.output_tokens) + " output tokens", display(run.cpu_seconds) + " QEMU CPU s",
        display(run.wall_seconds_including_export) + " s including setup and export",
        display(run.grader_wall_seconds) + " s final grading",
        run.valid_checkpoints + "/" + run.checkpoint_count + " snapshots passed",
        run.observed_regressions + " observed regressions"].join(" · ")));
    if (run.trajectory.length) {
      if (run.proof_progress || run.metric_key) details.append(renderTrajectory(run));
      else details.append(checkpointTable(run));
    }
    section.append(details);
  }
  section.append(create("p", "Agent seconds measure Codex execution. Snapshot clocks start before Harbor setup and record elapsed time and guest CPU usage. Explicit submissions and periodic captures can coincide. A first pass marks detection, not the exact edit time. Costs cover recorded OpenRouter generations only."));
  if (finding) section.append(create("p", finding));
  const data = create("a", "Download measurements (JSON) ↓");
  data.href = "results.json";
  data.download = "results.json";
  section.append(data);
  if (full) {
    const csv = create("a", "Download 32 runs (CSV) ↓");
    csv.href = "inkling-through-medium.csv";
    csv.download = "inkling-through-medium.csv";
    section.append(" · ", csv);
  }
  return section;
}

function renderCampaign(campaign) {
  const section = create("section");
  section.className = "campaign";
  section.append(create("h3", campaign.name));
  if (["inkling-pilot-v1", "inkling-through-medium-v1"].includes(campaign.kind)) return renderPilot(section, campaign);

  const tableWrapper = create("div");
  tableWrapper.className = "table-wrap";
  tableWrapper.tabIndex = 0;
  tableWrapper.setAttribute("role", "region");
  tableWrapper.setAttribute("aria-label", campaign.name);

  const table = create("table");
  const header = create("tr");
  for (const [, title] of columns) {
    const cell = create("th", title);
    cell.scope = "col";
    header.append(cell);
  }
  const head = create("thead");
  head.append(header);
  table.append(head);

  const body = create("tbody");
  for (const run of campaign.runs) {
    const row = create("tr");
    for (const [key] of columns) {
      const value = key === "harness" && run.harness_version
        ? `${run.harness} ${run.harness_version}`
        : run[key];
      row.append(create("td", display(value)));
    }
    body.append(row);
  }
  table.append(body);
  tableWrapper.append(table);
  section.append(tableWrapper);
  appendComparisons(section, campaign.runs);
  for (const run of campaign.runs) {
    const details = runTelemetry(run);
    if (details) section.append(details);
  }
  for (const run of campaign.runs) {
    if (Number.isFinite(run.helper_route_attempts)) {
      const completedTime = run.helper_route_wall_seconds;
      const duration = Number.isFinite(completedTime) ? ` · ${display(completedTime)} s recorded` : "";
      section.append(create("p", `${run.task} · ${run.harness} · ${run.model} #${run.repeat} · ${run.helper_route_attempts} routing attempts via the supplied helper · ${run.helper_route_attempts_without_end} without an end event${duration}`));
    }
  }
  for (const run of campaign.runs) {
    if (!Array.isArray(run.trajectory) || !run.trajectory.length) continue;
    section.append(renderTrajectory(run));
  }

  if (campaign.source) {
    const source = new URL(campaign.source, window.location.href);
    if (source.protocol === "https:" || source.origin === window.location.origin) {
      const link = create("a", "Campaign data ↗");
      link.href = source.href;
      section.append(link);
    }
  }
  return section;
}

async function loadResults() {
  const status = document.getElementById("results-status");
  const campaignsContainer = document.getElementById("campaigns");
  try {
    const response = await fetch("results.json");
    if (!response.ok) throw new Error(`HTTP ${response.status}`);
    const { campaigns } = await response.json();
    if (!Array.isArray(campaigns)) throw new Error("Invalid campaign catalogue");
    const published = campaigns
      .filter((campaign) => Array.isArray(campaign.runs) && campaign.runs.length > 0)
      .map(renderCampaign);
    if (published.length) {
      campaignsContainer.replaceChildren(...published);
      status.hidden = true;
    }
  } catch {
    status.textContent = "Campaign data is temporarily unavailable.";
  }
}

loadResults();
