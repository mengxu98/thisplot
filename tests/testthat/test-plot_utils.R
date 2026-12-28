test_that("combine_plot_list, plot_colorbar, and adjust_unclipped_border work cleanly", {
  g_vert <- plot_colorbar()
  g_horiz <- plot_colorbar(horizontal = TRUE)
  expect_s3_class(g_vert, "GuideColourbar")
  expect_s3_class(g_horiz, "GuideColourbar")

  p1 <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg, colour = hp)) +
    ggplot2::geom_point() +
    ggplot2::scale_colour_viridis_c(guide = g_vert) +
    theme_this()
  p2 <- ggplot2::ggplot(mtcars, ggplot2::aes(disp, mpg)) +
    ggplot2::geom_point() +
    theme_this()

  expect_null(combine_plot_list(list(), combine = TRUE))
  expect_s3_class(combine_plot_list(list(p1), combine = TRUE), "ggplot")
  expect_s3_class(combine_plot_list(list(p1, p2), combine = TRUE), "patchwork")
  expect_identical(length(combine_plot_list(list(p1, p2), combine = FALSE)), 2L)

  cb_v <- g_vert$params$theme
  cb_h <- g_horiz$params$theme
  expect_equal(cb_v$legend.key.size, grid::unit(4, "mm"))
  expect_equal(cb_h$legend.key.width, grid::unit(36, "mm"))
  expect_equal(cb_h$legend.key.height, grid::unit(4, "mm"))

  adjusted <- adjust_unclipped_border(p2)
  expect_equal(adjusted$theme$panel.border$linewidth, 0.5)

  p_multi <- p2 + ggplot2::geom_line(linewidth = 0.5)
  expect_true(all(c("disp", "mpg") %in% get_vars(p_multi, verbose = FALSE)))
})
