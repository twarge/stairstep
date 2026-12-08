# Stairstep

<p style="text-align:center;">
  <a href="https://apps.apple.com/us/app/Stairstep/id6781493653?mt=12">
    <img class="appstore-badge" alt="Download Stairstep on the App Store" src="https://twarge.com/img/app-store-badge.svg">
  </a>
</p>

Stairstep views STEP files. Open a model and inspect it in 3D — orbit, pan, and zoom, with a reference grid and a scale bar to keep track of size. Cut a cross section to see inside it, and measure distances directly on the geometry. On macOS, Stairstep also provides Quick Look previews and Finder thumbnails, so you can peek at a STEP file without opening the app.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/Stairstep-macOS-dark.avif">
  <img src="docs/screenshots/Stairstep-macOS.avif" alt="Stairstep on macOS: the demo stair model on its reference grid, with the scale bar">
</picture>

Drag to orbit the model and scroll or pinch to zoom; the scale bar updates to match. The toolbar fits the model back into view and reveals an inspector that reports the geometry — vertices, triangles, materials, and overall dimensions.

## Cross sections

Cut a model open to see inside it. Choose the X, Y, or Z axis in the toolbar, then drag the cutting plane through the model — it snaps to the model's own vertices, so a cut lands exactly on real geometry instead of near it. The exposed face is filled with conventional diagonal section hatching, and a translucent plane marks where the cut is taken. The hatching is drawn in screen space, so its spacing stays the same however far you zoom in, and you can set its color in Settings.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/Stairstep-Measurement-dark.avif">
  <img src="docs/screenshots/Stairstep-Measurement.avif" alt="A cross section through a STEP model, its cut face hatched, with a distance measured between two corners">
</picture>

## Measuring

Turn on the ruler and click two points. The cursor snaps to the geometry beneath it — vertices first, then edges, then faces — and highlights what it found before you commit, so a measurement attaches to the model rather than landing somewhere close to it. The distance is shown on the measurement line itself, with its X, Y, and Z components drawn alongside. Right-click to choose from everything near the cursor instead, including features hidden behind the surface.

Selections that describe more than a point are measured accordingly: two parallel faces or two parallel edges give the perpendicular distance between them, and a vertex measured against an edge gives its distance to that edge's line. A cross section's own edges and corners can be measured like any others. Escape clears the measurement.

## iPad

The same viewer runs on iPad, filling the screen and responding to touch. Drag one finger to orbit, pinch to zoom, and drag two fingers to pan.

![Stairstep on iPad: the demo stair model filling the screen](docs/screenshots/Stairstep-iPad.avif)

## iPhone

It fits on iPhone, too. The model fills the screen edge to edge, and the inspector with the file's details is a tap away.

<div style="max-width:20em; margin:1.5em auto;">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/Stairstep-iPhone-dark.avif">
    <img src="docs/screenshots/Stairstep-iPhone.avif" alt="Stairstep on iPhone showing a STEP model filling the screen">
  </picture>
</div>

## Support

Stairstep is licensed under Apache 2.0. Please discuss and register issues on [GitHub](https://github.com/twarge/stairstep/issues). To build Stairstep or work on it, see [docs/development.md](https://github.com/twarge/stairstep/blob/main/docs/development.md).
