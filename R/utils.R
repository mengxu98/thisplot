#' @title Get used vars in a ggplot object
#'
#' @md
#' @inheritParams thisutils::log_message
#' @param p A `ggplot` object.
#' @param reverse Whether to return unused vars.
#' Default is `FALSE`.
#'
#' @return A character vector of variable names.
#' If `reverse` is `FALSE`, returns used variables;
#' if `TRUE`, returns unused variables.
#'
#' @export
#' @examples
#' p <- ggplot2::ggplot(
#'   data = mtcars,
#'   ggplot2::aes(x = mpg, y = wt, colour = cyl)
#' ) +
#'   ggplot2::geom_point()
#' get_vars(p)
#' get_vars(p, reverse = TRUE)
get_vars <- function(
  p,
  reverse = FALSE,
  verbose = TRUE
) {
  mappings <- c(
    as.character(p$mapping),
    unlist(
      lapply(p$layers, function(x) as.character(x$mapping))
    ),
    unlist(
      lapply(p$layers, function(x) names(x$aes_params))
    ),
    names(
      p$facet$params$facets
    ),
    names(p$facet$params$rows),
    names(p$facet$params$cols)
  )
  vars <- unique(
    unlist(
      strsplit(
        gsub(
          "[~\\[\\]\\\"\\(\\)]",
          " ",
          unique(mappings),
          perl = TRUE
        ),
        " "
      )
    )
  )
  expressions <- c(
    as.list(p$mapping),
    unlist(
      lapply(p$layers, function(layer) as.list(layer$mapping)),
      recursive = FALSE
    ),
    as.list(p$facet$params$facets),
    as.list(p$facet$params$rows),
    as.list(p$facet$params$cols)
  )
  vars <- unique(c(vars, unlist(lapply(expressions, all.vars))))
  vars_used <- intersect(
    unique(
      c(
        colnames(p$data),
        unlist(lapply(p$layers, function(x) colnames(x$data)))
      )
    ),
    vars
  )

  vars_notused <- setdiff(colnames(p$data), vars_used)
  log_message(
    "vars_used: {.val {vars_used}}\n",
    "vars_notused: {.val {vars_notused}}",
    verbose = verbose
  )
  if (reverse) {
    return(vars_notused)
  } else {
    return(vars_used)
  }
}

#' @title Build a patchwork gtable
#'
#' @description
#' Build a gtable from a patchwork object by arranging multiple plots
#' according to the layout specification.
#'
#' @md
#' @param x A patchwork object.
#' @param guides How to handle guides.
#' Default is `"auto"`.
#' @param table_rows The number of rows in the table grid.
#' Default is `18`.
#' @param table_cols The number of columns in the table grid.
#' Default is `15`.
#' @param panel_row The row index for panels.
#' Default is `10`.
#' @param panel_col The column index for panels.
#' Default is `8`.
#'
#' @return A gtable object.
#'
#' @export
build_patchwork <- function(
  x,
  guides = "auto",
  table_rows = 18,
  table_cols = 15,
  panel_row = 10,
  panel_col = 8
) {
  default_layout <- get_namespace_fun("patchwork", "default_layout")
  patchwork_ns <- asNamespace("patchwork")
  table_defaults <- vapply(
    c("TABLE_ROWS", "TABLE_COLS", "PANEL_ROW", "PANEL_COL"),
    function(name) {
      value <- tryCatch(
        get(name, envir = patchwork_ns),
        error = function(e) NA_real_
      )
      as.numeric(value)
    },
    numeric(1)
  )
  if (all(!is.na(table_defaults))) {
    if (
      !identical(
        as.numeric(c(table_rows, table_cols, panel_row, panel_col)),
        unname(table_defaults)
      )
    ) {
      log_message(
        "{.arg table_rows}, {.arg table_cols}, {.arg panel_row} and {.arg panel_col} are set by patchwork and cannot be overridden",
        message_type = "warning"
      )
    }
    table_rows <- table_defaults[[1]]
    table_cols <- table_defaults[[2]]
    panel_row <- table_defaults[[3]]
    panel_col <- table_defaults[[4]]
  }
  if (length(tryCatch(x$plots, error = function(e) NULL)) == 0) {
    get_patches_fun <- tryCatch(
      get_namespace_fun("patchwork", "get_patches"),
      error = function(e) NULL
    )
    if (!is.null(get_patches_fun)) {
      x <- get_patches_fun(x)
    }
  }
  x$layout <- utils::modifyList(
    default_layout,
    x$layout[!vapply(x$layout, is.null, logical(1))]
  )

  if (guides == "collect" && x$layout$guides != "keep") {
    guides <- "collect"
  } else {
    guides <- x$layout$guides
  }
  plot_table_fun <- get_namespace_fun(
    "patchwork",
    "plot_table"
  )
  gt <- lapply(
    x$plots,
    plot_table_fun,
    guides = guides
  )
  fixed_asp <- vapply(
    gt,
    function(x) isTRUE(x$respect),
    logical(1)
  )
  guide_grobs <- unlist(
    lapply(gt, `[[`, "collected_guides"),
    recursive = FALSE
  )
  simplify_gt_fun <- get_namespace_fun(
    "patchwork",
    "simplify_gt"
  )
  gt <- lapply(
    gt,
    simplify_gt_fun
  )
  add_insets_fun <- get_namespace_fun(
    "patchwork",
    "add_insets"
  )
  gt <- add_insets_fun(gt)
  if (is.null(x$layout$design)) {
    if (
      is.null(x$layout$ncol) &&
        !is.null(x$layout$widths) &&
        length(x$layout$widths) > 1
    ) {
      x$layout$ncol <- length(x$layout$widths)
    }
    if (
      is.null(x$layout$nrow) &&
        !is.null(x$layout$heights) &&
        length(x$layout$heights) > 1
    ) {
      x$layout$nrow <- length(x$layout$heights)
    }
    dims <- ggplot2::wrap_dims(
      length(gt),
      nrow = x$layout$nrow,
      ncol = x$layout$ncol
    )
    create_design_fun <- get_namespace_fun(
      "patchwork",
      "create_design"
    )
    x$layout$design <- create_design_fun(
      dims[2],
      dims[1],
      isTRUE(x$layout$byrow)
    )
  } else {
    dims <- c(
      max(x$layout$design$b),
      max(x$layout$design$r)
    )
  }

  gt_new <- gtable::gtable(
    grid::unit(rep(0, table_cols * dims[2]), "null"),
    grid::unit(rep(0, table_rows * dims[1]), "null")
  )
  design <- as.data.frame(unclass(x$layout$design))
  if (nrow(design) < length(gt)) {
    log_message(
      "Too few patch areas to hold all plots. Dropping plots",
      message_type = "warning"
    )
    gt <- gt[seq_len(nrow(design))]
    fixed_asp <- fixed_asp[seq_len(nrow(design))]
  } else {
    design <- design[seq_along(gt), ]
  }
  if (any(design$t < 1)) {
    design$t[design$t < 1] <- 1
  }
  if (any(design$l < 1)) {
    design$l[design$l < 1] <- 1
  }
  if (any(design$b > dims[1])) {
    design$b[design$b > dims[1]] <- dims[1]
  }
  if (any(design$r > dims[2])) {
    design$r[design$r > dims[2]] <- dims[2]
  }
  max_z <- lapply(gt, function(x) max(x$layout$z))
  max_z <- c(0, cumsum(max_z))
  gt_new$layout <- do.call(
    rbind,
    lapply(
      seq_along(gt),
      function(i) {
        loc <- design[i, ]
        lay <- gt[[i]]$layout
        lay$z <- lay$z + ifelse(lay$name == "background", 0, max_z[i])
        lay$t <- lay$t +
          ifelse(
            lay$t <= panel_row,
            (loc$t - 1) * table_rows,
            (loc$b - 1) * table_rows
          )
        lay$l <- lay$l +
          ifelse(
            lay$l <= panel_col,
            (loc$l - 1) * table_cols,
            (loc$r - 1) * table_cols
          )
        lay$b <- lay$b +
          ifelse(
            lay$b < panel_row,
            (loc$t - 1) * table_rows,
            (loc$b - 1) * table_rows
          )
        lay$r <- lay$r +
          ifelse(
            lay$r < panel_col,
            (loc$l - 1) * table_cols,
            (loc$r - 1) * table_cols
          )
        lay$z <- lay$z + ifelse(lay$name == "background", 0, max_z[i])
        lay$name <- paste0(lay$name, "-", i)
        lay
      }
    )
  )
  table_dims_fun <- get_namespace_fun("patchwork", "table_dims")
  table_dimensions <- table_dims_fun(
    lapply(gt, `[[`, "widths"),
    lapply(gt, `[[`, "heights"),
    design,
    dims[2],
    dims[1]
  )
  set_grob_sizes_fun <- get_namespace_fun("patchwork", "set_grob_sizes")
  gt_new$grobs <- set_grob_sizes_fun(
    gt,
    table_dimensions$widths,
    table_dimensions$heights,
    design
  )
  gt_new$widths <- table_dimensions$widths
  gt_new$heights <- table_dimensions$heights
  widths <- rep(x$layout$widths, length.out = dims[2])
  heights <- rep(x$layout$heights, length.out = dims[1])
  set_panel_dimensions_fun <- get_namespace_fun(
    "patchwork",
    "set_panel_dimensions"
  )
  gt_new <- set_panel_dimensions_fun(
    gt_new,
    gt,
    widths,
    heights,
    fixed_asp,
    design
  )
  if (x$layout$guides == "collect") {
    collapse_guides_fun <- get_namespace_fun("patchwork", "collapse_guides")
    guide_grobs <- collapse_guides_fun(guide_grobs)
    if (length(guide_grobs) != 0) {
      theme <- x$annotation$theme
      if (!attr(theme, "complete")) {
        theme <- ggplot2::theme_get() + theme
      }
      position <- theme$legend.position %||% "right"
      if (length(position) == 2) {
        log_message(
          "Manual legend position not possible for collected guides. Defaulting to 'right'",
          message_type = "warning"
        )
        position <- "right"
      }
      assemble_guides_fun <- get_namespace_fun(
        "patchwork",
        "assemble_guides"
      )
      guide_grobs <- assemble_guides_fun(guide_grobs, position, theme)
      attach_guides_fun <- get_namespace_fun(
        "patchwork",
        "attach_guides"
      )
      gt_new <- attach_guides_fun(gt_new, guide_grobs, position, theme)
    }
  } else {
    gt_new$collected_guides <- guide_grobs
  }

  axes <- x$layout$axes %||% default_layout$axes
  if (axes %in% c("collect", "collect_x", "collect_y")) {
    collect_axes_fun <- get_namespace_fun("patchwork", "collect_axes")
    if (axes != "collect_y") {
      gt_new <- collect_axes_fun(gt_new, "x")
    }
    if (axes != "collect_x") gt_new <- collect_axes_fun(gt_new, "y")
  }
  titles <- x$layout$axis_titles %||% default_layout$axis_titles
  if (titles %in% c("collect", "collect_x", "collect_y")) {
    collect_titles_fun <- get_namespace_fun("patchwork", "collect_axis_titles")
    if (titles != "collect_y") {
      gt_new <- collect_titles_fun(gt_new, "x", merge = TRUE)
    }
    if (titles != "collect_x") {
      gt_new <- collect_titles_fun(gt_new, "y", merge = TRUE)
    }
  }
  gt_new <- gtable::gtable_add_grob(
    gt_new,
    ggplot2::zeroGrob(),
    t = panel_row,
    l = panel_col,
    b = panel_row + table_rows * (dims[1] - 1),
    r = panel_col + table_cols * (dims[2] - 1),
    z = -1,
    name = "panel-area"
  )

  class(gt_new) <- c("gtable_patchwork", class(gt_new))
  gt_new
}

#' @title Convert a patchwork object to a grob
#'
#' @description
#' Convert a patchwork object to a gtable grob by processing annotations
#' and building the patchwork layout.
#'
#' @md
#' @param x A patchwork object.
#' @param ... Additional parameters to other functions.
#' @return A gtable object.
#'
#' @export
patchwork_grob <- function(x, ...) {
  annotation <- utils::modifyList(
    get_namespace_fun("patchwork", "default_annotation"),
    x$patches$annotation[!vapply(x$patches$annotation, is.null, logical(1))]
  )
  recurse_tags_fun <- get_namespace_fun("patchwork", "recurse_tags")
  x <- recurse_tags_fun(
    x,
    annotation$tag_levels,
    annotation$tag_prefix,
    annotation$tag_suffix,
    annotation$tag_sep
  )$patches
  get_patches_fun <- get_namespace_fun("patchwork", "get_patches")
  plot <- get_patches_fun(x)
  gtable <- build_patchwork(plot)
  annotate_table_fun <- get_namespace_fun("patchwork", "annotate_table")
  gtable <- annotate_table_fun(gtable, annotation)
  class(gtable) <- setdiff(class(gtable), "gtable_patchwork")
  gtable
}

#' @title Convert a plot object to a grob
#'
#' @description
#' Convert various plot objects (gList, patchwork, ggplot) to a grob object.
#'
#' @md
#' @param plot A plot object (gList, patchwork, or ggplot).
#' @param ... Additional parameters to other functions.
#' @return A grob object.
#'
#' @export
as_grob <- function(plot, ...) {
  if (inherits(plot, "gList")) {
    grid::grobTree(plot)
  } else if (inherits(plot, "patchwork")) {
    patchwork_grob(plot, ...)
  } else if (inherits(plot, "ggplot")) {
    ggplot2::ggplotGrob(plot)
  } else {
    log_message(
      "Cannot convert object of {.cls {class(plot)}} into a grob",
      message_type = "warning"
    )
  }
}

#' @title Convert a plot object to a gtable
#'
#' @description
#' Convert various plot objects (gtable, grob, patchwork, ggplot) to a gtable object.
#'
#' @md
#' @param plot A plot object (gtable, grob, patchwork, or ggplot).
#' @param ... Additional parameters to other functions.
#' @return A gtable object.
#'
#' @export
as_gtable <- function(plot, ...) {
  if (!inherits(plot, c("gtable", "grob"))) {
    plot <- as_grob(plot, ...)
  }
  if (inherits(plot, "gtable")) {
    return(plot)
  }
  if (inherits(plot, "grob")) {
    u <- grid::unit(1, "null")
    gt <- gtable::gtable_col(NULL, list(plot), u, u)
    gt$layout$clip <- "inherit"
    return(gt)
  }
  log_message(
    "Cannot convert object of {.cls {class(plot)}} into a gtable",
    message_type = "warning"
  )
  return(NULL)
}

#' @title Extract legend from a plot
#'
#' @description
#' Extract the legend grob from a plot object. ggplot2 3.5+ places legends in
#' `guide-box-left` / `right` / `top` / `bottom` / `inside` slots; unused slots
#' are empty `zeroGrob`s. This helper returns the first non-empty legend, or
#' the legend at `position` when that argument is set.
#'
#' @md
#' @param plot A plot object.
#' @param position Optional legend position to extract. One of `"left"`,
#'   `"right"`, `"top"`, `"bottom"`, or `"inside"`. Default is `NULL`, which
#'   returns the first non-empty legend grob.
#'
#' @return The legend grob, or `NULL` if the plot has no legend.
#'
#' @export
#'
#' @examples
#' p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg, colour = factor(cyl))) +
#'   ggplot2::geom_point()
#' get_legend(p)
#' get_legend(p + ggplot2::theme(legend.position = "bottom"), position = "bottom")
get_legend <- function(plot, position = NULL) {
  plot <- as_gtable(plot)
  if (is.null(plot) || is.null(plot$layout) || is.null(plot$grobs)) {
    return(NULL)
  }
  grob_names <- plot$layout$name
  grobs <- plot$grobs
  if (is.null(position)) {
    name_hit <- grepl("^guide-box", grob_names)
  } else {
    position <- match.arg(
      position,
      c("left", "right", "top", "bottom", "inside")
    )
    name_hit <- grob_names %in%
      c(
        paste0("guide-box-", position),
        "guide-box"
      )
  }
  grob_hit <- vapply(
    grobs,
    function(g) identical(g$name, "guide-box"),
    logical(1)
  )
  if (length(grob_hit) < length(name_hit)) {
    grob_hit <- c(grob_hit, rep(FALSE, length(name_hit) - length(grob_hit)))
  }
  candidates <- which(name_hit | grob_hit[seq_along(name_hit)])
  nonempty <- vapply(
    candidates,
    function(i) {
      g <- grobs[[i]]
      !is.null(g) && !inherits(g, "zeroGrob")
    },
    logical(1)
  )
  candidates <- candidates[nonempty]
  if (!length(candidates)) {
    return(NULL)
  }
  grobs[[candidates[[1]]]]
}

#' @title Add a grob to a gtable
#'
#' @description
#' Add a grob to a gtable at a specified position (top, bottom, left, or right).
#'
#' @md
#' @param gtable A gtable object.
#' @param grob A grob or gtable object to add.
#' @param position The position to add the grob.
#' One of `"top"`, `"bottom"`, `"left"`, `"right"`, or `"none"`.
#' @param space The space to allocate for the grob.
#' If `NULL`, will be calculated automatically.
#' @param clip The clipping mode.
#' Default is `"on"`.
#'
#' @return A gtable object with the grob added.
#'
#' @export
add_grob <- function(
  gtable,
  grob,
  position = c("top", "bottom", "left", "right", "none"),
  space = NULL,
  clip = "on"
) {
  position <- match.arg(position)
  if (position == "none" || is.null(grob)) {
    return(gtable)
  }

  if (is.null(space)) {
    if (gtable::is.gtable(grob)) {
      if (position %in% c("top", "bottom")) {
        space <- sum(grob$heights)
      } else {
        space <- sum(grob$widths)
      }
    } else if (grid::is.grob(grob)) {
      if (position %in% c("top", "bottom")) {
        space <- grid::grobHeight(grob)
      } else {
        space <- grid::grobWidth(grob)
      }
    }
  }

  if (position == "top") {
    gtable <- gtable::gtable_add_rows(
      gtable,
      space,
      0
    )
    gtable <- gtable::gtable_add_grob(
      gtable,
      grob,
      t = 1,
      l = mean(
        gtable$layout[grepl(pattern = "panel", x = gtable$layout$name), "l"]
      ),
      clip = clip
    )
  }
  if (position == "bottom") {
    gtable <- gtable::gtable_add_rows(
      gtable,
      space,
      -1
    )
    gtable <- gtable::gtable_add_grob(
      gtable,
      grob,
      t = dim(gtable)[1],
      l = mean(
        gtable$layout[grepl(pattern = "panel", x = gtable$layout$name), "l"]
      ),
      clip = clip
    )
  }
  if (position == "left") {
    gtable <- gtable::gtable_add_cols(
      gtable,
      space,
      0
    )
    gtable <- gtable::gtable_add_grob(
      gtable,
      grob,
      t = mean(
        gtable$layout[grep("panel", gtable$layout$name), "t"]
      ),
      l = 1,
      clip = clip
    )
  }
  if (position == "right") {
    gtable <- gtable::gtable_add_cols(
      gtable,
      space,
      -1
    )
    gtable <- gtable::gtable_add_grob(
      gtable,
      grob,
      t = mean(
        gtable$layout[grep("panel", gtable$layout$name), "t"]
      ),
      l = dim(gtable)[2],
      clip = clip
    )
  }
  return(gtable)
}
#' @title Convert proportions to percentages
#'
#' @md
#' @param x A numeric vector.
#'
#' @return A numeric vector expressed as percentages.
#'
#' @export
#'
#' @examples
#' to_percent(c(1, 1, 2))
#' to_percent(c(0, 0))
to_percent <- function(x) {
  normalized <- if (sum(x) == 0) 0 * x else x / sum(x)
  100 * round(normalized, 3)
}

#' @title Combine a list of plots with patchwork
#'
#' @md
#' @param plots A list of ggplot or patchwork objects.
#' @param combine Logical; when `TRUE`, combine multiple plots via
#'   [patchwork::wrap_plots()]. Default is `TRUE`.
#' @param nrow Number of rows in the combined layout.
#' @param ncol Number of columns in the combined layout.
#' @param byrow Logical; fill panels by row when `TRUE`. Default is `TRUE`.
#'
#' @return A single plot/patchwork object when `combine = TRUE`, otherwise
#'   `plots` unchanged.
#' @export
combine_plot_list <- function(
  plots,
  combine = TRUE,
  nrow = NULL,
  ncol = NULL,
  byrow = TRUE
) {
  if (!isTRUE(combine)) {
    return(plots)
  }
  if (length(plots) == 0L) {
    return(NULL)
  }
  if (length(plots) > 1L) {
    return(patchwork::wrap_plots(
      plotlist = plots,
      nrow = nrow,
      ncol = ncol,
      byrow = byrow
    ))
  }
  plots[[1L]]
}

#' @title Halve panel border linewidth for unclipped coordinates
#'
#' @md
#' @param p A `ggplot` object.
#'
#' @return The `ggplot` object with halved `panel.border` linewidth when set.
#' @export
adjust_unclipped_border <- function(p) {
  frame <- p$theme$panel.border
  if (inherits(frame, "element_rect") && !is.null(frame$linewidth)) {
    p <- p +
      ggplot2::theme(
        panel.border = ggplot2::element_rect(linewidth = frame$linewidth / 2)
      )
  }
  p
}

#' @title Create a standardized framed colorbar guide
#'
#' @md
#' @param ... Arguments passed to [ggplot2::guide_colorbar()].
#' @param theme Optional additional [ggplot2::theme()] overrides for the guide.
#' @param horizontal Logical; use horizontal key dimensions when `TRUE`.
#'   Default is `FALSE`.
#' @param width Optional colorbar width as a [grid::unit()] or numeric value in
#'   millimetres. Defaults to `36` mm when `horizontal = TRUE`.
#' @param height Optional colorbar height as a [grid::unit()] or numeric value
#'   in millimetres. Defaults to `4` mm when `horizontal = TRUE`.
#' @param frame_colour Border and tick colour. Default is `"grey55"`.
#' @param frame_linewidth Border and tick linewidth in mm. Default is `0.25`.
#'
#' @return A `guide_colorbar` object.
#' @export
plot_colorbar <- function(
  ...,
  theme = NULL,
  horizontal = FALSE,
  width = NULL,
  height = NULL,
  frame_colour = "grey55",
  frame_linewidth = 0.25
) {
  to_unit_mm <- function(val) {
    if (grid::is.unit(val)) {
      return(val)
    }
    grid::unit(as.numeric(val), "mm")
  }

  style <- ggplot2::theme(
    legend.key.size = grid::unit(4, "mm"),
    legend.frame = ggplot2::element_rect(
      colour = frame_colour,
      fill = NA,
      linewidth = frame_linewidth
    ),
    legend.ticks = ggplot2::element_line(
      colour = frame_colour,
      linewidth = frame_linewidth
    ),
    legend.ticks.length = grid::unit(0.8, "mm")
  )
  if (isTRUE(horizontal)) {
    style <- style +
      ggplot2::theme(
        legend.key.width = if (is.null(width)) {
          grid::unit(36, "mm")
        } else {
          to_unit_mm(width)
        },
        legend.key.height = if (is.null(height)) {
          grid::unit(4, "mm")
        } else {
          to_unit_mm(height)
        }
      )
  } else {
    if (!is.null(width)) {
      style <- style + ggplot2::theme(legend.key.width = to_unit_mm(width))
    }
    if (!is.null(height)) {
      style <- style + ggplot2::theme(legend.key.height = to_unit_mm(height))
    }
  }
  ggplot2::guide_colorbar(..., theme = style + theme)
}
