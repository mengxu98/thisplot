#' @title Default plot theme
#'
#' @md
#' @param aspect.ratio Aspect ratio of the panel.
#' @param base_size Base font size
#' @param ... Additional parameters to other functions.
#' @return A ggplot2 theme object (class `theme`, `gg`).
#'
#' @export
#'
#' @examples
#' p <- ggplot2::ggplot(
#'   data = mtcars,
#'   ggplot2::aes(x = wt, y = mpg, colour = factor(cyl))
#' ) +
#'   ggplot2::geom_point()
#' p + theme_this()
theme_this <- function(
  aspect.ratio = NULL,
  base_size = 12,
  ...
) {
  text_size_scale <- base_size / 12
  args1 <- list(
    aspect.ratio = aspect.ratio,
    text = element_text(
      size = 12 * text_size_scale,
      color = "black"
    ),
    plot.title = element_text(
      size = 14 * text_size_scale,
      colour = "black",
      vjust = 1
    ),
    plot.subtitle = element_text(
      size = 13 * text_size_scale,
      hjust = 0,
      margin = margin(b = 3)
    ),
    plot.background = element_rect(
      fill = "white",
      color = "white"
    ),
    axis.line = element_blank(),
    axis.title = element_text(
      size = 13 * text_size_scale,
      colour = "black"
    ),
    axis.text = element_text(
      size = 12 * text_size_scale,
      colour = "black"
    ),
    strip.text = element_text(
      size = 12.5 * text_size_scale,
      colour = "black",
      hjust = 0.5,
      margin = margin(3, 3, 3, 3)
    ),
    strip.background = element_rect(
      fill = "transparent",
      linetype = 0
    ),
    strip.switch.pad.grid = grid::unit(-1, "pt"),
    strip.switch.pad.wrap = grid::unit(-1, "pt"),
    strip.placement = "outside",
    legend.title = element_text(
      size = 12 * text_size_scale,
      colour = "black",
      hjust = 0
    ),
    legend.text = element_text(
      size = 11 * text_size_scale,
      colour = "black"
    ),
    legend.key = element_rect(
      fill = "transparent",
      color = "transparent"
    ),
    legend.key.size = grid::unit(10, "pt"),
    legend.background = element_blank(),
    panel.background = element_rect(
      fill = "white",
      color = "white"
    ),
    panel.border = element_rect(
      fill = "transparent",
      colour = "black",
      linewidth = 1
    )
  )
  args2 <- as.list(match.call())[-1]
  call_envir <- parent.frame(1)
  args2 <- lapply(
    args2,
    function(arg) {
      if (is.symbol(arg)) {
        eval(arg, envir = call_envir)
      } else if (is.call(arg)) {
        eval(arg, envir = call_envir)
      } else {
        arg
      }
    }
  )
  for (n in names(args2)) {
    args1[[n]] <- args2[[n]]
  }
  args <- args1[names(args1) %in% methods::formalArgs(theme)]
  out <- do.call(
    what = theme,
    args = args
  )
  return(out)
}

#' @keywords internal
GuideAxisAutoCap <- ggplot2::ggproto(
  "GuideAxisAutoCap",
  ggplot2::GuideAxis,
  train = function(self, params = self$params, scale, aesthetic = NULL, ...) {
    is_discrete <- isTRUE(scale$is_discrete())
    params$.is_discrete <- is_discrete
    if (is_discrete) {
      params$cap <- params$discrete_cap %||% "none"
    }
    trained <- ggplot2::ggproto_parent(ggplot2::GuideAxis, self)$train(
      params = params,
      scale = scale,
      aesthetic = aesthetic,
      ...
    )
    if (is.null(trained)) {
      return(NULL)
    }
    key <- trained$key
    if (!is.null(key) && nrow(key) < 2L && !identical(trained$cap, "none")) {
      params$cap <- "none"
      trained <- ggplot2::ggproto_parent(ggplot2::GuideAxis, self)$train(
        params = params,
        scale = scale,
        aesthetic = aesthetic,
        ...
      )
    }
    trained
  },
  override_elements = function(self, params, elements, theme) {
    if (
      isTRUE(params$.is_discrete) && identical(params$discrete_axis, "none")
    ) {
      elements$line <- ggplot2::element_blank()
      elements$ticks <- ggplot2::element_blank()
      elements$minor <- ggplot2::element_blank()
    }
    ggplot2::ggproto_parent(ggplot2::GuideAxis, self)$override_elements(
      params = params,
      elements = elements,
      theme = theme
    )
  }
)

#' @keywords internal
guide_axis_autocap <- function(
  cap = "both",
  discrete_cap = "none",
  discrete_axis = "line",
  ...
) {
  g <- ggplot2::guide_axis(cap = cap, ...)
  ggplot2::ggproto(
    NULL,
    GuideAxisAutoCap,
    params = c(
      g$params,
      list(
        discrete_cap = discrete_cap,
        discrete_axis = discrete_axis
      )
    )
  )
}

#' @keywords internal
enclose_continuous_scale <- function(scale, n_breaks = 5L) {
  if (
    is.null(scale) || isTRUE(scale$is_discrete()) || isTRUE(scale$is_empty())
  ) {
    return(invisible(NULL))
  }
  if (
    !inherits(scale, "ScaleContinuousPosition") ||
      inherits(scale, c("ScaleContinuousDate", "ScaleContinuousDatetime"))
  ) {
    return(invisible(NULL))
  }
  trans <- scale$get_transformation()
  if (!identical(trans$name, "identity")) {
    return(invisible(NULL))
  }
  if (!is.null(scale$limits) || !inherits(scale$breaks, "waiver")) {
    return(invisible(NULL))
  }
  r <- scale$range$range
  if (is.null(r) || length(r) != 2L || any(!is.finite(r)) || diff(r) <= 0) {
    return(invisible(NULL))
  }
  target_n <- if (
    !is.null(scale$n.breaks) &&
      is.numeric(scale$n.breaks) &&
      length(scale$n.breaks) == 1L &&
      is.finite(scale$n.breaks) &&
      scale$n.breaks >= 2
  ) {
    scale$n.breaks
  } else {
    n_breaks
  }
  b <- pretty(r, n = target_n)
  if (length(b) < 2L) {
    return(invisible(NULL))
  }
  scale$limits <- range(b, r, na.rm = TRUE)
  scale$breaks <- b
  invisible(NULL)
}

#' @keywords internal
new_capped_enclose <- function(enclose = "both", n_breaks = 5L) {
  structure(
    list(enclose = enclose, n_breaks = n_breaks),
    class = "capped_enclose"
  )
}

#' @exportS3Method ggplot2::ggplot_add
ggplot_add.capped_enclose <- function(object, plot, ...) {
  old_coord <- plot$coordinates
  if (!inherits(old_coord, "CoordCartesian")) {
    return(plot)
  }
  enclose <- object$enclose
  n_breaks <- object$n_breaks

  plot$coordinates <- ggplot2::ggproto(
    NULL,
    old_coord,
    default = isTRUE(old_coord$default),
    modify_scales = function(self, scales_x, scales_y) {
      if (enclose %in% c("both", "x") && is.null(self$limits$x)) {
        lapply(scales_x, enclose_continuous_scale, n_breaks = n_breaks)
      }
      if (enclose %in% c("both", "y") && is.null(self$limits$y)) {
        lapply(scales_y, enclose_continuous_scale, n_breaks = n_breaks)
      }
      ggplot2::ggproto_parent(old_coord, self)$modify_scales(scales_x, scales_y)
    }
  )
  plot
}

#' @keywords internal
capped_palette_tokens <- function(palette = c("slate", "black")) {
  palette <- match.arg(palette)
  if (identical(palette, "slate")) {
    list(
      ink = "#142334",
      axis_color = "#6B798E",
      grid_color = "#EAEEF1",
      strip_fill = "#EAEEF1"
    )
  } else {
    list(
      ink = "black",
      axis_color = "black",
      grid_color = "#ebebeb",
      strip_fill = "#f0f0f0"
    )
  }
}

#' @title Publication theme with automatically capped detached axes
#'
#' @description
#' A clean publication-ready `ggplot2` theme featuring a slate ink/axis
#' palette, borderless facet strips, subtle major grid lines, and detached
#' bottom/left axes that automatically cap continuous scales at their outermost
#' ticks while keeping discrete axes full-length (or optionally hidden).
#'
#' When `guides = TRUE` (the default), `theme_capped()` returns a list
#' containing the `theme` object and scale-aware axis guides so continuous axes
#' are capped (`cap = "both"`) and discrete axes remain uncapped
#' (`discrete_cap = "none"`), including safe fallback on single-category or
#' single-break facets. Set `guides = FALSE` if you need a standalone `theme`
#' object (for example, to pass to [ggplot2::theme_set()]).
#'
#' @md
#' @param base_size Base font size in points. Default is `11`.
#' @param base_family Base font family. Default is `""` so graphics devices
#'   (such as [save_figure()] with `cairo_pdf(..., family = "Arial")`) control
#'   font embedding cleanly across platforms. Pass `"Arial"` explicitly when
#'   rendering directly on an Arial-capable device.
#' @param aspect.ratio Optional aspect ratio of the panel.
#' @param palette Built-in colour token preset: `"slate"` (default, deep
#'   slate ink `#142334`, slate axis `#6B798E`, light slate grid `#EAEEF1`,
#'   and borderless strip `#EAEEF1`) or `"black"`.
#' @param cap Capping behaviour for continuous axes: `"both"` (default),
#'   `"lower"`, `"upper"`, or `"none"`.
#' @param cap_x,cap_y Optional axis-specific overrides for `cap`.
#' @param discrete_cap Capping behaviour for discrete axes: `"none"` (default,
#'   keeps a full baseline for bar charts), `"both"`, `"lower"`, or `"upper"`.
#' @param discrete_axis How to draw discrete axis lines and ticks: `"line"`
#'   (default, keep baseline and ticks) or `"none"` (hide axis line and ticks
#'   automatically on any discrete axis, useful for box, dot, or forest plots).
#' @param grid Major grid line control: `TRUE` or `"both"` (default), `FALSE`
#'   or `"none"`, `"y"` (horizontal grid lines only), or `"x"` (vertical grid
#'   lines only).
#' @param ink,axis_color,grid_color,strip_fill Optional colour overrides for
#'   the selected `palette`.
#' @param axis_linewidth Line width (in `ggplot2` mm units) for axis lines and
#'   ticks. Default is `0.26` (~0.55 pt).
#' @param grid_linewidth Line width (in `ggplot2` mm units) for major grid
#'   lines. Default is `0.24` (~0.5 pt).
#' @param tick_length Tick length in points. Default is `3`.
#' @param enclose_limits Whether to automatically align unconfigured linear
#'   continuous axis limits and breaks to `pretty()` ranges so outermost capped
#'   ticks enclose all data points: `TRUE` or `"both"` (default), `FALSE` or
#'   `"none"`, `"x"`, or `"y"`. Discrete, transformed (e.g., log10), date/time,
#'   and manually configured scales are left untouched.
#' @param n_breaks Target number of major breaks used by `enclose_limits`.
#'   Default is `5`.
#' @param guides Logical; if `TRUE` (default), attach scale-aware capped axis
#'   guides (and `enclose_limits` hook). Set to `FALSE` to return a plain
#'   `ggplot2` `theme` object.
#' @param ... Additional parameters to other functions.
#'
#' @return If `guides = TRUE`, a list containing a `ggplot2` `theme` object and
#'   a `guides` specification; if `guides = FALSE`, a `ggplot2` `theme` object.
#'
#' @details Arguments in `...` are forwarded to [ggplot2::theme()].
#'
#' @export
#'
#' @examples
#'
#' # Continuous x continuous: both axes capped at outermost ticks
#' ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg, colour = factor(cyl))) +
#'   ggplot2::geom_point(size = 2.2) +
#'   theme_capped()
#'
#' # Discrete x continuous bar plot: y-axis capped, x-axis keeps full baseline
#' ggplot2::ggplot(mtcars, ggplot2::aes(factor(cyl))) +
#'   ggplot2::geom_bar(width = 0.6) +
#'   ggplot2::scale_y_continuous(expand = ggplot2::expansion(mult = c(0, 0.05))) +
#'   theme_capped(grid = "y")
#'
#' # Box plot: hide discrete axis line and ticks automatically
#' ggplot2::ggplot(mtcars, ggplot2::aes(factor(cyl), mpg)) +
#'   ggplot2::geom_boxplot(width = 0.5) +
#'   theme_capped(discrete_axis = "none", grid = "y")
theme_capped <- function(
  base_size = 11,
  base_family = "",
  aspect.ratio = NULL,
  palette = c("slate", "black"),
  cap = c("both", "lower", "upper", "none"),
  cap_x = NULL,
  cap_y = NULL,
  discrete_cap = c("none", "both", "lower", "upper"),
  discrete_axis = c("line", "none"),
  grid = TRUE,
  ink = NULL,
  axis_color = NULL,
  grid_color = NULL,
  strip_fill = NULL,
  axis_linewidth = 0.26,
  grid_linewidth = 0.24,
  tick_length = 3,
  enclose_limits = TRUE,
  n_breaks = 5,
  guides = TRUE,
  ...
) {
  palette <- match.arg(palette)
  cap <- match.arg(cap)
  cap_choices <- c("both", "lower", "upper", "none")
  cap_x <- if (is.null(cap_x)) cap else match.arg(cap_x, cap_choices)
  cap_y <- if (is.null(cap_y)) cap else match.arg(cap_y, cap_choices)
  discrete_cap <- match.arg(discrete_cap)
  discrete_axis <- match.arg(discrete_axis)

  if (
    is.logical(enclose_limits) &&
      length(enclose_limits) == 1 &&
      !is.na(enclose_limits)
  ) {
    enclose_mode <- if (isTRUE(enclose_limits)) "both" else "none"
  } else if (is.character(enclose_limits) && length(enclose_limits) == 1) {
    enclose_mode <- match.arg(enclose_limits, c("both", "x", "y", "none"))
  } else {
    thisutils::log_message(
      "{.arg enclose_limits} must be {.val TRUE}, {.val FALSE}, or one of {.val both}, {.val x}, {.val y}, {.val none}",
      message_type = "error"
    )
  }
  if (
    !is.numeric(n_breaks) ||
      length(n_breaks) != 1L ||
      !is.finite(n_breaks) ||
      n_breaks < 2
  ) {
    thisutils::log_message(
      "{.arg n_breaks} must be a finite number >= 2",
      message_type = "error"
    )
  }

  if (is.logical(grid) && length(grid) == 1 && !is.na(grid)) {
    grid_mode <- if (isTRUE(grid)) "both" else "none"
  } else if (is.character(grid) && length(grid) == 1) {
    grid_mode <- match.arg(grid, c("both", "y", "x", "none"))
  } else {
    thisutils::log_message(
      "{.arg grid} must be {.val TRUE}, {.val FALSE}, or one of {.val both}, {.val x}, {.val y}, {.val none}",
      message_type = "error"
    )
  }

  tokens <- capped_palette_tokens(palette)
  ink <- ink %||% tokens$ink
  axis_color <- axis_color %||% tokens$axis_color
  grid_color <- grid_color %||% tokens$grid_color
  strip_fill <- strip_fill %||% tokens$strip_fill

  text_size_scale <- base_size / 11
  grid_line <- ggplot2::element_line(
    colour = grid_color,
    linewidth = grid_linewidth
  )
  grid_major <- if (identical(grid_mode, "both")) {
    grid_line
  } else {
    ggplot2::element_blank()
  }
  grid_major_x <- if (identical(grid_mode, "x")) {
    grid_line
  } else if (identical(grid_mode, "y")) {
    ggplot2::element_blank()
  } else {
    NULL
  }
  grid_major_y <- if (identical(grid_mode, "y")) {
    grid_line
  } else if (identical(grid_mode, "x")) {
    ggplot2::element_blank()
  } else {
    NULL
  }

  args1 <- list(
    aspect.ratio = aspect.ratio,
    text = ggplot2::element_text(
      size = 11 * text_size_scale,
      colour = ink,
      family = base_family
    ),
    plot.title = ggplot2::element_text(
      size = 11.5 * text_size_scale,
      colour = ink,
      face = "plain",
      hjust = 0,
      margin = ggplot2::margin(b = 4)
    ),
    plot.subtitle = ggplot2::element_text(
      size = 10 * text_size_scale,
      colour = axis_color,
      hjust = 0,
      margin = ggplot2::margin(b = 4)
    ),
    plot.background = ggplot2::element_rect(
      fill = "white",
      colour = NA
    ),
    panel.background = ggplot2::element_rect(
      fill = "white",
      colour = NA
    ),
    panel.border = ggplot2::element_blank(),
    panel.grid.major = grid_major,
    panel.grid.major.x = grid_major_x,
    panel.grid.major.y = grid_major_y,
    panel.grid.minor = ggplot2::element_blank(),
    axis.line = ggplot2::element_line(
      colour = axis_color,
      linewidth = axis_linewidth,
      lineend = "square"
    ),
    axis.ticks = ggplot2::element_line(
      colour = axis_color,
      linewidth = axis_linewidth
    ),
    axis.ticks.length = grid::unit(tick_length, "pt"),
    axis.title = ggplot2::element_text(
      size = 10.5 * text_size_scale,
      colour = ink
    ),
    axis.title.x = ggplot2::element_text(
      margin = ggplot2::margin(t = 4)
    ),
    axis.title.y = ggplot2::element_text(
      margin = ggplot2::margin(r = 4)
    ),
    axis.text = ggplot2::element_text(
      size = 9.5 * text_size_scale,
      colour = ink
    ),
    strip.background = ggplot2::element_rect(
      fill = strip_fill,
      colour = NA
    ),
    strip.text = ggplot2::element_text(
      size = 10 * text_size_scale,
      colour = ink,
      hjust = 0.5,
      margin = ggplot2::margin(3, 5, 3, 5)
    ),
    strip.switch.pad.grid = grid::unit(0, "pt"),
    strip.switch.pad.wrap = grid::unit(0, "pt"),
    legend.background = ggplot2::element_blank(),
    legend.key = ggplot2::element_rect(
      fill = "transparent",
      colour = NA
    ),
    legend.key.size = grid::unit(9, "pt"),
    legend.title = ggplot2::element_text(
      size = 10 * text_size_scale,
      colour = ink,
      hjust = 0
    ),
    legend.text = ggplot2::element_text(
      size = 9 * text_size_scale,
      colour = ink
    )
  )

  dots <- list(...)
  for (n in names(dots)) {
    args1[[n]] <- dots[[n]]
  }
  args1 <- args1[!vapply(args1, is.null, logical(1))]
  args <- args1[names(args1) %in% methods::formalArgs(ggplot2::theme)]
  th <- do.call(what = ggplot2::theme, args = args)

  if (!isTRUE(guides)) {
    return(th)
  }

  out <- list(
    th,
    ggplot2::guides(
      x = guide_axis_autocap(
        cap = cap_x,
        discrete_cap = discrete_cap,
        discrete_axis = discrete_axis
      ),
      y = guide_axis_autocap(
        cap = cap_y,
        discrete_cap = discrete_cap,
        discrete_axis = discrete_axis
      )
    )
  )
  if (!identical(enclose_mode, "none")) {
    out <- c(
      out,
      list(new_capped_enclose(enclose = enclose_mode, n_breaks = n_breaks))
    )
  }
  out
}

#' @title Blank theme
#'
#' @description This function creates a theme with all elements blank except for axis lines and labels.
#' It can optionally add coordinate axes in the plot.
#'
#' @md
#' @param add_coord Whether to add coordinate arrows. Default is `TRUE`.
#' @param xlen_npc The length of the x-axis arrow in `"snpc"` (square normalized
#'   parent coordinates, scaled by the shorter panel dimension so equal
#'   `xlen_npc` and `ylen_npc` always draw equal-length axes regardless of
#'   aspect ratio). Default is `0.15`.
#' @param ylen_npc The length of the y-axis arrow in `"snpc"`. Default is `0.15`.
#' @param xlab The label of the x-axis.
#' @param ylab The label of the y-axis.
#' @param lab_size The size of the axis labels. Default is `12`.
#' @param lwd Line width of the coordinate axes in grid `lwd` units.
#'   Default is `1`.
#' @param arrow_length Length of the coordinate arrow heads in `"snpc"`.
#'   Default is `0.025`.
#' @param arrow_type Arrow head style passed to [grid::arrow()]: `"closed"`
#'   (default) or `"open"`.
#' @param line_color Colour of the coordinate axes. Default is `"black"`.
#' @param label_color Colour of the axis labels (`xlab`, `ylab`). Defaults to
#'   `line_color` when `NULL`.
#' @param ... Additional parameters to other functions.
#' @return A list containing ggplot2 theme objects and annotation objects.
#' If `add_coord` is `TRUE`, returns a list with coordinate arrows;
#' otherwise returns a list with theme only.
#'
#' @export
#'
#' @examples
#' p <- ggplot2::ggplot(mtcars, ggplot2::aes(x = wt, y = mpg, colour = factor(cyl))) +
#'   ggplot2::geom_point()
#' p + theme_blank()
#' p + theme_blank(xlab = "x-axis", ylab = "y-axis")
theme_blank <- function(
  add_coord = TRUE,
  xlen_npc = 0.15,
  ylen_npc = 0.15,
  xlab = "",
  ylab = "",
  lab_size = 12,
  lwd = 1,
  arrow_length = 0.025,
  arrow_type = c("closed", "open"),
  line_color = "black",
  label_color = NULL,
  ...
) {
  arrow_type <- match.arg(arrow_type)
  label_col <- label_color %||% line_color
  args1 <- list(
    panel.border = element_blank(),
    panel.grid = element_blank(),
    axis.title = element_blank(),
    axis.line = element_blank(),
    axis.ticks = element_blank(),
    axis.text = element_blank(),
    legend.background = element_blank(),
    legend.box.margin = margin(0, 0, 0, 0),
    legend.margin = margin(0, 0, 0, 0),
    legend.key.size = grid::unit(10, "pt"),
    plot.margin = margin(
      lab_size + 10,
      lab_size + 10,
      lab_size + 10,
      lab_size + 10,
      unit = "points"
    )
  )
  args2 <- as.list(match.call())[-1]
  call_envir <- parent.frame(1)
  args2 <- lapply(
    args2,
    function(arg) {
      if (is.symbol(arg)) {
        eval(arg, envir = call_envir)
      } else if (is.call(arg)) {
        eval(arg, envir = call_envir)
      } else {
        arg
      }
    }
  )
  for (n in names(args2)) {
    args1[[n]] <- args2[[n]]
  }
  args <- args1[names(args1) %in% methods::formalArgs(theme)]
  out <- do.call(
    what = theme,
    args = args
  )
  if (isTRUE(add_coord)) {
    coord_gp <- grid::gpar(
      lwd = lwd,
      col = line_color,
      fill = line_color,
      lineend = "square"
    )
    coord_arrow <- grid::arrow(
      angle = 25,
      length = grid::unit(arrow_length, "snpc"),
      type = arrow_type
    )
    g <- grid::grobTree(
      grid::gList(
        grid::linesGrob(
          x = grid::unit(c(0, xlen_npc), "snpc"),
          y = grid::unit(c(0, 0), "snpc"),
          arrow = coord_arrow,
          gp = coord_gp
        ),
        grid::textGrob(
          label = xlab,
          x = grid::unit(0, "snpc"),
          y = grid::unit(-4, "pt"),
          vjust = 1,
          hjust = 0,
          gp = grid::gpar(fontsize = lab_size, col = label_col)
        ),
        grid::linesGrob(
          x = grid::unit(c(0, 0), "snpc"),
          y = grid::unit(c(0, ylen_npc), "snpc"),
          arrow = coord_arrow,
          gp = coord_gp
        ),
        grid::textGrob(
          label = ylab,
          x = grid::unit(-5, "pt"),
          y = grid::unit(0, "snpc"),
          vjust = 0,
          hjust = 0,
          rot = 90,
          gp = grid::gpar(fontsize = lab_size, col = label_col)
        )
      )
    )
    return(list(
      list(ggplot2::annotation_custom(g)),
      list(theme_this() + out),
      list(ggplot2::coord_cartesian(clip = "off"))
    ))
  } else {
    return(list(
      list(theme_this() + out)
    ))
  }
}

#' @title Remove the legend
#'
#' @md
#'
#' @return A ggplot2 theme object.
#' @export
#'
#' @examples
#' ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg, colour = factor(cyl))) +
#'   ggplot2::geom_point() +
#'   no_legend()
no_legend <- function() {
  theme(legend.position = "none")
}

#' @title Remove plot margins
#'
#' @md
#'
#' @return A ggplot2 theme object.
#' @export
#'
#' @examples
#' ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
#'   ggplot2::geom_point() +
#'   no_margin()
no_margin <- function() {
  theme(plot.margin = margin(0, 0, 0, 0, unit = "lines"))
}

#' @title Remove x-axis text and ticks
#'
#' @md
#'
#' @return A ggplot2 theme object.
#' @export
#'
#' @examples
#' ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
#'   ggplot2::geom_point() +
#'   no_x_text()
no_x_text <- function() {
  theme(
    axis.text.x = element_blank(),
    axis.ticks.x = element_blank()
  )
}

#' @title Remove y-axis text and ticks
#'
#' @md
#'
#' @return A ggplot2 theme object.
#' @export
#'
#' @examples
#' ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
#'   ggplot2::geom_point() +
#'   no_y_text()
no_y_text <- function() {
  theme(
    axis.text.y = element_blank(),
    axis.ticks.y = element_blank()
  )
}
