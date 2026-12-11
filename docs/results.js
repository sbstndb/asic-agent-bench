"use strict";

const columns = [
  ["task", "Cas-test"],
  ["harness", "Harness"],
  ["model", "Modèle"],
  ["verdict", "Verdict"],
  ["wall_seconds", "Agent (s)"],
  ["grader_wall_seconds", "Grader (s)"],
  ["cpu_seconds", "CPU (s)"],
  ["cost_usd", "Coût (USD)"],
  ["turns", "Étapes agent"],
];

function create(tag, text) {
  const element = document.createElement(tag);
  if (text !== undefined) element.textContent = text;
  return element;
}

const number = new Intl.NumberFormat("fr-FR", { maximumFractionDigits: 6 });

function display(value) {
  if (typeof value === "number") return number.format(value);
  return value ?? "—";
}

function checkpointTable(run) {
  const wrapper = create("div");
  wrapper.className = "table-wrap";
  wrapper.tabIndex = 0;
  wrapper.setAttribute("role", "region");
  wrapper.setAttribute("aria-label", "Checkpoints évalués");
  const table = create("table");
  const head = table.createTHead().insertRow();
  for (const label of ["Temps réel (s)", "CPU cumulé (s)", "Validation", run.metric_label || "Score"]) {
    const cell = create("th", label);
    cell.scope = "col";
    head.append(cell);
  }
  const body = table.createTBody();
  for (const point of run.trajectory) {
    const row = body.insertRow();
    const verdict = point.qualified ? "Validé" : "Invalide";
    for (const value of [point.wall_seconds, point.cpu_seconds, verdict, point.qualified ? point.quality : null]) {
      row.append(create("td", display(value)));
    }
  }
  wrapper.append(table);
  return wrapper;
}

function renderTrajectory(run) {
  const valid = run.trajectory.filter((point) =>
    point.qualified && Number.isFinite(point.quality));
  const details = create("details");
  details.className = "run-trajectory";
  details.append(create("summary", `${run.task} · ${run.harness} · ${run.model}`));
  const checkpoints = checkpointTable(run);
  if (!valid.length) {
    details.append(checkpoints);
    return details;
  }
  const options = create("label", "Axe horizontal ");
  const axis = create("select");
  for (const [value, title] of [["wall_seconds", "Temps réel (s)"], ["cpu_seconds", "CPU cumulé (s)"]]) {
    const option = create("option", title);
    option.value = value;
    axis.append(option);
  }
  options.append(axis);
  details.append(options);
  const caption = create("figcaption",
    `${valid.length} checkpoint(s) valide(s) sur ${run.trajectory.length}. Points validés et meilleur résultat cumulé.`);
  const figure = create("figure");
  const actual = create("canvas");
  const best = create("canvas");
  actual.className = best.className = "task-plot";
  figure.append(actual, best, caption);
  details.append(figure, checkpoints);
  const axisTitle = run.metric_label || "Score";
  const refresh = () => {
    const key = axis.value;
    const points = valid.filter((point) => Number.isFinite(point[key]))
      .map((point) => [point[key], point.quality]);
    const compare = run.metric_direction === "min" ? Math.min : Math.max;
    let extremum = points[0]?.[1];
    const record = points.map(([t, quality]) => [t, extremum = compare(extremum, quality)]);
    for (const [plot, rows, label] of [[actual, points, axisTitle], [best, record, `Meilleur · ${axisTitle}`]]) {
      plot.dataset.points = rows.map((row) => row.join(",")).join(";");
      plot.dataset.x = axis.selectedOptions[0].textContent;
      plot.dataset.y = label;
      plot.dataset.step = String(plot === best);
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

function renderCampaign(campaign) {
  const section = create("section");
  section.className = "campaign";
  section.append(create("h3", campaign.name));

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
    for (const [key] of columns) row.append(create("td", display(run[key])));
    body.append(row);
  }
  table.append(body);
  tableWrapper.append(table);
  section.append(tableWrapper);
  for (const run of campaign.runs) {
    if (!Array.isArray(run.trajectory) || !run.trajectory.length) continue;
    section.append(renderTrajectory(run));
  }

  if (campaign.source) {
    const source = new URL(campaign.source, window.location.href);
    if (source.protocol === "https:" || source.origin === window.location.origin) {
      const link = create("a", "Données de la campagne ↗");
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
    if (!Array.isArray(campaigns)) throw new Error("Catalogue de campagnes invalide");
    const published = campaigns
      .filter((campaign) => Array.isArray(campaign.runs) && campaign.runs.length > 0)
      .map(renderCampaign);
    if (published.length) {
      campaignsContainer.replaceChildren(...published);
      status.hidden = true;
    }
  } catch {
    status.textContent = "Les données de campagne sont temporairement indisponibles.";
  }
}

loadResults();
