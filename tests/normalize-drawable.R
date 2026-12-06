p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) + ggplot2::geom_point()
g <- grid::textGrob("Marker")
drawables <- list(g, grid::gTree(children = grid::gList(g)), ggplot2::ggplotGrob(p))
for (drawable in drawables) {
  stopifnot(
    identical(thisplot::normalize_drawable(drawable), drawable),
    identical(thisplot::normalize_drawable(list(list(drawable), g)), drawable)
  )
}
stopifnot(
  inherits(thisplot::normalize_drawable(p), "gtable"),
  inherits(thisplot::normalize_drawable(patchwork::wrap_plots(p, p)), "gtable"),
  inherits(thisplot::normalize_drawable(list(NULL, g)), "null")
)
