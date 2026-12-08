library(thisplot)

canvas <- gtable::gtable_matrix(
  "fixed",
  matrix(list(grid::rectGrob()), nrow = 1L),
  widths = grid::unit(8, "inches"),
  heights = grid::unit(5, "inches")
)
plot <- patchwork::wrap_plots(canvas)

mm <- attr(plot_autosize(plot), "size")
inch <- attr(plot_autosize(
  plot,
  panel_width = 45 / 25.4,
  panel_height = 35 / 25.4,
  margin = 2 / 25.4,
  units = "in"
), "size")

stopifnot(
  mm$width >= 8 * 25.4,
  mm$height >= 5 * 25.4,
  isTRUE(all.equal(c(mm$width, mm$height), 25.4 * c(inch$width, inch$height)))
)
