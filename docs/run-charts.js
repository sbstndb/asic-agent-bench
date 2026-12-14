/* Each point is a replayed workspace. The independently graded final file has
   no sample timestamp and therefore never gets appended to the time series. */
(() => {
  "use strict";
  const finite = Number.isFinite;
  const format = (n, digits = 3) => finite(n)
    ? n.toLocaleString("en-US", {maximumFractionDigits: digits}) : "—";
  const units = (n, unit, digits) => finite(n) ? format(n, digits) + " " + unit : "—";
  const money = n => finite(n) ? "$" + format(n, 6) : "—";
  const verdict = (p, run) => run.missing_at_all_checkpoints ? "Missing " + run.missing_at_all_checkpoints : p.qualified === true ? "Pass" : p.qualified === false ? "Fail" : "Unknown";

  function html(tag, cls, text) {
    const node = document.createElement(tag);
    if (cls) node.className = "rc-" + cls;
    if (text != null) node.textContent = text;
    return node;
  }

  function svg(parent, tag, attrs, text) {
    const node = document.createElementNS("http://www.w3.org/2000/svg", tag);
    for (const [k,v] of Object.entries(attrs)) node.setAttribute(k, v);
    if (text != null) node.textContent = text;
    parent.append(node);
    return node;
  }

  function stats(items) {
    const list = html("dl", "stats");
    for (const [label, value] of items) {
      const pair = html("div");
      pair.append(html("dt", "", label), html("dd", "", value));
      list.append(pair);
    }
    return list;
  }

  function dataTable(run, points) {
    const details = html("details", "records");
    details.append(html("summary", "", "Run metrics and checkpoint data"));
    const metrics = [
      ["Execution", run.execution || "—"], ["QEMU CPU", units(run.cpu_seconds, "s")],
      ["Setup through export", units(run.wall_seconds_including_export, "s")],
      ["Final grading", units(run.grader_wall_seconds, "s")],
      ["Input tokens", format(run.input_tokens)], ["Cached input", format(run.cached_tokens)],
      ["Output tokens", format(run.output_tokens)], ["Agent steps", format(run.turns)],
      ["Native turns", format(run.native_turns)], ["Provider requests", format(run.provider_requests)],
      ["Cost receipts", format(run.cost_coverage)], ["Pass to fail transitions", format(run.observed_regressions)]
    ];
    if (finite(run.helper_route_attempts)) metrics.push(
      ["Routing attempts", format(run.helper_route_attempts)],
      ["Missing end events", format(run.helper_route_attempts_without_end)],
      ["Routing time", units(run.helper_route_wall_seconds,"s")]);
    if (run.proof_progress) metrics.push(
      ["Proof prefix drops", format(run.proof_progress.regressions)],
      ["Peak verifier RSS", units(run.proof_progress.final?.peak_rss_kib / 1024, "MiB", 1)]);
    details.append(stats(metrics));
    if (!points.length) return details;
    const columns = [["wall_seconds", "Elapsed (s)"], ["cpu_seconds", "CPU (s)"],
      ["logged_cost_usd", "Logged (USD)"], ["logged_requests", "Requests"],
      ["qualified", "Replay"], ["proved", "Proved"], ["best_proved", "Best prefix"],
      ["obligations", "Total"], ["verification_seconds", "Proof check (s)"],
      ["peak_rss_kib", "Peak RSS (KiB)"]];
    if (run.metric_key) columns.push(["quality", run.metric_label || "Score"]);
    const fields = columns.filter(([key]) => key === "qualified" || points.some(p => finite(p[key])));
    const box = html("div", "scroll");
    box.tabIndex = 0;
    box.setAttribute("role", "region");
    box.setAttribute("aria-label", "Replayed checkpoints");
    const table = html("table");
    const head = table.createTHead().insertRow();
    for (const title of ["#", ...fields.map(f => f[1])]) {
      const th = html("th", "", title);
      th.scope = "col";
      head.append(th);
    }
    const body = table.createTBody();
    points.forEach((point,i) => {
      const row = body.insertRow();
      row.insertCell().textContent = i + 1;
      for (const [key] of fields) row.insertCell().textContent = key === "qualified"
        ? verdict(point, run) : format(point[key], key === "logged_cost_usd" ? 9 : 6);
    });
    box.append(table);
    details.append(box);
    return details;
  }

  const axes = [
    ["wall_seconds", "Elapsed", "Elapsed since capture started (s)"],
    ["cpu_seconds", "CPU", "Cumulative guest CPU (s)"],
    ["logged_cost_usd", "Cost", "Logged inference cost (USD)"]
  ];

  function timeline(run, points, final) {
    const box = html("div", "timeline");
    const available = axes.filter(([key]) => points.some(p => finite(p[key])));
    if (!available.length) return html("p","note","No checkpoint coordinates were recorded.");
    const proof = run.proof_progress || points.some(p => finite(p.proved));
    const missing = run.missing_at_all_checkpoints;
    const bands = [{label:missing ? missing + " at capture" : "Intermediate verdict",
      labels:missing ? ["Missing","Present"] : ["Fail","Pass"], values:points.map(p =>
      typeof p.qualified === "boolean" ? Number(p.qualified) : null), ticks:[0,1], binary:true}];
    if (proof) {
      const count = Math.max(1, ...points.map(p => p.obligations || p.proved || 0));
      bands.push({label:"Verified obligations", values:points.map(p => p.proved),
        ticks:count < 6 ? Array.from({length:count+1}, (_,i) => i) : [0,Math.floor(count/2),count],
        best:Math.max});
    }
    if (run.metric_key) {
      const values = points.map(p => p.qualified ? p.quality : null);
      const scores = [...values,run.metric_reference].filter(finite);
      if (values.some(finite)) {
        const lo = Math.min(...scores), hi = Math.max(...scores);
        const delta = Math.max(Math.abs(hi)*0.02,0.001);
        bands.push({label:run.metric_label || "Quality", values,
          ticks:hi === lo ? [lo-delta,lo,hi+delta] : [lo, (lo+hi)/2, hi],
          best:run.metric_direction === "min" ? Math.min : Math.max, ref:run.metric_reference});
      }
    }
    let axis = available[0];
    let index = points.length - 1;
    const header = html("div", "header");
    const buttons = html("div","axes");
    buttons.setAttribute("role","group");
    buttons.setAttribute("aria-label","Horizontal axis");
    for (const choice of available) {
      const button = html("button", "", choice[1]);
      button.type = "button";
      button.onclick = () => { axis = choice; draw(); };
      buttons.append(button);
    }
    header.append(html("strong","","Checkpoint history"), buttons);
    const chart = html("div","chart");
    const cursor = html("div","cursor");
    const back = html("button","","←"), next = html("button","","→");
    back.type = next.type = "button";
    back.setAttribute("aria-label","Previous checkpoint");
    next.setAttribute("aria-label","Next checkpoint");
    const status = html("output","reading");
    cursor.append(back,status,next);
    const summary = html("div","outcome");
    const count = points.filter(p => p.qualified === true).length;
    summary.append(html("span","",missing ? points.length + " incomplete snapshots" :
      count + " of " + points.length + " snapshots passed"),
      html("strong","", "Final submission · " + (final || "Unknown")));
    box.append(header,summary,chart,cursor);
    const note = ["The chart ends at the last snapshot. The final submission is graded separately and can include later edits."];
    if (bands.length > 1) note.push("Dashed lines track the best observed value.");
    if (run.metric_key) note.push("Only passing snapshots receive a score.");
    const ref = bands.find(b => finite(b.ref));
    if (ref) note.push("The dotted line marks the reference at " + format(ref.ref) + ".");
    note.push("Elapsed time includes setup.");
    box.append(html("p","note",note.join(" ")));
    let mark;
    function select(i) {
      index = i;
      back.disabled = i === 0;
      next.disabled = i === points.length-1;
      const p = points[i];
      const info = ["Sample " + (i+1) + " / " + points.length,verdict(p, run),
        units(p.wall_seconds,"s elapsed"), units(p.cpu_seconds,"s CPU")];
      if (finite(p.logged_cost_usd)) info.push(money(p.logged_cost_usd));
      if (finite(p.proved)) info.push(p.proved + " / " + p.obligations + " proved");
      if (run.metric_key && p.qualified && finite(p.quality)) info.push("Score " + format(p.quality));
      status.textContent = info.join(" · ");
      mark(i);
    }
    back.onclick = () => select(index - 1);
    next.onclick = () => select(index + 1);

    function draw() {
      const [key,,axisTitle] = axis;
      available.forEach((choice,i) => buttons.children[i].setAttribute("aria-pressed", choice === axis));
      const bandsToDraw = bands.slice();
      const spend = key === "logged_cost_usd" ? "cpu_seconds" : "logged_cost_usd";
      const values = points.map(p => p[spend]);
      const peak = Math.max(0,...values.filter(finite));
      if (peak > 0) bandsToDraw.push({
        label:spend === "cpu_seconds" ? "Guest CPU (s)" : "Logged cost (USD)",
        values, ticks:[0,peak/2,peak], usage:true
      });
      const width = Math.max(220,chart.clientWidth);
      const left = bandsToDraw.some(b => finite(b.ref)) ? 80 : 68;
      const right = width-24;
      const numbers = points.map(p => p[key]);
      const max = Math.max(...numbers.filter(finite));
      const x = n => left + n / (max || 1) * (right-left);
      const label = n => Number(n.toPrecision(4)).toString();
      const height = bandsToDraw.length*136 + 34;
      chart.replaceChildren();
      const plot = svg(chart,"svg",{width:"100%",height,viewBox:`0 0 ${width} ${height}`,
        role:"img","aria-label":bandsToDraw.map(b=>b.label).join(", ")+" by "+axisTitle});
      const ticks = max === 0 ? 0 : Math.max(1,Math.min(8,Math.floor((right-left)/86)));
      for (let i=0; i<=ticks; i++) {
        const n = max*i/(ticks || 1);
        svg(plot,"line",{x1:x(n),x2:x(n),y1:30,y2:height-50,class:"rc-grid"});
        svg(plot,"text",{x:x(n),y:height-27,"text-anchor":"middle"},label(n));
      }
      svg(plot,"text",{x:width/2,y:height-5,"text-anchor":"middle"},axisTitle);
      const markers = [];
      bandsToDraw.forEach((b,j) => {
        const top = 136*j + 32, bottom = top + 78;
        const low = b.ticks[0], high = b.ticks.at(-1);
        const y = n => bottom - (n-low)/(high-low)*(bottom-top);
        svg(plot,"text",{x:0,y:top-18,class:"rc-title"},b.label);
        for (const t of b.ticks) {
          svg(plot,"line",{x1:left,x2:right,y1:y(t),y2:y(t),class:"rc-grid"});
          svg(plot,"text",{x:left-9,y:y(t)+4,"text-anchor":"end"},
            b.binary ? b.labels[t] : label(t));
        }
        if (finite(b.ref)) svg(plot,"line",{x1:left,x2:right,y1:y(b.ref),y2:y(b.ref),class:"rc-ref"});
        let line = "", bestLine = "", best, gap = true;
        const dots = [];
        b.values.forEach((value,i) => {
          if (!finite(numbers[i])) { gap = true; return; }
          const px = x(numbers[i]);
          if (finite(value)) {
            const py = y(value);
            line += gap ? `M${px} ${py}` : `H${px}V${py}`;
            gap = false;
            dots.push([i,px,py]);
            if (b.best) best = finite(best) ? b.best(best,value) : value;
          } else gap = true;
          if (finite(best)) bestLine += bestLine ? `H${px}V${y(best)}` : `M${px} ${y(best)}`;
        });
        const cls = b.binary && missing ? "rc-missing" : b.usage ? "rc-usage" : "rc-observed";
        svg(plot,"path",{d:line,class:cls});
        if (bestLine) svg(plot,"path",{d:bestLine,class:"rc-best"});
        for (const [i,cx,cy] of dots) {
          svg(plot,"circle",{cx,cy,r:3.5,class:cls});
          markers.push([i,cx,cy]);
        }
      });
      const highlight = svg(plot,"g",{class:"rc-highlight"});
      mark = i => {
        highlight.replaceChildren();
        if (!finite(numbers[i])) return;
        const px = x(numbers[i]);
        svg(highlight,"line",{x1:px,x2:px,y1:30,y2:height-50});
        for (const [idx,cx,cy] of markers) if (idx === i) svg(highlight,"circle",{cx,cy,r:6});
      };
      function locate(e) {
        const rect = plot.getBoundingClientRect();
        const px = (e.clientX-rect.left)*width/rect.width;
        let distance = Infinity, at = index;
        numbers.forEach((n,i) => {
          if (!finite(n)) return;
          const d = Math.abs(px-x(n));
          if (d <= distance) { distance = d; at = i; }
        });
        if (at !== index) select(at);
      }
      plot.onpointermove = e => { if (e.pointerType === "mouse") locate(e); };
      plot.onclick = locate;
      select(index);
    }
    draw();
    if (window.ResizeObserver) new ResizeObserver(draw).observe(chart);
    return box;
  }

  window.renderRunCharts = run => {
    const root = html("div","detail");
    const points = run.trajectory || [];
    const final = run.verdict === "Valid" ? "Pass" : run.verdict === "Grader failed" ? "Fail" : run.verdict;
    root.append(stats([["Final verdict", final || "Unknown"],
      ["Agent time",units(run.wall_seconds,"s",1)], [run.estimated ? "Estimated API cost" : "Inference cost",money(run.display_cost ?? run.cost_usd)],
      ["Tool calls",format(run.tool_calls)]]));
    root.append(stats([["Input tokens",format(run.input_tokens)],["Output tokens",format(run.output_tokens)],
      ["Uncached input",format(run.fresh)],["Cached input",format(run.cached_tokens)],
      ["Input cache hit rate",BenchUsage.percent(run.hit)],["Reasoning in output",format(run.reasoning_output_tokens)]]));
    if (run.estimated) root.append(html("p","note","API estimate at standard rates. This run used a subscription. Long-context surcharges are excluded."));
    if (run.finding) root.append(html("p","finding",run.finding));
    if (run.traffic?.length) {
      const mesh = run.task === "mesh-4x4";
      root.append(html("p","note",mesh
        ? "Network measurements cover 16 routers. Physical measurements cover one router."
        : run.task === "crossbar-8x8" ? "The routed system includes sixteen fixed SRAM macros. Cell area excludes their footprints."
        : "The routed system includes four fixed SRAM macros. Cell area excludes their footprints."));
      for (const profile of run.traffic) {
        const measures = [
          [profile.mode + " · minimum rate",units(profile.throughput,mesh?"flits/cycle":"replies/cycle")],
          ["Worst p99",units(profile.p99,"cycles")],["Maximum",units(profile.maximum,"cycles")]
        ];
        if (finite(profile.spread)) measures.push(["Service spread",units(100*profile.spread,"%")]);
        root.append(stats(measures));
      }
    }
    const phy = run.physical_result;
    if (phy) root.append(stats([["Cell area",units(phy.area_um2,"µm²")],
      ["Setup slack",units(phy.setup_ps,"ps")],["Hold slack",units(phy.hold_ps,"ps")],
      ["DRC errors",format(phy.drc_errors)]]));
    for (const corner of ["SS","FF"]) {
      const c = phy?.[corner];
      if (c) root.append(stats([[corner+" setup",units(c.setup_ps,"ps")],
        [corner+" hold",units(c.hold_ps,"ps")],[corner+" slew violations",format(c.slew)],
        [corner+" capacitance violations",format(c.cap)]]));
    }
    const proof = run.proof_progress?.final;
    if (finite(proof?.proved)) root.append(html("p","note",
      `Final proof verified ${proof.proved} of ${proof.obligations} obligations.`));
    if (points.length) root.append(timeline(run,points,final));
    else root.append(html("p","note","No intermediate snapshots were recorded for this run."));
    root.append(dataTable(run,points));
    return root;
  };
})();
