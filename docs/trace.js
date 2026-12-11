// Explanatory traces, separate from the benchmark instructions and grading.
(() => {
  const panel = document.querySelector('.trace');
  if (!panel) return;
  const dma = () => ({
    title: 'Two words, one blocked bank',
    labels: ['Fetch', 'Waiting after edge', 'Bank 0', 'Bank 1'],
    steps: [
      [0, ['A', 'A', 'Free', 'Free'], 'A enters the two-entry window. It cannot be written on its fetch edge.'],
      [1, ['B', 'A · B', 'Consumer', 'Free'], 'A waits for bank 0. B takes the remaining slot.'],
      [2, ['—', 'A', 'Consumer', 'Write B'], 'B can bypass A because it targets another bank. Keeping strict order here would waste a write opportunity.'],
      [3, ['—', 'Empty', 'Write A', 'Free'], 'Bank 0 becomes available. A retires and the transfer completes.']
    ]
  });
  const tensor = () => ({
    title: 'Mixed-mode replay · reference architecture',
    labels: ['Input', 'Queue', 'Compute', 'Output'],
    steps: [
      [0, ['Accept A', 'INT8 · A', 'Idle', '—'], 'The input handshake captures A and its arithmetic mode.'],
      [1, ['Busy', 'Empty', 'Load A', '—'], 'Dispatch transfers A into the compute registers.'],
      [2, ['Accept B', 'FP8 · B', 'A · 1/64', '—'], 'The first multiply-accumulate for A overlaps acceptance of B.'],
      [65, ['Busy', 'FP8 · B', 'A · 64/64', '—'], 'The last update makes A available for the next transfer.'],
      [66, ['Busy', 'FP8 · B', 'Idle', 'Retire A'], 'The consumer accepts A. Queue capacity allowed overlap, but arithmetic still ran serially.'],
      [67, ['Busy', 'Empty', 'Load B', '—'], 'The engine switches to FP8 when it dispatches B.'],
      [132, ['—', 'Empty', 'Idle', 'Retire B'], 'With only these two tiles offered, the second result leaves 66 cycles after the first.']
    ]
  });
  function memory(pattern) {
    // At issue, reserve the selected bank for a row hit or miss.
    const words = [[0, 4, 8], [0, 1, 2], [0, 0, 0]][pattern];
    const steps = [], free = [0, 0, 0, 0], last = [];
    let t = 0;
    for (const word of words) {
      const bank = word % 4;
      const accept = Math.max(t, free[bank]);
      while (t <= accept) {
        const ready = t === accept;
        steps.push([t, [String(word), 'B' + bank, ready ? 'Accept' : 'Wait', (accept - t) + ' cycles'],
          ready ? 'Word ' + word + ' transfers on this edge. The next request can start one cycle later.'
            : 'Bank ' + bank + ' is still busy. The initiator holds the same address until the accepting edge.']);
        t++;
      }
      free[bank] = accept + (last[bank] === word ? 2 : 6);
      last[bank] = word;
    }
    return {title: 'Three reads · ' + steps.length + ' ns total', labels: ['Word address', 'Bank', 'Handshake', 'Until transfer'], steps};
  }
  // Distinguish the two live slots from the four physical memory banks.
  function bankDiagram(i) {
    const active = ['M40 94 H119', 'M40 94 H84 V164 H119',
                    'M245 164 H302 V84 H378', 'M245 42 H378'][i];
    const slots = [['A', '—'], ['A', 'B'], ['A', 'B'], ['A', '—']][i];
    const busy = i === 1 || i === 2;
    const bank = i === 2 ? 1 : i === 3 ? 0 : -1;
    return `<svg viewBox="0 0 510 212" role="img" aria-label="Transfer path on cycle ${i}. Green shows the active transfer. Orange marks a reserved bank.">
      <defs><marker id="arrow" markerWidth="6" markerHeight="6" refX="5" refY="3" orient="auto"><path fill="#007064" d="M0 0 L6 3 L0 6Z"/></marker></defs>
      <g fill="#18313f" font-family="system-ui,sans-serif" font-size="15" text-anchor="middle">
        <text x="40" y="71">Source</text>
        <circle cx="40" cy="94" r="6"/>
        <text x="182" y="16">DMA window</text>
        ${slots.map((word,j) => `<rect x="121" y="${25+122*j}" width="124" height="34" fill="#e8f0f3"/>
          <text x="183" y="${47+122*j}">${word === '—' ? 'Empty' : word + ' → B' + j}</text>`).join('')}
        ${[0,1,2,3].map(j => `<rect x="380" y="${25+42*j}" width="127" height="34" fill="${busy && !j ? '#ffe4c1' : j === bank ? '#bce8db' : '#f0f3f0'}"/>
          <text x="443" y="${47+42*j}">B${j} · ${busy && !j ? 'Reserved' : j === bank ? 'Write' : 'Free'}</text>`).join('')}
        ${busy ? '<path stroke="#b65c19" stroke-dasharray="5 4" stroke-width="2" d="M245 42H353"/><path d="M353 35V49" stroke="#b65c19" stroke-width="3"/>' : ''}
        <path d="${active}" fill="none" stroke="#007064" stroke-width="3" marker-end="url(#arrow)"/>
        <text x="255" y="207" font-size="13">Active transfer at the selected edge</text>
      </g></svg>`;
  }
  function waveform() {
    const name = panel.dataset.case;
    const packet = name === 'axis-last';
    const rows = window.referenceWaves[name];
    const signals = packet ? ['start','tvalid','tready','tlast','tdata','tkeep']
                           : ['in_valid','in_ready','in_data','out_valid','out_ready','out_data'];
    const queue = [];
    const steps = rows.map((row, i) => {
      if (packet) {
        const [start, valid, ready, last, data, keep] = row;
        const event = start === '1' ? 'Start' : valid === '0' ? 'Idle' : ready === '1' ? 'Transfer' : 'Hold';
        const text = {
          Start: 'The source accepts start. The first beat will be visible on the next cycle.',
          Idle: 'The packet has ended. The receiver ignores data and keep while valid is low.',
          Transfer: last === '1' ? 'The final handshake transfers just byte 0x33. The low bit of keep selects the low byte.'
                                : 'Both byte lanes transfer. The source can now present the last beat.',
          Hold: 'Ready is low. Data, keep and last must stay stable until the receiver accepts the final beat.'
        }[event];
        return [i, [event, valid === '1' ? '0x'+data : '—', valid === '1' ? keep : '—', last], text];
      }
      const [iv, ir, input, ov, or, output] = row;
      const push = iv === '1' && ir === '1', pop = ov === '1' && or === '1';
      const before = queue.join(' ') || 'Empty';
      if (pop) queue.shift();
      if (push) queue.push(input);
      const text = push && pop ? `The receiver takes ${output} while the source supplies ${input}. Occupancy stays at ${queue.length}.`
        : push ? `Accept ${input}. ${ov === '0' ? 'There is no combinational bypass to the output.' : 'The head remains stable while the receiver waits.'}`
        : pop ? `The receiver takes ${output}. ${queue.length ? queue[0] + ' becomes the next head.' : 'The buffer is now empty.'}`
        : ov === '1' ? `The receiver stalls. Keep ${output} visible and leave ${input} with the source until space opens.`
        : 'No valid word remains. The output bus is ignored.';
      return [i, [before, push ? input : '—', pop ? output : '—', queue.join(' ') || 'Empty'], text];
    });
    return {title: packet ? 'Last beat under backpressure' : name === 'fifo-sync' ? 'Full FIFO · simultaneous pop and push' : 'One slot · stall and replacement',
            labels: packet ? ['Event','Data','Keep','Last'] : ['Before','Push','Pop','After'], steps, signals, rows};
  }

  function timingDiagram(signals, rows) {
    const dx = 64, left = 120, width = left + rows.length * dx;
    const plot = panel.querySelector('.signal-plot');
    plot.hidden = false;
    const tracks = signals.map((name, j) => {
      const y = 44 + 36*j;
      const bus = /data|keep/.test(name);
      const values = rows.map(row => row[j]);
      let trace = '';
      if (bus) {
        for (let i=0; i<rows.length;) {
          let end = i+1;
          while (end < rows.length && values[end] === values[i]) end++;
          const x = left+i*dx, w = (end-i)*dx;
          trace += `<path d="M${x} ${y} l6 -11 h${w-12} l6 11 -6 11 h-${w-12}Z" fill="#e1e9ee" stroke="#698295"/>
            <text x="${x+w/2}" y="${y+5}" text-anchor="middle">${values[i]}</text>`;
          i = end;
        }
      } else {
        const line = values.map((v,i) => (i ? 'V' : 'M120 ') + (v==='1' ? y-10 : y+10) + ' h64').join(' ');
        trace = `<path d="${line}" stroke="#16496c" stroke-width="2.2" fill="none"/>`;
      }
      return trace;
    }).join('');
    plot.innerHTML = `<svg role="img" aria-label="RTL signals sampled just before each rising edge" viewBox="0 0 ${width+2} 250">
      <g font-size="15" font-family="monospace" fill="#18313f">
      ${rows.map((_,i) => `<path d="M${left+i*dx} 25V245" stroke="#ced9dc" stroke-dasharray="3 3"/>
        <text x="${left+i*dx+dx/2}" y="16" text-anchor="middle">C${i}</text>`).join('')}
      ${tracks}
      <g class="cursor"><rect x="${left+1}" width="62" height="245" fill="#00816a" fill-opacity=".09" stroke="#007861" y="1"/></g>
      <g class="signal-names">
        <rect width="119" height="250" fill="white"/>
        ${signals.map((name,j) => `<text x="5" y="${49+36*j}">${name}</text>`).join('')}
      </g>
      </g></svg>`;
    const names = plot.querySelector('.signal-names');
    function pinNames() {
      const offset = plot.scrollLeft * (width + 2) / plot.firstChild.clientWidth;
      names.setAttribute('transform', `translate(${offset} 0)`);
    }
    plot.addEventListener('scroll', pinNames, {passive: true});
    new ResizeObserver(pinNames).observe(plot);
  }
  const builders = {'fifo-sync': waveform, 'stall-register': waveform, 'axis-last': waveform,
                    'tlm-dma': dma, 'tlm-calibration': memory, 'tensorcore-4x4x4': tensor};
  const build = builders[panel.dataset.case];
  if (!build) return;
  panel.innerHTML = `
    <div class="trace-head"><strong></strong><select aria-label="Address pattern">
      <option>One bank · 0, 4, 8</option><option>Three banks · 0, 1, 2</option><option>Repeated · 0, 0, 0</option>
    </select></div>
    <div class="signal-plot" hidden tabindex="0" role="region" aria-label="Signal timing diagram"></div>
    <div class="playback">
      <button type="button" aria-label="Previous step">←</button>
      <button type="button">Play</button>
      <button type="button" aria-label="Next step">→</button>
      <select aria-label="Playback speed"><option value="3600">0.5×</option><option value="1800" selected>1×</option><option value="900">2×</option></select>
      <small></small>
    </div>
    <div class="trace-steps" role="group" aria-label="Select a cycle"></div>
    <div aria-live="polite" aria-atomic="true"><div class="bank-path"></div><dl></dl><p></p></div>`;
  const select = panel.querySelector('select');
  select.hidden = build !== memory;
  const bar = panel.querySelector('.trace-steps');
  let timer, current = 0, render, last;
  const controls = panel.querySelector('.playback');
  const [prev, play, next] = controls.querySelectorAll('button');
  const speed = controls.querySelector('select');
  const reduced = matchMedia('(prefers-reduced-motion: reduce)');
  function pause() {
    clearInterval(timer);
    timer = null;
    play.textContent = current === last ? 'Replay' : 'Play';
  }
  function advance() {
    if (current === last) render(0);
    play.textContent = 'Pause';
    timer = setInterval(() => {
      render(current + 1);
      if (current === last) pause();
    }, Number(speed.value));
  }
  play.onclick = () => timer ? pause() : advance();
  prev.onclick = () => { pause(); render(current - 1); };
  next.onclick = () => { pause(); render(current + 1); };
  speed.onchange = () => { if (timer) { pause(); advance(); } };
  document.addEventListener('visibilitychange', () => { if (document.hidden) pause(); });
  new IntersectionObserver(([entry]) => { if (!entry.isIntersecting) pause(); }).observe(panel);
  function reset() {
    pause();
    const {title, labels, steps, signals, rows} = build(select.selectedIndex);
    last = steps.length - 1;
    if (signals) timingDiagram(signals, rows);
    controls.querySelector('small').textContent = signals ? 'Reference RTL · sampled before each rising edge'
      : build === tensor ? 'Selected events · unequal cycle intervals' : 'Illustrative replay · one cycle per step';
    panel.querySelector('strong').textContent = title;
    bar.replaceChildren();
    render = function show(i) {
      current = Math.max(0, Math.min(last, i));
      i = current;
      prev.disabled = i === 0;
      next.disabled = i === last;
      if (!timer) pause();
      if (signals) {
        const plot = panel.querySelector('.signal-plot');
        plot.querySelector('.cursor').style.transform = 'translateX(' + i*64 + 'px)';
        const scale = plot.firstChild.clientWidth / (122 + 64*rows.length);
        const x = (152 + 64*i) * scale;
        const margin = 120 * scale;
        if (x > plot.scrollLeft + plot.clientWidth - 36 || x < plot.scrollLeft + margin + 32*scale)
          plot.scrollTo({left: i === 0 ? 0 : x - (plot.clientWidth + margin) / 2, behavior: reduced.matches ? 'instant' : 'smooth'});
      }
      const [cycle, values, text] = steps[i];
      Array.from(bar.children).forEach((button, j) => button.setAttribute('aria-pressed', String(i === j)));
      if (build === dma) panel.querySelector('.bank-path').innerHTML = bankDiagram(i);
      panel.querySelector('dl').innerHTML = labels.map((label,j) =>
        `<div><dt>${label}</dt><dd>${values[j]}</dd></div>`).join('');
      panel.querySelector('p').textContent = 'Cycle ' + cycle + ' · ' + text;
    }
    steps.forEach(([cycle], i) => {
      const button = document.createElement('button');
      button.type = 'button';
      button.textContent = 'C' + cycle;
      button.setAttribute('aria-label', 'Cycle ' + cycle);
      button.onclick = () => { pause(); render(i); };
      bar.append(button);
    });
    render(0);
  }
  select.onchange = reset;
  panel.hidden = false;
  reset();
  const figure = panel.parentElement.querySelector('figure.technical-figure');
  if (figure?.matches('figure')) {
    const details = document.createElement('details');
    details.innerHTML = '<summary>View the static example</summary>';
    figure.before(details);
    details.append(figure);
  }
})();
