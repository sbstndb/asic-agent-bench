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
  const builders = {'tlm-dma': dma, 'tlm-calibration': memory, 'tensorcore-4x4x4': tensor};
  const build = builders[panel.dataset.case];
  if (!build) return;
  panel.innerHTML = `
    <div class="trace-head"><strong></strong><select aria-label="Address pattern">
      <option>One bank · 0, 4, 8</option><option>Three banks · 0, 1, 2</option><option>Repeated · 0, 0, 0</option>
    </select></div>
    <div class="trace-steps" role="group" aria-label="Select a cycle"></div>
    <div aria-live="polite" aria-atomic="true"><div class="bank-path"></div><dl></dl><p></p></div>`;
  const select = panel.querySelector('select');
  select.hidden = build !== memory;
  const bar = panel.querySelector('.trace-steps');
  function reset() {
    const {title, labels, steps} = build(select.selectedIndex);
    panel.querySelector('strong').textContent = title;
    bar.replaceChildren();
    function show(i) {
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
      button.onclick = () => show(i);
      bar.append(button);
    });
    show(build === memory ? 0 : 2);
  }
  select.onchange = reset;
  reset();
  panel.hidden = false;
  const figure = panel.parentElement.querySelector('figure.technical-figure');
  if (figure?.matches('figure')) {
    const details = document.createElement('details');
    details.innerHTML = '<summary>View the static example</summary>';
    figure.before(details);
    details.append(figure);
  }
})();
