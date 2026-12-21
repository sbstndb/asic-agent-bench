"use strict";
const workload = document.querySelector("#workload");
let latencyIndex = 2;
const buttons = document.querySelectorAll(".switch button");
function select(index) {
  buttons.forEach((b, i) => b.setAttribute("aria-pressed", String(i === index)));
  latencyIndex = index;
  const [,,before,after,requests,edited] = evidence.cpu.find(
    ([w,l]) => w === workload.selectedIndex && l === Number(buttons[index].textContent));
  const format = n => n.toLocaleString("en-US");
  const delta = (a,b) => (b>a?"+":"")+((b/a-1)*100).toFixed(1)+"%";
  const line = (label,a,b,warn) => `
    <div class="row"><span>${label}</span><strong>${delta(a,b)}</strong></div>
    <div class="row"><span>Original · ${format(a)}</span><span>Variant · ${format(b)}</span></div>
    <div class="track"><i style="width:${100*a/Math.max(a,b)}%"></i></div>
    <div class="track"><i class="${warn?'warn':''}" style="width:${100*b/Math.max(a,b)}%"></i></div>`;
  document.querySelector("#ibex-data").innerHTML =
    line("Execution cycles",before,after,false)+line("Bus requests",requests,edited,edited>requests*1.1)+
    "<p>"+(edited>requests*1.1 ? "Traffic exceeds the proposed 10% limit." : before===after ? "Traffic and cycle count are unchanged." : "Traffic stays within the proposed 10% limit.")+"</p>";
}
buttons.forEach((b,i) => b.addEventListener("click", () => select(i)));
workload.addEventListener("change", () => select(latencyIndex));
select(2);

function table(id, headers, values) {
  const tbl = document.createElement("table");
  const header = tbl.createTHead().insertRow();
  const body = tbl.createTBody();
  for (const label of headers) {
    const cell = document.createElement("th");
    cell.scope = "col";
    cell.textContent = label;
    header.append(cell);
  }
  for (const row of values) {
    const tr = body.insertRow();
    row.forEach(value => {tr.insertCell().textContent = value;});
  }
  document.getElementById(id).append(tbl);
}
const {baseline, three_requests:variant} = evidence.physical;
table("floor", ["Metric","Original","Variant"], [
  ["Synthesis (µm²)",baseline.synthesis_um2.toFixed(2),variant.synthesis_um2.toFixed(2)],
  ["Floorplan (µm²)",baseline.floorplan_um2.toFixed(2),variant.floorplan_um2.toFixed(2)],
  ["Setup (ps)",baseline.setup_ps.toFixed(2),variant.setup_ps.toFixed(2)],
  ["Hold (ps)",baseline.hold_ps.toFixed(2),variant.hold_ps.toFixed(2)]
]);
table("mixed", ["Pattern","Cycles","Read p99","Write p99"], ["Fixed","Moving"].map((name,i) => {
  const [r,w] = [0,1].map(k => evidence.mixed.find(t => t.moving===i && t.write===k));
  return [name,r.cycles,r.p99,w.p99];
}));
table("dma", ["Stalls","Cycles","Blocked"],evidence.dma.map(d =>
  [["None","Completion","Completion + return"][d.profile],d.cycles,d.blocked]));

document.querySelector("#tiles").innerHTML = [1,2,4,8,16,64].map(m =>
  `<div class="row"><span>Batch ${m}</span><strong>${Math.min(m,16)*6.25}%</strong></div>
    <div class="tiles" aria-hidden="true">${Array.from({length:16},(_,i) =>
      i<m ? "<i></i>" : '<i class="off"></i>').join("")}</div>`).join("");

const gem = evidence.gemmini;
document.querySelector("#plan-digest").textContent = gem.plan_sha256;
function profileTable(id, profiles, names, count, label) {
  table(id, ["Profile", label, "Cycles", "P99"], names.map((name, i) => {
    const row = profiles["1-" + i];
    return [name, row[count], row.cycles, row.p99];
  }));
}
profileTable("assembly", gem.dma, ["Aligned","Shifted","Offset","Accumulator","Mixed"], "bytes", "Bytes");
profileTable("banks", gem.bank, ["Initialize","Separate","Conflict","Stride 17","Mixed","Readback"], "operations", "Ops");
table("batches", ["Batch","4×4","16×16"], Array.from({length:9}, (_,i) => [
  [1,2,4,8,16,32,64,"3 · ragged","Mixed 1–16"][i], gem.batch["4-"+i].cycles, gem.batch["16-"+i].cycles
]));
function physicalBlocks(id, blocks) {
  table(id, ["Block","Area","Setup","Hold"], Object.entries(blocks).map(([key,row]) =>
    [key==="dma" ? "DMA" : "4×4", row.area.toFixed(2), row.setup.toFixed(2), row.hold.toFixed(2)]));
}
physicalBlocks("gfloors", gem.floor);
if (gem.routed) {
  physicalBlocks("grouted", gem.routed);
  document.getElementById("gchecks").textContent = Object.entries(gem.routed).map(([key,row]) =>
    (key==="dma" ? "DMA" : "4×4") + " · " + row.violations + " routing violations").join(" / ");
}

for (const panel of document.querySelectorAll("[data-brief]")) {
  for (const paragraph of evidence.briefs[panel.dataset.brief].split("\n\n")) {
    const heading = paragraph.startsWith("## ");
    const element = document.createElement(heading ? "h4" : "p");
    element.textContent = heading ? paragraph.slice(3) : paragraph;
    panel.append(element);
  }
}
