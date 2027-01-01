test_that("streamline colour does not alter taper or add a foreground arrow", {
  skip_if_not_installed("metR")
  grid <- rbind(1:12, 1:12)
  field <- array(rep(c(1, 0.2), 144), c(2, 12, 12))
  build <- function(color, width = c(0.2, 0.7)) {
    layers <- streamline_layers(
      grid,
      field,
      n = 5,
      linewidth = width,
      color = color,
      arrow.color = "red"
    )
    expect_null(layers[[2]]$geom_params$arrow)
    expect_false(is.null(layers[[3]]$geom_params$arrow))
    withr::with_seed(11, ggplot2::ggplot_build(ggplot2::ggplot() + layers)$data)
  }

  fixed <- build("black")
  magnitude <- build(NULL)
  columns <- c("x", "y", "linewidth")
  expect_identical(fixed[[2]][columns], magnitude[[2]][columns])
  expect_equal(range(fixed[[2]]$linewidth), c(0.2, 0.7))
  expect_identical(unique(fixed[[2]]$colour), "black")
  expect_identical(unique(fixed[[3]]$colour), "red")
  expect_equal(unique(build("black", 0.35)[[2]]$linewidth), 0.35)
})
