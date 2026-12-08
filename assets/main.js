// Luma website: gentle reveal-on-scroll and the current version from GitHub Releases.
// No analytics, no cookies, no third-party scripts.
(() => {
  const root = document.documentElement;
  const reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  // Reveal on scroll. Content is visible without JavaScript; the "js" class opts in to the animation.
  window.lumaReady = true;
  if (!reduceMotion && "IntersectionObserver" in window) {
    root.classList.add("js");
    const observer = new IntersectionObserver((entries) => {
      for (const entry of entries) {
        if (entry.isIntersecting) {
          entry.target.classList.add("in");
          observer.unobserve(entry.target);
        }
      }
    }, { rootMargin: "0px 0px -8% 0px", threshold: 0.08 });
    document.querySelectorAll(".reveal").forEach((el) => observer.observe(el));
  }

  // Show the latest release's version. The page already shows a known version, so failure is harmless.
  const versionTargets = document.querySelectorAll("[data-version]");
  if (versionTargets.length && "fetch" in window) {
    fetch("https://api.github.com/repos/ravindudanthanarayana/luma/releases/latest", {
      headers: { Accept: "application/vnd.github+json" },
    })
      .then((response) => (response.ok ? response.json() : null))
      .then((release) => {
        const tag = release && typeof release.tag_name === "string" ? release.tag_name.replace(/^v/, "") : null;
        if (tag && /^[0-9][0-9A-Za-z.\-]*$/.test(tag)) versionTargets.forEach((el) => { el.textContent = tag; });
      })
      .catch(() => {});
  }
})();
