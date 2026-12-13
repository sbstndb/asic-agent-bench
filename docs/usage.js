"use strict";
window.BenchUsage = (() => {
  // Standard text prices in USD per million tokens, 2026-12-14.
  const rates = {
    "gpt-6-luna": [0.10, 0.01, 0.50],
    "gpt-6.3-astra": [8, 0.40, 40]
  };
  const finite = Number.isFinite;
  const count = n => Number.isSafeInteger(n) && n >= 0;
  const number = n => finite(n) ? n.toLocaleString("en-US", {maximumFractionDigits: 1}) : "—";
  const usd = n => finite(n) ? "$" + n.toFixed(n >= 1 ? 3 : 5) : "—";
  const percent = n => finite(n) ? number(n) + "%" : "—";
  function enrich(r) {
    const {input_tokens:i, cached_tokens:h, output_tokens:o} = r;
    const fresh = count(i) && count(h) && h <= i ? i-h : null;
    const rate = rates[r.model];
    const estimated = !finite(r.cost_usd) && r.provider === "ChatGPT" && !!rate &&
      fresh !== null && count(o) && !r.cache_write_input_tokens;
    const cost = estimated ? (fresh*rate[0] + h*rate[1] + o*rate[2])/1e6 : r.cost_usd;
    return {...r, display_cost:cost, estimated, fresh, hit:fresh !== null && i ? 100*h/i : null};
  }
  function summarize(rows) {
    const sum = key => rows.length && rows.every(r => finite(r[key]))
      ? rows.reduce((acc,r) => acc+r[key],0) : null;
    const tasks = new Map();
    for (const r of rows) tasks.set(r.task,(tasks.get(r.task) || 0)+r.display_cost);
    const total = sum("display_cost"), n = tasks.size;
    const costs = [...tasks.values()].sort((a,b) => a-b);
    const input = sum("input_tokens"), cache = sum("cached_tokens");
    const passes = new Set(rows.filter(r => r.verdict === "Valid").map(r => r.task)).size;
    return {n,total,estimated:rows.some(r => r.estimated),
      mean:total == null ? null : total/n,
      median:total == null ? null : (costs[Math.floor((n-1)/2)]+costs[Math.floor(n/2)])/2,
      perPass:total == null || !passes ? null : total/passes,
      input,cache,fresh:sum("fresh"),output:sum("output_tokens"),
      hit:input && cache != null ? 100*cache/input : null};
  }
  const metrics = {
    mean:["Mean cost / task",usd],median:["Median cost / task",usd],
    perPass:["Spend / passed task",usd],total:["Total cost",usd],
    input:["Input tokens / task",number],fresh:["Uncached input / task",number],
    cache:["Cached input / task",number],hit:["Input cache hit rate",percent],
    output:["Output tokens / task",number]
  };
  const tokens = ["input","fresh","cache","output"];
  function node(tag,text,cls) {
    const el = document.createElement(tag);
    if (text != null) el.textContent = text;
    if (cls) el.className = cls;
    return el;
  }
  function draw(groups,label) {
    const pick = document.getElementById("usage-metric");
    const host = document.getElementById("usage-list");
    if (!pick.length) for (const [k,[name]] of Object.entries(metrics)) pick.add(new Option(name,k));
    const data = [...groups.values()].map(rows => ({name:label(rows[0]),...summarize(rows)}));
    pick.onchange = () => {
      const k = pick.value, fmt = metrics[k][1];
      const value = r => tokens.includes(k) && finite(r[k]) ? r[k]/r.n : r[k];
      data.sort((a,b) => (value(b) ?? -1)-(value(a) ?? -1));
      const max = k === "hit" ? 100 : Math.max(0,...data.map(value).filter(finite)) || 1;
      host.replaceChildren();
      if (!data.length) host.append(node("p","No runs match these filters."));
      for (const r of data) {
        const row = node("div",null,"usage-row");
        const title = node("div",r.name,"usage-name");
        title.append(node("small",r.n+" task"+(r.n===1?"":"s")+" · "+
          (r.estimated ? "API estimate" : r.total == null ? "Cost unavailable" : "Reported cost")));
        const mark = node("div",null,"usage-mark");
        const v = value(r);
        const bar = node("div",null,"usage-bar");
        if (finite(v)) bar.style.setProperty("--fill",100*v/max+"%");
        else bar.hidden = true;
        mark.append(bar,node("strong",fmt(v)));
        const line = node("dl",null,"usage-totals");
        for (const [name,text] of [["Total USD",usd(r.total)],["Input",number(r.input)],
          ["Uncached",number(r.fresh)],["Cache hits",number(r.cache)],
          ["Hit rate",percent(r.hit)],["Output",number(r.output)]]) {
          const pair = node("div");
          pair.append(node("dt",name),node("dd",text));
          line.append(pair);
        }
        row.append(title,mark,line);
        host.append(row);
      }
    };
    pick.onchange();
  }
  return {draw,enrich,summarize,percent};
})();
