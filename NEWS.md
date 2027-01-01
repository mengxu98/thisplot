# thisplot (development version)

* **fix**:
  * Apply the same linewidth range to fixed and magnitude colours in
    `streamline_layers()` and avoid drawing a second foreground arrow.

# thisplot 0.4.7

* **feat**:
  * Add `theme_capped()` for capped axes, `style_patchwork()` for multi-panel
    layouts and `save_figure()` for PNG and vector PDF export.
  * Support custom colour mappings in `invert_svg(color_map = ...)` while
    retaining automatic inversion by default.
  * Add `annotation_raster_background()` for white-blended images in data
    coordinates and `geom_round_rect()` for rounded rectangles.
  * Add `scatter_layers()`, `plot_scatter3d()`, and `streamline_layers()` for
    reusable scatter layers, interactive 3D scatter plots, and streamlines.
  * Add `contrast_text()` for black or white text over transparent fills.

* **fix**:
  * Use `"snpc"` units and a thinner default line width (`lwd = 1`) for
    coordinate arrows in `theme_blank()` so x- and y-axis arrows stay equal in
    length across non-square aspect ratios, and expose `lwd`, `arrow_length`,
    and `line_color`.
  * Fix the missing `rowwise()` error in `geom_sankey_bump()`.
  * Restore the caller's random-number state after seeded plots, including on
    error, and retain variables used in arithmetic mappings and facet expressions.

* **compatibility**:
  * Rename `get_chinese_palettes()` to `chinese_palettes()`.
  * Standardize exported function names to `snake_case`: `DimDataPlot()` ->
    `plot_dim_data()`, `GraphPlot()` -> `plot_graph()`, `NetworkPlot()` ->
    `plot_network()`, `StatPlot()` -> `plot_stat()`, `Blend2Color()` ->
    `blend_two_colors()`, `BlendRGBList()` -> `blend_rgb_list()`,
    `RGBA2RGB()` -> `rgba_to_rgb()`, `adjcolors()` -> `adjust_colors()`,
    `blendcolors()` -> `blend_colors()`, `adjustlayout()` -> `adjust_layout()`,
    `extractgrobs()` -> `extract_grobs()`, and `segements_df()` ->
    `segments_df()`.
  * Move `...` to the end of function signatures. Use `palettes = NULL` for
    unrestricted `get_colors()` searches and `value = NULL` for unweighted
    `make_long()` selections.

# thisplot 0.4.6

* **compatibility**:
  * Plotting no longer installs missing packages automatically. Only hull marks
    require `concaveman`.

* **feat**:
  * Add `NetworkPlot()` for styled node and edge plots with igraph layouts
    (`fr`, `kk`, `circle`) or supplied coordinates. Keep the strongest duplicate
    edge and drop self-loops.
  * Add `rasterise_plot()` for 300 dpi rasterisation of point and line layers
    in `ggplot` and `patchwork` objects without X11.
  * Add `plot_scatter()` and `plot_histogram()` using `theme_this()` and
    thisplot palettes. Correlation annotation no longer depends on `ggpubr`;
    point density and marginal plots remain optional.
  * `StatPlot()` value bars can show numeric labels through `label = TRUE`.
  * Extend `get_colors()` to return level-to-colour mappings for `ggplot` and
    `patchwork`, and colours with Chinese names for `gtable`, `grob`, `gList`,
    `ComplexHeatmap::Heatmap`, `pheatmap`, and `trellis`. Report unsupported
    object types clearly.
  * Add `print_colored_table()` for ANSI-coloured data frames, with column
    colouring by default, optional row colouring, and plain headers.
  * Add `invert_svg()` and `invert_png()` for dark-mode figures. SVG inversion
    supports `rgb()` colours and includes embedded PNGs by default
    (`invert_raster = FALSE` to skip them).
  * Add `invert_figures()` to process files or directories in batches. PNG
    and batch inversion write `-dark` copies, and batches skip files with
    that suffix.

* **fix**:
  * Invert SVG colour animations while preserving other animations, element
    references, and CSS selectors.
  * Keep endpoints of edges with missing weights and retain zero-weight edges
    in network plots. Exclude zero-weight edges from `fr` and `kk` layout forces.
  * Center the rotated y-axis label along the coordinate arrow in
    `theme_blank()` across panel sizes and custom arrow lengths.
  * Align `get_colors()` and colored-table columns using ANSI-aware terminal
    display widths, including Chinese text.
  * Apply distinct palette colors consistently when printing colored tables.

# thisplot 0.4.4

* **fix**: Allow plots without `ComplexHeatmap` unless a heatmap helper needs it.

# thisplot 0.4.3

* **feat**: Add `major_grid()` and allow custom border colours and line widths for block
  heatmap annotations.

# thisplot 0.4.1

* **feat**: Set x-axis label rotation with `StatPlot(x_text_angle = ...)`.
* **fix**: Apply major grid settings to percentage trend plots.

# thisplot 0.3.9

* **feat**: Plot supplied coordinates with `DimDataPlot()`, including groups, split
  panels and labels.
* **feat**: Customize major grid lines in `StatPlot()` and select `venn_engine =
  "venny"` for two to four sets. The default remains `ggVennDiagram`.

# thisplot 0.3.8

* **feat**: Add `to_percent()`, `annotate_quadrants()`, `clip_symmetric_range()` and
  `jitter_highlighted_points()` for plot preparation and annotation.
* **feat**: Support adaptive HTML labels in `visual_colors()` and default to
  `color_sets$Chinese` in `get_chinese_palettes()`.

# thisplot 0.3.7

* **feat**: Add `GraphPlot()` for networks with optional transition arrows and
  `compute_velocity_on_grid()` for smoothed velocity fields.
* **compatibility**: Change the default palette in `palette_colors()` from `"Paired"` to
  `"Chinese"`.

# thisplot 0.3.6

* **feat**: Add helpers for heatmap annotations, within-group clustering, sizing and
  rendering.
* **fix**: Preserve aspect ratios and avoid clipping Venn diagrams in `StatPlot()`.

# thisplot 0.3.5

* **feat**: Add `make_long()`, Sankey and alluvial layers, labels and themes, including
  `geom_sankey_bump()`.

# thisplot 0.3.4

* **feat**: Add `StatPlot()` for grouped and split bar, trend, Sankey, Venn and UpSet
  plots.

# thisplot 0.3.2

* **docs**: Add executable examples to the README.

# thisplot 0.3.1

* **feat**: Add `check_ci_env()`, `head()` for colour objects and a `browsable` option
  for colour previews.
* **fix**: Infer missing RGB values from hex codes in `get_colors()`.

# thisplot 0.3.0

* **feat**: Search across palettes with `get_colors()` and print colour objects with
  ANSI colours.

# thisplot 0.2.0

* **feat**: Add the `chinese_colors` dataset of 1,058 colours. Look up colours by name,
  pinyin, number or hex code with `ChineseColors()`.
* **feat**: Preview HTML swatches with `visual_colors()` and build categorical or
  continuous palettes with `get_chinese_palettes()`.

# thisplot 0.1.0

* **feat**: Initial release.
