# Stairstep

<p style="text-align:center;">
  <a href="https://apps.apple.com/us/app/Stairstep/id6781493653?mt=12">
    <img class="appstore-badge" alt="Download Stairstep on the App Store" src="https://twarge.com/img/app-store-badge.svg">
  </a>
</p>

Stairstep is a viewer for 3D CAD models: open one, orbit around it, cut it open, and measure it. It runs on macOS 27, iPadOS 27, and iOS 27 or later.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/Stairstep-macOS-dark.avif">
  <img src="docs/screenshots/Stairstep-macOS.avif" alt="Stairstep on macOS: the demo stair model on its reference grid, with the scale bar">
</picture>

- **Opens** STEP, IGES, BREP, STL, OBJ, and binary glTF (GLB) files, and FreeCAD documents on the Mac.
- **Shows** the model on a reference grid with a scale bar; the sidebar lists its vertices, triangles, materials, and size.
- **The View menu** turns the model to any side or to an isometric, dimetric, or trimetric angle, switches between perspective and orthographic, and shows axes, a floor, a wireframe, or the file's own colors.
- **Exports** the model as STL, OBJ, PLY, or GLB, and copies, pastes, and shares it.
- **Previews** models in Finder with Quick Look and thumbnails, on the Mac.
- **Distraction-free mode** hides the toolbar until you need it.

## Cross sections

Turn on a cross section in the toolbar, pick the X, Y, or Z axis, and drag the cutting plane through the model; it snaps to the model's vertices, and a Force Touch trackpad or an Apple Pencil Pro taps at each. The position slider in the inspector has detents: a drag holds its thumb at zero, and more lightly at round positions, with a tap at each and a firmer one at zero and at the ends of the model. Holding Option frees the thumb. The cut face is hatched at the same spacing however far you zoom, in a fill color set in Settings. You can flip which half is kept, or leave the cut hollow.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/Stairstep-Measurement-dark.avif">
  <img src="docs/screenshots/Stairstep-Measurement.avif" alt="A cross section through a STEP model, its cut face hatched, with a distance measured between two corners">
</picture>

## Measuring

Turn on the ruler and click two points. The pointer snaps to vertices, edges, and faces, highlighting each before you click; a Force Touch trackpad or an Apple Pencil Pro taps as it lands on one. The distance shows on the line with its X, Y, and Z parts. Parallel faces or edges give the gap between them; a vertex and an edge, the distance to the edge's line. Right-click to pick among everything under the pointer, hidden features included; Escape clears.

## iPad and iPhone

The same viewer runs on iPad and iPhone. Drag to orbit, pinch to zoom, and drag two fingers to pan; a trackpad works as on the Mac. Apple Pencil picks measurement points without moving the view.

<div style="display:flex; flex-wrap:wrap; gap:1.5em; justify-content:center; align-items:flex-end; margin:1.5em 0;">
  <div style="flex:16 1 16em; max-width:24em;">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/Stairstep-iPad-dark.avif">
      <img src="docs/screenshots/Stairstep-iPad.avif" alt="Stairstep on iPad: the demo stair model filling the screen">
    </picture>
  </div>
  <div style="flex:10 1 10em; max-width:15em;">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/Stairstep-iPhone-dark.avif">
      <img src="docs/screenshots/Stairstep-iPhone.avif" alt="Stairstep on iPhone showing a STEP model filling the screen">
    </picture>
  </div>
</div>

## Support

Stairstep is licensed under Apache 2.0. Please discuss and register issues on [GitHub](https://github.com/twarge/stairstep/issues). To build Stairstep or work on it, see [docs/development.md](https://github.com/twarge/stairstep/blob/main/docs/development.md).
