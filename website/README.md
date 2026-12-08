# Luma website

The product website, published with GitHub Pages at <https://ravindudanthanarayana.github.io/luma/>.

- Static HTML, CSS and a little JavaScript, with no build step, frameworks or dependencies.
- Served by GitHub Pages from the `gh-pages` branch, which holds a copy of this folder. After changing the site on `main`, publish it with:

  ```bash
  git subtree push --prefix website origin gh-pages
  ```

- **Download link:** `https://github.com/ravindudanthanarayana/luma/releases/latest/download/Luma.dmg`. It always serves the newest release, because `scripts/build.sh` names the DMG `Luma.dmg`.
- **Version on the page:** read from the latest GitHub Release, falling back to the version written in `index.html`.

Preview it locally:

```bash
cd website && python3 -m http.server 8000   # then open http://localhost:8000/
```

Regenerate the images after the app's screenshots or icon change:

```bash
for n in overview_dark overview_light background_dark review_dark protected_dark; do
  for w in 1400 800; do
    swift scripts/website/export_screenshots.swift Documentation/screenshots/$n.png website/assets/img/${n//_/-}-$w.jpg $w
  done
done
swift scripts/website/make_og_image.swift Documentation/icon_1024.png website/assets/og-image.png
```
