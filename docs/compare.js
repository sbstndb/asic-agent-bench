"use strict";
window.renderComparison = function({ui,el,by,modelKey,modelLabel,models,selected,rows,metrics,passed,verdict,seconds,price,campaigns,levels,label}) {
  const keys=[...selected], tasks=[...by(rows,r=>r.task).values()];
  ui("overlap").hidden=ui("shared").checked || keys.length<2;
  const shared=tasks.filter(g=>by(g,modelKey).size===keys.length);
  const controlled=shared.filter(g=>g[0].comparison?.id && g.every(r=>r.comparison?.id===g[0].comparison.id));
  const common=shared.flat(), solved=shared.filter(g=>g.every(passed)).length;
  const name=k=>modelLabel(models.get(k)[0]);
  const finite=Number.isFinite;
  const value=(r,m)=>m==="tokens" ? (finite(r.input_tokens)&&finite(r.output_tokens)?r.input_tokens+r.output_tokens:null):r[m];
  const format=(n,m)=>!finite(n)?"—":m==="display_cost"?price(n):m==="wall_seconds"?seconds(n):Math.round(n).toLocaleString("en-US");
  const color=k=>k.includes("qwen")?"#145db9":k.includes("gpt-")?"#077869":k.includes("inkling")?"#974725":"#7353a5";
  const metric=ui("axis").value, paint=ui("paint").value;
  const plot=ui("plot"), duel=ui("duel"), grid=ui("grid");
  for(const node of [plot,duel,grid]) node.replaceChildren();
  ui("context").textContent=keys.length+" selected · "+tasks.length+" tasks · "+shared.length+" common · "+controlled.length+" with matching conditions";
  const modelsByKey=by(rows,modelKey);
  const points=keys.map(k=>{
    const rs=modelsByKey.get(k)||[], stats=metrics(rs);
    const x=rs.length && rs.every(r=>finite(value(r,metric)))?rs.reduce((s,r)=>s+value(r,metric),0)/rs.length:null;
    return {k,x,y:stats.pass/rs.length,t:stats.time,n:rs.length,est:stats.estimated};
  }).sort((a,b)=>a.x-b.x);
  const valid=points.filter(p=>p.x>0);
  const svg=document.createElementNS("http://www.w3.org/2000/svg","svg");
  const add=(tag,attrs,text)=>{
    const node=document.createElementNS(svg.namespaceURI,tag);
    for(const [k,v] of Object.entries(attrs)) node.setAttribute(k,v);
    if(text!=null) node.textContent=text;
    svg.append(node);return node;
  };
  const legend=el("div",null,"point-list");
  if(valid.length) {
    const w=matchMedia("(max-width:680px)").matches?340:600;
    svg.setAttribute("viewBox","0 0 "+w+" 292");
    svg.setAttribute("aria-label","Final pass rate by mean resource use, logarithmic horizontal scale");
    const log=Math.log10, low=log(valid[0].x)-.16, high=log(valid.at(-1).x)+.16;
    const X=x=>54+(w-98)*(log(x)-low)/(high-low), Y=y=>232-208*y;
    for(let i=0;i<=4;i++) {
      const y=Y(i/4), x=10**(low+(high-low)*i/4);
      add("path",{d:"M44 "+y+" H"+(w-20),stroke:"#dce4ef"});
      add("text",{x:38,y:y+4,"text-anchor":"end"},i*25+"%");
      add("text",{x:X(x),y:254,"text-anchor":"middle"},Intl.NumberFormat("en",{notation:"compact",maximumSignificantDigits:3}).format(x));
    }
    add("text",{x:w/2,y:282,"text-anchor":"middle"},"Mean "+ui("axis").selectedOptions[0].textContent.toLowerCase()+" / run · log");
    const front=valid.filter(p=>!valid.some(q=>q.x<=p.x && q.y>=p.y && (q.x<p.x || q.y>p.y)));
    if(shared.length===tasks.length && front.length>1) add("polyline",{points:front.map(p=>X(p.x)+","+Y(p.y)).join(" "),fill:"none",stroke:"#51708f","stroke-dasharray":"5 4","stroke-width":2});
    const maxTime=Math.max(1,...valid.map(p=>p.t||0));
    for(const p of valid) {
      const dot=add("circle",{cx:X(p.x),cy:Y(p.y),r:6+11*Math.sqrt((p.t||0)/maxTime),fill:color(p.k),stroke:"white","stroke-width":1.5,opacity:.83});
      p.dot=dot;
      const title=document.createElementNS(svg.namespaceURI,"title");
      title.textContent=name(p.k)+" · "+format(p.x,metric)+" · "+seconds(p.t)+" median";dot.append(title);
    }
    plot.append(svg);
  } else plot.append(el("p","No positive measurements for this selection."));
  for(const p of points) {
    const b=el("button");b.style.setProperty("--series",color(p.k));
    const text=el("span",name(p.k));
    text.append(el("small",p.n+" runs · "+seconds(p.t)+" median"));
    b.append(text,el("strong",(p.est&&metric==="display_cost"?"≈ ":"")+format(p.x,metric)),el("span",p.n?(p.y*100).toFixed(1)+"%":"—"));
    function highlight(active) {
      for(const q of valid) q.dot.style.opacity=active && q!==p?".15":".9";
      b.classList.toggle("lit",active);
    }
    b.onmouseenter=b.onfocus=()=>highlight(true);
    b.onmouseleave=b.onblur=()=>highlight(false);
    b.onclick=()=>highlight(true);
    if(p.dot) {
      p.dot.onmouseenter=()=>highlight(true);p.dot.onmouseleave=()=>highlight(false);
      p.dot.onclick=()=>b.focus({preventScroll:true});
    }
    legend.append(b);
  }
  plot.append(legend);
  ui("scale").textContent="Higher and further left is better. Color groups model families. Size tracks median time. Select a model to highlight it. ≈ API estimate. Missing or zero values are not plotted. "+
    (shared.length!==tasks.length?"Different task sets. Enable Common tasks only for the Pareto frontier.":"Dashed lines connect non-dominated points when there are at least two.")+
    (controlled.length<shared.length?" Execution conditions differ across models.":"");
  if(shared.length && keys.length>1) {
    duel.append(el("p",solved+" solved by all · "+shared.filter(g=>!g.some(passed)).length+" solved by none · "+(shared.length-controlled.length)+" without matched conditions"));
    const table=el("table"), head=table.createTHead().insertRow();
    for(const h of ["Model","Pass","Only solver","Median","Mean cost","Cost / pass"]) head.append(el("th",h));
    const body=table.createTBody();
    // Restrict resource wins to tasks solved by everyone with complete data.
    const wins=(read)=>{
      const eligible=shared.filter(g=>g.length===keys.length && g.every(r=>passed(r)&&finite(read(r))));
      const counts=new Map();
      for(const group of eligible) {
        const best=Math.min(...group.map(read));
        for(const r of group.filter(r=>read(r)===best)) counts.set(modelKey(r),(counts.get(modelKey(r))||0)+1);
      }
      return k=>eligible.length?(counts.get(k)||0)+" / "+eligible.length:"—";
    };
    const races=[wins(r=>r.wall_seconds),wins(r=>r.display_cost),wins(r=>r.physical_result?.area_um2)];
    for(const title of ["Fastest","Lowest cost","Smallest area"]) head.append(el("th",title));
    for(const k of keys) {
      const rs=common.filter(r=>modelKey(r)===k), s=metrics(rs);
      const only=shared.filter(g=>g.some(r=>modelKey(r)===k&&passed(r))&&!g.some(r=>modelKey(r)!==k&&passed(r)));
      const row=body.insertRow();row.append(el("th",name(k)));
      row.insertCell().textContent=s.pass+" / "+rs.length;
      const cell=row.insertCell();
      if(only.length) {
        const list=el("details");list.append(el("summary",only.length));
        for(const [r] of only){const a=el("a",r.info.title);a.href=r.info.href;list.append(a);}
        cell.append(list);
      } else cell.textContent="0";
      row.insertCell().textContent=seconds(s.time);
      for(const n of [rs.length,s.pass]) row.insertCell().textContent=n&&finite(s.cost)?(s.estimated?"≈ ":"")+price(s.cost/n):"—";
      for(const score of races) row.insertCell().textContent=score(k);
    }
    duel.append(table,el("small","Cost per pass includes failed attempts. Only solver counts tasks passed exclusively by this model among those selected. Resource wins require one successful run per model with data for everyone. Ties count for each winner. Costs may include estimates."));
  } else duel.append(el("p","Select two or more models with overlapping tasks. If protocols differ, clear Matched conditions only."));
  ui("key").textContent=(paint==="verdict"?"✓ Pass · × Fail · ? Unscored":"Darker blue indicates higher values across the selection")+" · — Missing · ≈ Estimated. Select a cell to inspect the run.";
  const table=el("table"), head=table.createTHead().insertRow();
  head.append(el("th","Task"));
  for(const k of keys) head.append(el("th",name(k)));
  const body=table.createTBody();
  const max=Math.max(1,...rows.map(r=>value(r,paint)).filter(finite));
  const rank=g=>levels.indexOf(g[0].info.level);
  tasks.sort((a,b)=>rank(a)-rank(b)||a[0].info.title.localeCompare(b[0].info.title));
  for(const g of tasks) {
    const row=body.insertRow(), info=g[0].info;
    const th=el("th"), a=el("a",info.title);a.href=info.href;
    th.append(a,el("small",label(info.level)+" · "+info.domain));row.append(th);
    for(const k of keys) {
      const cell=row.insertCell(), attempts=g.filter(r=>modelKey(r)===k);
      if(!attempts.length) cell.textContent="—";
      for(const r of attempts) {
        const v=value(r,paint), state=verdict(r), categorical=paint==="verdict";
        const text=categorical?{pass:"✓",fail:"×",other:"?"}[state]:(paint==="display_cost"&&r.estimated?"≈":"")+format(v,paint);
        const link=el("a",text,categorical?state:"measure");
        link.href="?"+new URLSearchParams({series:campaigns[r.campaign].kind,case:r.task,attempt:r.slot})+"#resultats";
        link.title=[info.title,name(k),r.verdict,seconds(r.wall_seconds),(r.estimated?"≈":"")+price(r.display_cost)].join(" · ");
        link.setAttribute("aria-label",link.title+" · "+text);
        if(!categorical&&finite(v)) link.style.background="rgba(23,111,205,"+(.05+.39*Math.sqrt(v/max))+")";
        cell.append(link);
      }
    }
  }
  grid.append(table);
  if(!tasks.length) grid.append(el("p","No shared data under these filters. Try a smaller model selection or relax the conditions."));
};
