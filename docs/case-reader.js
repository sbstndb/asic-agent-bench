const resultsLink = document.querySelector('nav a[href="../#resultats"]');
if (resultsLink) {
  const task = location.pathname.split("/").pop().replace(/\.html$/, "");
  resultsLink.href = "../?task=" + encodeURIComponent(task) + "#resultats";
  resultsLink.textContent = "Case results";
}
// Keep the section index in sync when a reader scrolls or follows a deep link.
(() => {
  const links = [...document.querySelectorAll('.case-tabs a')];
  const sections = links.map(a => document.querySelector(a.hash));
  let scheduled = false;
  function refresh() {
    scheduled = false;
    const atEnd = window.scrollY + innerHeight >= document.documentElement.scrollHeight - 2;
    let active = 0;
    sections.forEach((section, i) => {
      if (section.getBoundingClientRect().top <= 94 || atEnd) active = i;
    });
    links.forEach((link, i) => {
      if (i === active) link.setAttribute('aria-current', 'location');
      else link.removeAttribute('aria-current');
    });
  }
  function schedule() {
    if (!scheduled) requestAnimationFrame(refresh);
    scheduled = true;
  }
  addEventListener('scroll', schedule, {passive: true});
  addEventListener('resize', schedule);
  addEventListener('load', schedule);
  refresh();
})();
