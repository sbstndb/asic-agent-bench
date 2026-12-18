"use strict";

(() => {
  const ui = id => document.getElementById("res-" + id);
  const el = (tag, text, cls) => {
    const node = document.createElement(tag);
    if (text != null) node.textContent = text;
    if (cls) node.className = cls;
    return node;
  };
  const button = (text, action, cls) => {
    const b = el("button", text, cls);
    b.type = "button";
    b.onclick = action;
    return b;
  };
  const levels = ["very-easy", "easy", "medium", "hard", "very-hard"];
  const label = s => s[0].toUpperCase() + s.slice(1).replaceAll("-", " ");
  const norm = s => s.toLowerCase().replaceAll("×", "x");
  const seconds = t => !Number.isFinite(t) ? "—" : t < 60 ? t.toFixed(1) + " s"
    : Math.floor(t/60) + "m " + Math.floor(t%60) + "s";
  const price = n => !Number.isFinite(n) ? "—" : "$" + n.toFixed(n >= 1 ? 3 : 5);
  const passed = r => r.verdict === "Valid";
  const verdict = r => passed(r) ? "pass" : r.verdict === "Grader failed" ? "fail" : "other";
  const names = {pass:"Pass", fail:"Fail", other:"Unscored"};
  const modelKey = r => JSON.stringify([r.model, r.harness, r.harness_version]);
  const modelLabel = r => r.model === "openrouter/mistralai/mistral-5-flash" ? "Mistral 5 Flash" :
    r.model === "openrouter/mistralai/mistral-5-nano" ? "Mistral 5 Nano" :
    r.model === "openrouter/deepseek/deepseek-v4.1-flash-1214" ? "DeepSeek V4.1 Flash 1214" :
    r.model === "openrouter/recursive/flint-v1.1:free" ? "Flint 1.1" :
    r.model === "openrouter/qwen/qwen3.6-35b-a3b" ? "Qwen3.6 35B" : r.model === "gpt-6.3-astra" ? "GPT-6.3 Astra · Low" :
    r.model === "openrouter/qwen/qwen3.8-27b" ? "Qwen3.8 27B" :
    r.model === "gpt-6-luna" ? "GPT-6 Luna · High" : r.model === "openrouter/thinkingmachines/inkling-2-mini" ?
    "Inkling 2 Mini" : r.model === "openrouter/qwen/qwen4-35b-a3b" ? "Qwen4 35B" : r.model.replace(/^openrouter\//, "");
  const harness = r => [r.harness, r.harness_version].filter(Boolean).join(" ");
  const by = (items, key) => {
    const groups = new Map();
    for (const item of items) {
      const k = key(item);
      if (!groups.has(k)) groups.set(k, []);
      groups.get(k).push(item);
    }
    return groups;
  };
  const catalogue = new Map();
  for (const entry of document.querySelectorAll(".task-entry")) {
    const link = entry.querySelector("h4 a");
    const id = link.getAttribute("href").split("/").pop().replace(/\.html$/, "");
    catalogue.set(id, {title:link.textContent, href:link.href, level:entry.dataset.difficulty,
      domain:entry.closest(".task-group").querySelector("h3").textContent});
  }
  function metrics(rows) {
    const times = rows.map(r => r.wall_seconds).filter(Number.isFinite).sort((a,b) => a-b);
    const mid = Math.floor(times.length / 2);
    return {
      pass:rows.filter(passed).length,
      estimated:rows.some(r => r.estimated),
      time:times.length % 2 ? times[mid] : (times[mid-1] + times[mid])/2,
      cost:rows.length && rows.every(r => Number.isFinite(r.display_cost))
        ? rows.reduce((v,r) => v+r.display_cost, 0) : null,
    };
  }
  function matching(rows, selection) {
    const conditions = by(rows.filter(r => r.comparison?.id), r => JSON.stringify([r.task,r.comparison.id]));
    return [...conditions.values()].filter(group => by(group, modelKey).size === selection.size).flat();
  }

  function build(campaigns, saved) {
    ui("scope").replaceChildren();
    ui("domain").length = ui("level").length = 1;
    const all = campaigns.flatMap((c,index) => c.runs.map((r,slot) => ({
      ...BenchUsage.enrich(r), slot, campaign:index, info:catalogue.get(r.task) || {title:r.task,level:r.difficulty || "unknown",domain:"Other"}
    })));
    const vmPair = ["luna-pilot-v1", "astra63-low-pilot-v1"];
    const paired = all.filter(r => vmPair.includes(campaigns[r.campaign].kind));
    ui("scope").add(new Option("All current runs", "main"));
    if (new Set(paired.map(modelKey)).size === 2)
      ui("scope").add(new Option("Astra vs Luna · VM", "vm"));
    ui("scope").add(new Option("Standard harness only", "standard"));
    campaigns.forEach((c,i) => ui("scope").add(new Option(c.name,String(i))));
    if (campaigns.every(c => c.kind?.includes("-pilot-"))) ui("scope").value = "0";
    for (const key of levels) ui("level").add(new Option(label(key),key));
    for (const key of [...new Set(all.map(r => r.info.domain))].sort()) ui("domain").add(new Option(key,key));
    const selected = new Set();
    let page = 0, cohort = [], models = new Map(), order = "pass", descending = true;
    const size = 12;
    function changeScope() {
      const scope = ui("scope").value;
      cohort = all.filter(r => scope === "vm" ? vmPair.includes(campaigns[r.campaign].kind)
        : scope === "main" ? campaigns[r.campaign].kind !== "inkling-pilot-v1"
        : scope === "standard" ? !campaigns[r.campaign].kind?.includes("-pilot-") : String(r.campaign) === scope);
      models = by(cohort,modelKey);
      selected.clear();
      [...models.keys()].forEach(key => selected.add(key));
      ui("shared").checked = false;
      ui("match").checked = selected.size > 1 && matching(
        cohort.filter(r => selected.has(modelKey(r))), selected).length > 0;
      ui("model").value = ui("verdict").value = ui("level").value = ui("domain").value = ui("query").value = "";
      const files = [["results.json","All runs · JSON"]];
      const notes = new Set();
      for (const i of new Set(cohort.map(r => r.campaign))) {
        const c = campaigns[i];
        if (c.finding) notes.add(c.finding);
        if (c.kind === "inkling-through-medium-v1") files.push(["inkling-through-medium.csv","Inkling through medium · CSV"]);
        if (c.kind === "mistral5-flash-v1") files.push(["mistral5-flash.csv","Mistral 5 Flash · CSV"]);
        if (c.kind === "deepseek1214-v1") files.push(["deepseek1214.csv","DeepSeek V4.1 Flash 1214 · CSV"]);
        if (c.kind === "mistral5-nano-v1") files.push(["mistral5-nano.csv","Mistral 5 Nano · CSV"]);
        if (c.kind === "flint11-v1") files.push(["flint11.csv","Flint 1.1 · CSV"]);
        if (c.kind === "qwen36-35b-v1") files.push(["qwen36-35b.csv","Qwen3.6 35B · CSV"]);
        if (c.kind === "qwen38-27b-v1") files.push(["qwen38-27b.csv","Qwen3.8 27B · CSV"]);
        if (c.kind === "qwen4-through-medium-v1") files.push(["qwen4-through-medium.csv","Qwen4 through medium · CSV"]);
        if (c.kind === "inkling-hard-v1") files.push(["inkling-hard.csv","Inkling hard · CSV"]);
      }
      ui("notes").replaceChildren(...Array.from(notes, s => el("p",s)));
      ui("downloads").replaceChildren(...files.map(([path,text]) => {
        const a = el("a",text); a.href = path; a.download = path; return a;
      }));
      reset();
    }

    function comparableRows(subset) {
      if (selected.size < 2) return subset;
      if (ui("match").checked) return matching(subset,selected);
      if (ui("shared").checked) return [...by(subset,r=>r.task).values()]
        .filter(group=>by(group,modelKey).size===selected.size).flat();
      return subset;
    }
    function drawModels(rows) {
      const m = ui("models");
      const multiple = models.size > 1;
      ui("model").hidden = !multiple;
      const table = el("table",null,"res-score");
      const head = table.createTHead().insertRow();
      const columns = [["model","Model / harness"],["pass","Final passes"],["time","Median time"],["cost","Total cost"]];
      for (const [k,text] of columns) {
        const h = el("th"); h.scope = "col";
        if (multiple) {
          if (order === k) h.setAttribute("aria-sort",descending ? "descending" : "ascending");
          h.append(button(text + (order === k ? (descending ? " ↓" : " ↑") : ""), () => {
            descending = k === order ? !descending : k === "pass";
            order = k; drawModels(rows);
          }));
        } else h.textContent = text;
        head.append(h);
      }
      const common = selected.size > 1 && (ui("match").checked || ui("shared").checked);
      const filtered = comparableRows(rows.filter(r=>selected.has(modelKey(r))));
      const total = by(common ? filtered : rows,r=>r.task).size;
      const coverage = new Map([...by(rows,modelKey)].map(([k,rs])=>[k,by(rs,r=>r.task).size]));
      const max = by(rows,r=>r.task).size;
      ui("all").onclick=()=>{models.forEach((_,k)=>selected.add(k));reset();};
      const full = [...coverage].filter(([,n])=>n===max);
      ui("full").disabled=!full.length;
      ui("full").onclick=()=>{selected.clear();full.forEach(([k])=>selected.add(k));reset();};
      renderComparison({ui,el,by,modelKey,modelLabel,models,selected,rows:filtered,metrics,passed,verdict,seconds,price,campaigns,levels,label});
      const groups = by(common ? filtered : rows,modelKey);
      const scores = [];
      for (const [key,model] of models) {
        const r = model[0], subset = groups.get(key) || [];
        if (!norm(modelLabel(r)+" "+harness(r)).includes(norm(ui("model").value.trim()))) continue;
        const stats = metrics(subset);
        scores.push({r,key,stats,covered:by(subset,r=>r.task).size,n:subset.length,model:modelLabel(r),pass:stats.pass/subset.length,time:stats.time,cost:stats.cost});
      }
      scores.sort((a,b) => {
        if ((a.covered===total)!==(b.covered===total)) return a.covered===total ? -1 : 1;
        if (order === "model") return a.model.localeCompare(b.model)*(descending ? -1 : 1);
        const x = a[order], y = b[order];
        if (!Number.isFinite(x) || !Number.isFinite(y)) return Number.isFinite(y) - Number.isFinite(x);
        return (x-y)*(descending ? -1 : 1);
      });
      const body = table.createTBody();
      for (const {key,r,stats,n,model,pass,covered} of scores) {
        const tr = body.insertRow();
        const first = el("th"); first.scope = "row";
        const box = el("label");
        if (multiple) {
          const check = el("input"); check.type = "checkbox"; check.checked = selected.has(key);
          check.disabled = check.checked && selected.size === 1;
          check.onchange = () => {
            if (check.checked) selected.add(key); else selected.delete(key);
            reset();
            const next = [...m.querySelectorAll("input")].find(input => input.value === key);
            next?.focus({preventScroll:true});
          };
          check.value = key;
          box.append(check);
        }
        const identity = el("span",model);
        identity.append(el("small",harness(r)+" · "+(r.model.includes("/qwen/")?"Open weights":r.provider==="ChatGPT"?"Proprietary":"API")));
        const count=coverage.get(key)||0;
        identity.append(el("small",count+" / "+max+" tasks"+(count<max?" · Partial":" · Full"),count<max?"partial":"complete"));
        if (covered<total) tr.className="incomplete";
        if (r.provider === "ChatGPT") identity.append(el("small","Subscription · API estimate · offline VM"));
        box.append(identity); first.append(box); tr.append(first);
        const rate = tr.insertCell();
        rate.append(el("strong",n ? stats.pass + " / " + n : "—"));
        if (n) {
          const bar = el("meter"); bar.max = n; bar.value = stats.pass;
          bar.setAttribute("aria-label","Pass rate");
          rate.append(bar, el("span",(pass*100).toFixed(1)+"%"));
        }
        tr.insertCell().textContent = seconds(stats.time);
        tr.insertCell().textContent = ((stats.estimated && Number.isFinite(stats.cost) ? "Est. " : "") + price(stats.cost));
      }
      const wrap = el("div",null,"res-scroll");
      wrap.append(table);
      m.replaceChildren(wrap);
      if (!scores.length) m.append(el("p","No model matches your search."));
      if (multiple) {
        const note = common
          ? "Scores use only selected models and shared tasks. Unselected models show a dash. Coverage is measured before intersection."
          : "Full coverage first, then partial campaigns. Select models for the charts and matrix. Coverage uses tasks with published runs in this scope.";
        const pilot = scores.some(s => s.r.provider === "ChatGPT");
        m.append(el("p",pilot ? "Astra and Luna use the same offline VM tool. Use the Astra vs Luna campaign to compare them directly. " + note : note,"res-note"));
      }
    }

    function drawPhysical(rows) {
      const designs = by(rows.filter(r => Number.isFinite(r.physical_result?.area_um2)),r => r.task);
      const pick = ui("design"), previousDesign = pick.value;
      ui("silicon").hidden = ui("chip").hidden = !designs.size;
      pick.replaceChildren(...Array.from(designs, ([task, runs]) => new Option(runs[0].info.title,task)));
      if (!designs.size) return;
      if (designs.has(previousDesign)) pick.value = previousDesign;
      pick.onchange = () => {
        const runs = designs.get(pick.value).slice().sort((a,b) => a.physical_result.area_um2-b.physical_result.area_um2);
        const max = runs.at(-1).physical_result.area_um2 || 1;
        const route = new URLSearchParams({task:pick.value});
        route.set("a",campaigns[runs[0].campaign].kind);
        if (runs.length > 1) route.set("b",campaigns[runs.at(-1).campaign].kind);
        ui("routes").hidden = ["mesh-4x4","crossbar-4x4","crossbar-8x8"].includes(pick.value);
        ui("routes").href = "routes.html?v=3&"+route;
        const fmt = n => Number.isFinite(n) ? n.toFixed(2) : "—";
        ui("bars").replaceChildren(...runs.map(r => {
          const row = el("div",null,"chip-row"), v = r.physical_result;
          const link = el("a",modelLabel(r));
          link.href = "?" + new URLSearchParams({series:campaigns[r.campaign].kind,case:r.task,attempt:r.slot}) + "#resultats";
          const bar = el("span",fmt(v.area_um2)+" µm²","chip-area");
          bar.style.setProperty("--width",100*v.area_um2/max+"%");
          row.append(link,bar);
          for (const [label,value] of [["Setup",v.setup_ps],["Hold",v.hold_ps],["DRC",v.drc_errors]]) {
            const drc = label === "DRC";
            const stat = el("span",label+" "+(drc ? value ?? "—" : fmt(value)+" ps"));
            if (drc ? value > 0 : value < 0) stat.className = "chip-warning";
            row.append(stat);
          }
          return row;
        }));
      };
      pick.onchange();
    }

    function drawCases(rows) {
      const keys = [...selected];
      const multi = keys.length > 1;
      ui("match-wrap").hidden = !multi;
      const subset = rows.filter(r => selected.has(modelKey(r)));
      const comparable = multi ? matching(subset,selected) : subset;
      const matched = new Set(comparable);
      drawPhysical(comparableRows(subset));
      const tasks = by(comparableRows(subset),r => r.task);
      const pick = document.getElementById("usage-task");
      const common = document.getElementById("usage-common");
      const before = pick.value;
      const available = [...tasks].sort((a,b) => a[1][0].info.title.localeCompare(b[1][0].info.title));
      pick.replaceChildren(new Option("All filtered tasks",""),...available.map(([task,rs]) => new Option(rs[0].info.title,task)));
      if (tasks.has(before)) pick.value = before;
      pick.onchange = common.onchange = () => {
        const chosen = available.filter(([task,rs]) => (!pick.value || pick.value === task) &&
          (!common.checked || by(rs,modelKey).size === selected.size));
        BenchUsage.draw(by(chosen.flatMap(([,rs]) => rs),modelKey),modelLabel);
      };
      pick.onchange();
      const filter = ui("verdict").value;
      const mode = ui("sort").value;
      const cases = [...tasks.values()].filter(group => !filter || (filter === "different"
        ? new Set(group.map(verdict)).size > 1 : group.some(r => verdict(r) === filter)));
      const max = (group,k) => Math.max(-1,...group.map(r => r[k] ?? -1));
      cases.sort((a,b) => {
        const x = a[0].info, y = b[0].info;
        if (mode === "name") return x.title.localeCompare(y.title);
        if (mode === "level") return levels.indexOf(x.level)-levels.indexOf(y.level) || x.title.localeCompare(y.title);
        const k = mode === "cost" ? "display_cost" : "wall_seconds";
        return max(b,k)-max(a,k);
      });
      ui("count").textContent = cases.length + (cases.length === 1 ? " case" : " cases");
      ui("guide").textContent = multi && ui("match").checked && !comparable.length ? "No shared conditions. Select fewer models or turn off matched conditions." : multi
        ? "Select a verdict to see the run history. A dash means no run. Unmatched means the models lack a shared evaluation setup or a run is missing."
        : "Select a case to see its progress over time, CPU use and cost.";
      const matrix = ui("matrix");
      const header = el("div",null,"res-row res-labels");
      header.append(el("span","Test case"));
      if (multi) for (const key of keys) {
        const r = models.get(key)[0];
        const h = el("strong",modelLabel(r)); h.append(el("small",harness(r))); header.append(h);
      } else {
        for (const text of ["Agent time","Cost","Final verdict"]) header.append(el("span",text));
      }
      matrix.classList.toggle("res-multi",multi);
      matrix.classList.toggle("res-stacked",keys.length > 5);
      matrix.style.setProperty("--models",String(keys.length));
      matrix.replaceChildren(header);
      page = Math.min(page, Math.max(0, Math.ceil(cases.length/size)-1));
      if (!cases.length) matrix.append(el("p","No matching cases. Try a broader selection.","res-empty"));
      for (const group of cases.slice(page*size,(page+1)*size)) {
        const {task,info} = group[0];
        const item = el("div",null,"res-case");
        item.dataset.case = task;
        const line = el("div",null,"res-row");
        const content = el("div",null,"res-detail"); content.hidden = true;
        content.id = "res-run-"+group[0].campaign+"-"+encodeURIComponent(task);
        const name = el("span",info.title,"res-name");
        const unpaired = multi && group.some(r => !matched.has(r));
        name.append(el("small",label(info.level)+" · "+info.domain+(unpaired ? " · Unmatched" : "")));
        const grouped = by(group,modelKey);
        const controls = [];
        function open(which, trigger) {
          const visible = trigger.getAttribute("aria-expanded") !== "true";
          for (const b of controls) b.setAttribute("aria-expanded",String(visible && b === trigger));
          content.hidden = !visible;
          content.replaceChildren();
          if (!visible) return;
          const head = el("div",null,"res-head");
          const link = el("a","View specification ↗"); link.href = info.href || "../#catalogue";
          const title = el("strong");
          const view = el("div");
          const permalink = el("a","Link to run");
          const actions = el("div",null,"res-options");
          actions.append(permalink,link);
          const show = run => {
            const url = new URL(location.href);
            url.search = "";
            url.hash = "resultats";
            url.searchParams.set("case",run.task);
            const campaign = campaigns[run.campaign];
            url.searchParams.set("series",campaign.kind || campaign.name);
            url.searchParams.set("attempt",run.slot);
            permalink.href = url.href;
            item.dataset.model = modelKey(run);
            item.dataset.repeat = String(run.repeat);
            title.textContent = modelLabel(run)+" · "+harness(run);
            view.replaceChildren(window.renderRunCharts(run));
          };
          head.append(title);
          if (which.length > 1) {
            const pick = el("select"); pick.setAttribute("aria-label","Select attempt");
            which.forEach((r,i) => pick.add(new Option(campaigns[r.campaign].name+" · #"+r.repeat+" · "+names[verdict(r)],String(i))));
            pick.onchange = () => show(which[Number(pick.value)]);
            head.append(pick);
          }
          head.append(actions);
          content.append(head,view); show(which[0]);
          if (multi && content.getBoundingClientRect().top > innerHeight * 0.65) content.scrollIntoView({block:"start"});
          else if (item.getBoundingClientRect().top > innerHeight * 0.24) item.scrollIntoView({block:"start"});
        }
        if (multi) line.append(name);
        for (const key of keys) {
          const attempts = grouped.get(key);
          const r = models.get(key)[0];
          const b = button(null,() => open(attempts,b),multi ? "res-cell" : "res-row res-single");
          b.dataset.model = key;
          if (multi) b.append(el("small",modelLabel(r)+" · "+harness(r),"res-mobile"));
          if (!attempts) {
            b.disabled = true; b.append(el("span","—")); line.append(b); continue;
          }
          const stats = metrics(attempts);
          const state = attempts.length === 1 ? verdict(attempts[0]) : "mixed";
          const result = names[state] || stats.pass+" / "+attempts.length+" passed";
          const badge = el("span",result,"res-verdict res-"+state);
          if (!multi) {
            b.append(name,el("span",seconds(stats.time),"res-duration"),el("span",((stats.estimated && Number.isFinite(stats.cost) ? "Est. " : "") + price(stats.cost)),"res-price"));
          }
          b.append(badge);
          b.setAttribute("aria-label",[info.title,modelLabel(r),harness(r),result].join(", "));
          b.setAttribute("aria-controls",content.id);
          b.setAttribute("aria-expanded","false");
          controls.push(b); line.append(b);
        }
        item.append(multi ? line : line.firstChild,content); matrix.append(item);
      }
      const nav = ui("pager");
      nav.replaceChildren();
      if (cases.length > size) {
        const move = n => {
          page += n; drawCases(rows);
          ui("count").focus({preventScroll:true});
          ui("count").scrollIntoView({block:"start"});
        };
        const prev = button("← Previous",()=>move(-1)), next = button("Next →",()=>move(1));
        prev.disabled = page === 0;
        next.disabled = (page+1)*size >= cases.length;
        nav.append(prev, el("span",(page*size+1)+"–"+Math.min(cases.length,(page+1)*size)+" of "+cases.length),next);
      }
    }
    function reset(preferredPage = 0) {
      const rows = cohort.filter(r => (!ui("level").value || ui("level").value === r.info.level)
        && (!ui("domain").value || ui("domain").value === r.info.domain)
        && (catalogue.has(ui("query").value.trim()) ? r.task === ui("query").value.trim() : norm(r.info.title+" "+r.task).includes(norm(ui("query").value.trim()))));
      page = Number.isInteger(preferredPage) ? preferredPage : 0;
      drawModels(rows); drawCases(rows);
    }
    ui("clear").onclick = () => {
      ui("scope").value = "main";
      ui("sort").selectedIndex = 0;
      document.getElementById("usage-common").checked = false;
      document.getElementById("usage-task").value = "";
      document.getElementById("usage-metric").value = "mean";
      order = "pass"; descending = true;
      changeScope();
      const url = new URL(location.href);
      for (const key of ["task","series","attempt","case","scope"]) url.searchParams.delete(key);
      history.replaceState(null,"",url);
    };
    ui("usage").onclick = () => document.getElementById("usage-panel").scrollIntoView();
    ui("jump").onclick = () => ui("cases-head").scrollIntoView();
    ui("chip").onclick = () => ui("silicon").scrollIntoView();
    ui("overlap").onclick=()=>{ui("shared").checked=true;ui("shared").onchange();document.getElementById("compare").scrollIntoView();};
    ui("shared").onchange=()=>{ui("match").checked=false;reset();};
    ui("match").onchange=()=>{ui("shared").checked=false;reset();};
    ui("axis").onchange=ui("paint").onchange=()=>reset(page);
    ui("scope").onchange = changeScope;
    for (const field of ["level","domain","query","model","match","verdict","sort"]) ui(field).oninput = reset;
    const requested = new URLSearchParams(location.search);
    const series = campaigns.findIndex(c => (c.kind || c.name) === requested.get("series"));
    const target = campaigns[series]?.runs[Number(requested.get("attempt"))];
    const linked = target && target.task === requested.get("case");
    const seriesKey = c => c && (c.kind || c.name);
    const usageTask = document.getElementById("usage-task").value;
    if (saved) {
      const current = campaigns.findIndex(c => seriesKey(c) === saved.scope);
      if (["standard","vm"].includes(saved.scope)) ui("scope").value = saved.scope;
      else if (current >= 0) ui("scope").value = String(current);
    } else if (linked) ui("scope").value = String(series);
    else if (requested.get("scope") === "vm" && ui("scope").querySelector('[value="vm"]')) ui("scope").value = "vm";
    changeScope();
    if (saved) {
      for (const [k,v] of Object.entries(saved.filters)) ui(k).value = v;
      const keep = saved.allSelected ? [...models.keys()] : saved.chosen.filter(key => models.has(key));
      if (keep.length && saved.modelCount > 1) {
        selected.clear();
        keep.forEach(key => selected.add(key));
        ui("match").checked = saved.match;ui("shared").checked=saved.shared;
      }
      if ([...ui("design").options].some(o => o.value === saved.design)) ui("design").value = saved.design;
      order = saved.order;
      descending = saved.descending;
      reset(saved.page);
      const taskPicker = document.getElementById("usage-task");
      if ([...taskPicker.options].some(o => o.value === usageTask)) {
        taskPicker.value = usageTask;
        taskPicker.onchange();
      }
      for (const item of document.querySelectorAll(".res-case")) {
        const previous = saved.opened.get(item.dataset.case);
        if (!previous) continue;
        const b = [...item.querySelectorAll("button")].find(b => b.dataset.model === previous.model);
        if (!b) continue;
        b.click();
        const pick = item.querySelector(".res-head select");
        if (pick && pick.options[previous.index]) {
          pick.selectedIndex = previous.index;
          pick.onchange();
        }
        const detail = item.querySelector(".rc-records");
        if (detail) detail.open = previous.raw;
        [...item.querySelectorAll(".rc-axes button")].find(axis => axis.textContent === previous.axis)?.click();
      }
      window.scrollTo(saved.x,saved.y);
    } else if (!linked && catalogue.has(requested.get("task"))) {
      ui("query").value = requested.get("task");
      ui("match").checked = false;
      reset();
    } else if (linked) {
      selected.clear();
      selected.add(modelKey(target));
      ui("query").value = target.task;
      reset();
      const trigger = document.getElementById("res-run-"+series+"-"+encodeURIComponent(target.task))?.previousElementSibling;
      trigger?.click();
      const pick = trigger?.nextElementSibling.querySelector(".res-head select");
      if (pick) {
        pick.selectedIndex = cohort.filter(r => modelKey(r) === modelKey(target) && r.task === target.task)
          .findIndex(r => r.repeat === target.repeat);
        pick.onchange();
      }
      requestAnimationFrame(() => trigger?.scrollIntoView({block:"start"}));
    }
    return () => {
      const opened = new Map();
      for (const item of document.querySelectorAll(".res-case")) {
        if (item.querySelector(".res-detail").hidden) continue;
        opened.set(item.dataset.case, {
          model:item.dataset.model,
          index:item.querySelector(".res-head select")?.selectedIndex,
          axis:item.querySelector(".rc-axes [aria-pressed=true]")?.textContent,
          raw:item.querySelector(".rc-records")?.open
        });
      }
      const fields = ["level","domain","query","model","verdict","sort"];
      return {
        scope:["standard","vm"].includes(ui("scope").value) ? ui("scope").value : seriesKey(campaigns[ui("scope").value]),
        allSelected:selected.size === models.size, chosen:[...selected], modelCount:models.size, match:ui("match").checked,shared:ui("shared").checked,
        filters:Object.fromEntries(fields.map(k => [k,ui(k).value])),
        design:ui("design").value,page,order,descending,opened,x:window.scrollX,y:window.scrollY
      };
    };
  }

  const status = document.getElementById("results-status");
  let previous, snapshot, busy = false;
  async function refresh() {
    if (busy || document.hidden) return;
    busy = true;
    try {
      const response = await fetch("results.json?minute="+Math.floor(Date.now()/60000),{cache:"no-store"});
      if (!response.ok) throw new Error("Campaign request failed");
      const source = await response.text();
      if (source !== previous) {
        const data = JSON.parse(source);
        const campaigns = data.campaigns.filter(c => c.runs?.length);
        if (!campaigns.length) {status.textContent = "No published results yet."; return;}
        snapshot = build(campaigns, snapshot?.());
        document.getElementById("campaigns").hidden = false;
        if (!previous && location.hash === "#usage-panel") requestAnimationFrame(() => document.getElementById("usage-panel").scrollIntoView());
        previous = source;
        const series = campaigns.filter(c => c.kind !== "inkling-pilot-v1");
        const current = series.flatMap(c => c.runs);
        ui("progress").replaceChildren(...series.map(c => {
          const line = el("div",c.name);
          line.append(el("strong",c.runs.length + (c.planned ? " / "+c.planned : "") + " published"));
          return line;
        }));
        const overview=document.getElementById("overview");
        overview.replaceChildren();
        for(const [value,name,href] of [[by(current,modelKey).size,"Configurations","#resultats"],[by(current,r=>r.task).size,"Tested tasks","#matrix"],[current.length,"Runs","#res-cases-head"],[catalogue.size,"All tasks","#catalogue"]]){
          const a=el("a",name);a.href=href;a.prepend(el("strong",value));overview.append(a);
        }
        if(!previous && ["#compare","#matrix","#catalogue","#res-cases-head"].includes(location.hash)) requestAnimationFrame(()=>document.querySelector(location.hash).scrollIntoView());
        status.dataset.progress = by(current,modelKey).size+" model configurations · "+by(current,r=>r.task).size+" cases · "+current.length+" runs";
      }
      const clock = new Date().toLocaleTimeString([], {hour:"2-digit",minute:"2-digit"});
      status.textContent = [status.dataset.progress,"Checked "+clock+" · Refreshes every minute"].filter(Boolean).join(" · ");
    } catch (error) {
      console.error(error);
      status.textContent = previous ? "Showing the last available results. Retrying in one minute." : "Campaign data is temporarily unavailable.";
    } finally { busy = false; }
  }
  refresh();
  setInterval(refresh,60000);
  document.addEventListener("visibilitychange",refresh);
})();
