"use strict";
const rows = [[1413,1413,1283,1283], [2647,2118,1282,1539], [3920,3134,1283,1539]];
const buttons = document.querySelectorAll(".switch button");
function select(index) {
  buttons.forEach((b, i) => b.setAttribute("aria-pressed", String(i === index)));
  const [before, after, requests, edited] = rows[index];
  const format = n => n.toLocaleString("en-US");
  const delta = (a,b) => (b>a?"+":"")+((b/a-1)*100).toFixed(1)+"%";
  const line = (label,a,b,warn) => `
    <div class="row"><span>${label}</span><strong>${delta(a,b)}</strong></div>
    <div class="row"><span>Original · ${format(a)}</span><span>Variant · ${format(b)}</span></div>
    <div class="track"><i style="width:${100*a/Math.max(a,b)}%"></i></div>
    <div class="track"><i class="${warn?'warn':''}" style="width:${100*b/Math.max(a,b)}%"></i></div>`;
  document.querySelector("#ibex-data").innerHTML =
    line("Execution cycles",before,after,false)+line("Bus requests",requests,edited,edited>requests*1.1)+
    "<p>"+(edited>requests*1.1 ? "Traffic exceeds the proposed 10% limit." : "Traffic and cycle count are unchanged.")+"</p>";
}
buttons.forEach((b,i) => b.addEventListener("click", () => select(i)));
select(2);
document.querySelector("#tiles").innerHTML = [1,2,4,8,16,64].map(m =>
  `<div class="row"><span>Batch ${m}</span><strong>${Math.min(m,16)*6.25}%</strong></div>
    <div class="tiles" aria-hidden="true">${Array.from({length:16},(_,i) =>
      i<m ? "<i></i>" : '<i class="off"></i>').join("")}</div>`).join("");
