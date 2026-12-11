"use strict";

const columns = [
  ["task", "Cas-test"],
  ["harness", "Harness"],
  ["model", "Modèle"],
  ["verdict", "Verdict"],
  ["wall_seconds", "Durée (s)"],
  ["cpu_seconds", "CPU (s)"],
  ["cost_usd", "Coût (USD)"],
  ["turns", "Tours"],
];

function create(tag, text) {
  const element = document.createElement(tag);
  if (text !== undefined) element.textContent = text;
  return element;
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
    for (const [key] of columns) row.append(create("td", run[key] ?? "—"));
    body.append(row);
  }
  table.append(body);
  tableWrapper.append(table);
  section.append(tableWrapper);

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
