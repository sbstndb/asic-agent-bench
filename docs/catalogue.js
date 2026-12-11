"use strict";

(() => {
  const form = document.getElementById("catalogue-filters");
  const count = document.getElementById("catalogue-count");
  const empty = document.getElementById("catalogue-empty");
  const facets = [...form.querySelectorAll("select")];
  const controls = [form.elements.q, ...facets];
  const cards = [...document.querySelectorAll("#catalogue-cards .card")];
  const normalize = (value) => value.toLowerCase().replaceAll("×", "x");
  const indexed = cards.map((card) => ({
    card,
    text: normalize(card.textContent + " " + card.querySelector("a").getAttribute("href")),
  }));

  const apply = () => {
    const terms = normalize(form.elements.q.value).trim().split(/\s+/).filter(Boolean);
    let shown = 0;
    for (const { card, text } of indexed) {
      const match = facets.every(({ name, value }) =>
        !value || card.dataset[name].split(" ").includes(value));
      const visible = match && terms.every((term) => text.includes(term));
      card.hidden = !visible;
      shown += Number(visible);
    }
    count.textContent = `${shown} of ${cards.length} test cases`;
    empty.hidden = shown !== 0;
  };

  const updateUrl = () => {
    const url = new URL(location.href);
    for (const { name, value } of controls) {
      if (value) url.searchParams.set(name, value);
      else url.searchParams.delete(name);
    }
    history.replaceState(history.state, "", url);
    apply();
  };

  const restore = () => {
    const params = new URL(location.href).searchParams;
    for (const control of controls) {
      const value = params.get(control.name) || "";
      control.value = control.tagName === "SELECT" &&
        ![...control.options].some((option) => option.value === value) ? "" : value;
    }
    apply();
  };

  form.addEventListener("input", updateUrl);
  form.addEventListener("submit", (event) => {
    event.preventDefault();
    updateUrl();
  });
  form.addEventListener("reset", () => queueMicrotask(updateUrl));
  window.addEventListener("popstate", restore);
  restore();
  form.hidden = false;
})();
