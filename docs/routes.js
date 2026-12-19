"use strict";
(async () => {
  const $ = id => document.getElementById(id);
  const colors = {M2:"#56a7db", M3:"#fa9c60", M4:"#43d9b2", M5:"#ae9df1", M6:"#ed86bd", M7:"#f7d366"};
  const designs = {"tensorcore-2x2x2":"2×2×2 tensor core","tcm-macro":"Four-bank SRAM macro integration",
    "rv32-mini-ppa":"Mini RV32 area optimization","posteda-adder-area":"PostEDA-Bench adder","ppa-gcd":"Budgeted PPA optimization"};
  const names = {"openrouter/qwen/qwen4-35b-a3b":"Qwen4 35B","openrouter/qwen/qwen3.8-27b":"Qwen3.8 27B",
    "openrouter/qwen/qwen3.6-35b-a3b":"Qwen3.6 35B","gpt-6.3-astra":"OpenAI Astra 6.3 Low",
    "gpt-6-luna":"OpenAI Luna High","openrouter/thinkingmachines/inkling-2-mini":"Inkling 2 Mini"};
  const get = async url => {
    const response = await fetch(url);
    if (!response.ok) throw Error(url);
    return response.json();
  };
  const path = "assets/routes/";
  const revision = Math.floor(Date.now()/60000);
  const [index, results] = await Promise.all([get(path+"index.json?v="+revision),get("results.json?v="+revision)]);
  const params = new URLSearchParams(location.search);
  const task = $("task"), a = $("a"), b = $("b");
  const canvases = [$("left"),$("right")];
  const visible = new Set(Object.keys(colors));
  let pair, sequence = 0, zoom = 1, x = 0, y = 0, overlay = false, frame;
  const format = (v,places=2) => v.toLocaleString("en-US",{maximumFractionDigits:places});
  function render(canvas, side) {
    if (canvas.hidden || !pair) return;
    const rect = canvas.getBoundingClientRect();
    const size = Math.round(rect.width * Math.min(devicePixelRatio || 1, 2));
    if (!size) return;
    canvas.width = canvas.height = size;
    const ctx = canvas.getContext("2d");
    const scale = size * .91 * zoom / Math.max(...pair.flatMap(r => [r.width,r.height]));
    const middle = Math.round(size*Number($("split").value)/100);
    function draw(r,lo,hi) {
      const {die_um:[left,bottom,right,top], database_unit_um:dbu, layers,macros} = r.geometry;
      ctx.save();
      ctx.beginPath(); ctx.rect(lo,0,hi-lo,size); ctx.clip();
      ctx.translate(size*(.5+x),size*(.5+y));
      ctx.scale(scale,-scale);
      ctx.translate(-(left+right)/2,-(bottom+top)/2);
      ctx.fillStyle="#101f34";ctx.fillRect(left,bottom,r.width,r.height);
      ctx.lineWidth=1.5/scale;ctx.strokeStyle="#b6c8dd";
      ctx.strokeRect(left,bottom,r.width,r.height);
      ctx.save();
      ctx.scale(dbu,dbu);ctx.globalAlpha=.78;
      for (const [layer,color] of Object.entries(colors)) {
        if (!visible.has(layer) || !layers[layer]) continue;
        ctx.fillStyle=color;
        for (const p of layers[layer]) {
          if (p.length===4) ctx.fillRect(p[0],p[1],p[2]-p[0],p[3]-p[1]);
          else {
            ctx.beginPath(); ctx.moveTo(p[0],p[1]);
            for (let i=2;i<p.length;i+=2) ctx.lineTo(p[i],p[i+1]);
            ctx.closePath();ctx.fill();
          }
        }
      }
      ctx.restore();
      ctx.strokeStyle="white";ctx.setLineDash([5/scale,4/scale]);
      for (const [u,v,w,h] of macros) ctx.strokeRect(u,v,w-u,h-v);
      ctx.restore();
    }
    if (overlay) {
      draw(pair[0],0,middle);draw(pair[1],middle,size);
      ctx.fillStyle="#ffbc36";ctx.fillRect(middle-1,0,2,size);
    } else draw(pair[side],0,size);
    const unit = [20,10,5,2,1,.5,.2,.1,.05].find(n => scale*n<=size*.26);
    const font = Math.max(11,Math.min(14,rect.width/17))*size/rect.width;
    ctx.fillStyle="#061126ec";ctx.fillRect(0,size-font*2,size*.56,font*2);
    ctx.fillStyle="#fff";ctx.fillRect(font*.6,size-font,unit*scale,2);
    ctx.font="600 "+font+"px system-ui";
    ctx.fillText(unit+" µm",font+unit*scale,size-font*.66);
  }
  function paint() {
    cancelAnimationFrame(frame);
    frame=requestAnimationFrame(()=>canvases.forEach(render));
  }
  function move(dx,dy) {
    const clamp = v => Math.max((1-zoom)/2,Math.min((zoom-1)/2,v));
    x=clamp(x+dx); y=clamp(y+dy);paint();
  }
  function magnify(z) {
    x*=z/zoom;y*=z/zoom;zoom=z;
    $("zoom").textContent=z+"×";
    $("minus").disabled=z===1;$("plus").disabled=z===8;
    canvases.forEach(c=>c.classList.toggle("zoomed",z>1));
    move(0,0);
  }
  $("minus").onclick=()=>magnify(zoom/2);
  $("plus").onclick=()=>magnify(zoom*2);
  $("reset").onclick=()=>{
    $("split").value=50;
    visible.clear();
    for (const button of $("layers").children) {
      visible.add(button.textContent);button.setAttribute("aria-pressed","true");
    }
    magnify(1);
  };
  $("mode").onclick=()=>{
    overlay=!overlay;
    $("mode").setAttribute("aria-pressed",String(overlay));
    $("stage").classList.toggle("overlay",overlay);
    $("right").hidden=overlay;
    $("curtain").hidden=!overlay;
    $("hint").textContent=overlay?"Move the divider to reveal A on the left and B on the right.":"Shared scale · Zoom and drag either layout to inspect both.";
    paint();
  };
  $("split").oninput=paint;
  for (const c of canvases) {
    let drag, sliding;
    c.onpointerdown=e=>{
      sliding=overlay && (zoom===1 || Math.abs(e.offsetX-c.clientWidth*$("split").value/100)<20);
      if (!sliding && zoom===1) return;
      c.setPointerCapture(e.pointerId);drag=e;
      if (sliding) c.onpointermove(e);
    };
    c.onpointermove=e=>{
      if (!drag || drag.pointerId!==e.pointerId) return;
      if (sliding) {
        $("split").value=100*(e.clientX-c.getBoundingClientRect().left)/c.clientWidth;
        paint();return;
      }
      move((e.clientX-drag.clientX)/c.clientWidth,(e.clientY-drag.clientY)/c.clientWidth);drag=e;
    };
    c.onlostpointercapture=()=>{drag=null;};
    c.onkeydown=e=>{
      const dir={ArrowUp:[0,.1],ArrowDown:[0,-.1],ArrowLeft:[.1,0],ArrowRight:[-.1,0]}[e.key];
      if (dir && zoom>1) {e.preventDefault();move(...dir);}
    };
  }
  for (const [layer,color] of Object.entries(colors)) {
    const btn=document.createElement("button");
    btn.style.setProperty("--swatch",color);btn.textContent=layer;
    btn.setAttribute("aria-pressed","true");
    btn.onclick=()=>{
      if (visible.has(layer)) visible.delete(layer); else visible.add(layer);
      btn.setAttribute("aria-pressed",String(visible.has(layer)));paint();
    };
    $("layers").append(btn);
  }
  function find(kind) {
    const c=results.campaigns.find(c=>c.kind===kind);
    const slot=c.runs.findIndex(r=>r.task===task.value);
    const run=c.runs[slot];
    return {...index[task.value][kind],...run.physical_result,name:names[run.model] || c.name || run.model,
      href:"./?"+new URLSearchParams({series:kind,case:task.value,attempt:slot})+"#resultats"};
  }
  function report() {
    const [u,v]=pair;
    const diff=(a,b)=>a ? (b>a?"+":"")+format((b-a)*100/a,1)+"%" : "—";
    $("summary").textContent="B relative to A · Cell area "+diff(u.area_um2,v.area_um2)+" · Wire length "+diff(u.wire_um,v.wire_um)+" · Vias "+diff(u.vias,v.vias);
    const tbody=$("metrics").tBodies[0];tbody.replaceChildren();
    for (const [key,label,digits] of [["width","Die width (µm)",3],["height","Die height (µm)",3],
      ["area_um2","Cell area (µm²)",3],["wire_um","Wire length (µm)",0],["vias","Vias",0],
      ["setup_ps","Setup slack (ps)",2],["hold_ps","Hold slack (ps)",2],["drc_errors","DRC errors",0]]) {
      const row=tbody.insertRow(),th=document.createElement("th");
      th.scope="row";th.textContent=label;row.append(th);
      for (const r of pair) {
        const cell=row.insertCell();cell.textContent=format(r[key],digits);
        if ((key.endsWith("_ps") && r[key]<0) || (key==="drc_errors" && r[key]>0)) cell.className="bad";
      }
      const d=v[key]-u[key];row.insertCell().textContent=(d>0?"+":"")+format(d,digits);
    }
    $("coverage").hidden=!pair.every(r=>r.metal_pct);
    $("metal").replaceChildren();
    if (!$("coverage").hidden) {
      const ceiling=Math.max(5,Math.ceil(Math.max(...pair.flatMap(r=>Object.values(r.metal_pct)))/5)*5);
      for (const layer of Object.keys(colors)) {
        const row=document.createElement("div");
        row.textContent=layer;
        for (const [i,r] of pair.entries()) {
          const value=r.metal_pct[layer];
          const col=document.createElement("div");
          col.textContent=(i?"B · ":"A · ")+(value==null?"—":value.toFixed(2)+"%");
          const track=document.createElement("div"),bar=document.createElement("div");
          bar.style.width=((value||0)/ceiling)*100+"%";
          track.append(bar);col.append(track);row.append(col);
        }
        $("metal").append(row);
      }
      $("metal").append("Shared scale · 0–"+ceiling+"%");
    }
    $("source").textContent=pair.map((r,i)=>(i?"B":"A")+" · "+r.name+" · "+(r.source==="replay"?"Replayed":"Archived")).join(" / ");
    for (const [i,r] of pair.entries()) {
      const link=$(i?"linkB":"linkA");
      link.href=r.href;link.textContent=r.name+" · Run ↗";
      canvases[i].setAttribute("aria-label",r.name+" routing, "+r.width+" × "+r.height+" µm");
    }
  }
  async function load() {
    const id=++sequence;
    const next=[find(a.value),find(b.value)];
    $("status").textContent="Loading routing geometry…";
    $("stage").style.visibility="hidden";
    $("spec").href="tasks/"+task.value+".html";
    history.replaceState(null,"","?"+new URLSearchParams({v:2,task:task.value,a:a.value,b:b.value}));
    try {
      await Promise.all(next.map(async r=>{r.geometry=await get(path+r.file);}));
      if (id!==sequence) return;
      pair=next;
      $("viewer").hidden=false;
      $("stage").style.visibility="";
      $("status").textContent="";
      report();magnify(1);
    } catch (e) {
      if (id!==sequence) return;
      $("status").textContent="Layout unavailable. Choose another pair or reload.";
      $("viewer").hidden=true;
    }
  }
  function choose(initial) {
    const ids=Object.keys(index[task.value]);
    const prior=initial ? params.get("a") : a.value;
    const other=initial ? params.get("b") : b.value;
    const missing=[];
    for (const c of results.campaigns) {
      if (ids.includes(c.kind)) continue;
      const run=c.runs.find(r=>r.task===task.value);
      if (!run) continue;
      const reason=run.verdict==="Valid" ? "verified layout unavailable" : run.verdict;
      missing.push((names[run.model] || c.name || run.model)+" ("+reason+")");
    }
    $("missing").hidden=!missing.length;
    $("missing").textContent="Excluded from this comparison · "+missing.join(" · ");
    $("count").textContent="· "+ids.length+" models";
    const options=ids.map(k=>[k,find(k)]).sort((a,b)=>a[1].area_um2-b[1].area_um2);
    for(const select of [a,b]) select.replaceChildren(...options.map(([k,r])=>new Option(r.name,k)));
    a.value=ids.includes(prior)?prior:options.find(([k])=>k!==other)[0];
    b.value=ids.includes(other) && other!==a.value?other:options.map(o=>o[0]).reverse().find(k=>k!==a.value);
    load();
  }
  for (const [key,label] of Object.entries(designs)) {
    if (Object.keys(index[key] || {}).length>=2) task.add(new Option(label,key));
  }
  if ([...task.options].some(o=>o.value===params.get("task"))) task.value=params.get("task");
  task.onchange=()=>choose(false);
  for (const select of [a,b]) select.onchange=()=>{
    const other=select===a?b:a;
    if (other.value===select.value) other.value=new URLSearchParams(location.search).get(select.id);
    load();
  };
  window.addEventListener("resize",paint);
  choose(true);
})().catch(()=>{document.getElementById("status").textContent="Could not load the layout index. Please reload.";});
