"use strict";

(() => {
  const form = document.getElementById("catalogue-filters");
  const count = document.getElementById("catalogue-count");
  const empty = document.getElementById("catalogue-empty");
  const facets = [...form.querySelectorAll("select")];
  const controls = [form.elements.q, ...facets];
  const normalize = (value) => value.toLowerCase().replaceAll("×", "x");
  const groups = [...document.querySelectorAll(".task-group")].map((group) => ({
    group,
    count: group.querySelector(".group-count"),
    entries: [...group.querySelectorAll(".task-entry")].map((entry) => ({
      entry,
      text: normalize([entry.textContent, entry.dataset.topic, entry.querySelector("a").getAttribute("href")].join(" ")),
    })),
  }));
  const total = groups.reduce((sum, { entries }) => sum + entries.length, 0);

  const apply = () => {
    const terms = normalize(form.elements.q.value).trim().split(/\s+/).filter(Boolean);
    let shown = 0;
    for (const { group, count: groupCount, entries } of groups) {
      let visibleInGroup = 0;
      for (const { entry, text } of entries) {
        const match = facets.every(({ name, value }) =>
          !value || entry.dataset[name].split(" ").includes(value));
        const visible = match && terms.every((term) => text.includes(term));
        entry.hidden = !visible;
        visibleInGroup += Number(visible);
      }
      group.hidden = visibleInGroup === 0;
      groupCount.textContent = visibleInGroup < entries.length
        ? `${visibleInGroup} of ${entries.length} tasks`
        : `${entries.length} ${entries.length === 1 ? "task" : "tasks"}`;
      shown += visibleInGroup;
    }
    count.textContent = shown === total ? `${total} test cases` : `${shown} of ${total} test cases`;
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
