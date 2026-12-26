#' @keywords internal
publication_size_presets <- function() {
  list(
    single = c(width = 3.5, height = 3.2),
    double = c(width = 7.1, height = 5.2),
    overview = c(width = 7.1, height = 4.1),
    fullpage = c(width = 7.1, height = 7.6)
  )
}

#' @keywords internal
convert_length_units <- function(value, from, to) {
  factors <- c(`in` = 1, cm = 2.54, mm = 25.4)
  if (!from %in% names(factors) || !to %in% names(factors)) {
    thisutils::log_message(
      "{.arg units} must be one of {.val in}, {.val cm}, or {.val mm}",
      message_type = "error"
    )
  }
  value / factors[[from]] * factors[[to]]
}

#' @keywords internal
resolve_figure_dimensions <- function(
  plot = NULL,
  width = NULL,
  height = NULL,
  units = NULL,
  preset = NULL
) {
  presets <- publication_size_presets()
  size_attr <- if (!is.null(plot)) attr(plot, "size") else NULL

  if (!is.null(preset)) {
    preset <- match.arg(preset, names(presets))
  }

  if (is.null(units)) {
    if (
      is.null(preset) &&
        is.null(width) &&
        is.null(height) &&
        is.list(size_attr) &&
        is.character(size_attr$units) &&
        length(size_attr$units) == 1L &&
        size_attr$units %in% c("in", "cm", "mm")
    ) {
      units <- size_attr$units
    } else {
      units <- "in"
    }
  } else {
    units <- match.arg(units, c("in", "mm", "cm"))
  }

  fallback_w <- NULL
  fallback_h <- NULL
  if (!is.null(preset)) {
    dims <- presets[[preset]]
    fallback_w <- convert_length_units(dims[["width"]], "in", units)
    fallback_h <- convert_length_units(dims[["height"]], "in", units)
  } else if (
    is.list(size_attr) &&
      is.numeric(size_attr$width) &&
      is.numeric(size_attr$height) &&
      is.character(size_attr$units) &&
      length(size_attr$units) == 1L &&
      size_attr$units %in% c("in", "cm", "mm")
  ) {
    fallback_w <- convert_length_units(
      size_attr$width[[1L]],
      size_attr$units,
      units
    )
    fallback_h <- convert_length_units(
      size_attr$height[[1L]],
      size_attr$units,
      units
    )
  } else {
    dims <- presets[["double"]]
    fallback_w <- convert_length_units(dims[["width"]], "in", units)
    fallback_h <- convert_length_units(dims[["height"]], "in", units)
  }

  out_w <- if (is.null(width)) fallback_w else width
  out_h <- if (is.null(height)) fallback_h else height

  for (val in list(out_w, out_h)) {
    if (!is.numeric(val) || length(val) != 1L || !is.finite(val) || val <= 0) {
      thisutils::log_message(
        "{.arg width} and {.arg height} must be positive finite numbers",
        message_type = "error"
      )
    }
  }

  list(width = out_w, height = out_h, units = units)
}

#' @title Style a multi-panel patchwork for publication
#'
#' @description
#' Apply consistent publication layout defaults to a `patchwork` (or list of
#' plots): bold lowercase top-left panel tags (`a`, `b`, ...), compact shared
#' bottom legends, uniform subplot margins, and suppression of redundant global
#' suptitles. Optionally attaches a standard journal canvas size (`attr(x, "size")`)
#' that [save_figure()] picks up automatically.
#'
#' @md
#' @param x A `patchwork` object, `ggplot` object, or list of plots.
#' @param tag_levels Tagging sequence passed to [patchwork::plot_annotation()].
#'   Default is `"a"` for lowercase bold tags (`a`, `b`, `c`, ...). Set to
#'   `NULL` to omit panel tags.
#' @param tag_prefix,tag_suffix Optional prefix/suffix around panel tags.
#' @param tag_size Font size of panel tags in points. Default is `10`.
#' @param tag_face Font face of panel tags. Default is `"bold"`.
#' @param tag_color Colour of panel tags. Default is `"#142334"` (matching
#'   [theme_capped()]).
#' @param base_family Font family for panel tags and patchwork annotation text.
#'   Default is `""` (inherits active graphics device family).
#' @param collect_guides Logical; whether to collect legends across panels via
#'   `patchwork::plot_layout(guides = "collect")`. Default is `TRUE`.
#' @param legend_position Shared legend placement: `"bottom"` (default),
#'   `"right"`, `"top"`, `"left"`, `"none"`, or `"keep"` (leave individual
#'   panel legend settings untouched).
#' @param legend_direction Legend direction (`"horizontal"` or `"vertical"`).
#'   Defaults to `"horizontal"` for top/bottom legends and `"vertical"` for
#'   left/right legends.
#' @param panel_margin Margin applied uniformly to every subplot via `&`.
#'   Default is `ggplot2::margin(4, 5, 4, 5, unit = "pt")`.
#' @param plot_margin Outer margin around the composed figure. Default is
#'   `ggplot2::margin(4, 4, 4, 4, unit = "pt")`.
#' @param title,subtitle,caption Optional patchwork-level annotations. Default
#'   is `NULL` (omits global suptitle).
#' @param preset Optional publication canvas preset to attach as
#'   `attr(out, "size")`: `"overview"` (7.1 x 4.1 in, landscape workflow/method
#'   overview), `"fullpage"` (7.1 x 7.6 in, multi-panel asymmetric results
#'   figure), `"double"` (7.1 x 5.2 in), or `"single"` (3.5 x 3.2 in).
#' @param width,height Optional explicit canvas dimensions overriding `preset`.
#' @param units Units for `width`, `height`, or `preset`: `"in"` (default),
#'   `"mm"`, or `"cm"`.
#' @param ... Additional parameters to other functions.
#'
#' @return A styled `patchwork` object. When `preset`, `width`, or `height` is
#'   supplied (or `x` already carried a `size` attribute), `attr(out, "size")`
#'   stores `list(width, height, units)` for seamless export with
#'   [save_figure()].
#'
#' @details Named theme elements in `...` are passed to [ggplot2::theme()].
#'   The resulting theme styles the annotations in [patchwork::plot_annotation()].
#'
#' @export
#'
#' @examples
#'
#' p1 <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg, colour = factor(cyl))) +
#'   ggplot2::geom_point(size = 2) +
#'   theme_capped()
#' p2 <- ggplot2::ggplot(mtcars, ggplot2::aes(factor(cyl), mpg, fill = factor(cyl))) +
#'   ggplot2::geom_boxplot(width = 0.5, alpha = 0.7) +
#'   theme_capped(discrete_axis = "none", grid = "y")
#'
#' fig <- style_patchwork(patchwork::wrap_plots(p1, p2, nrow = 1), preset = "overview")
#' fig
#' attr(fig, "size")
style_patchwork <- function(
  x,
  tag_levels = "a",
  tag_prefix = "",
  tag_suffix = "",
  tag_size = 10,
  tag_face = "bold",
  tag_color = "#142334",
  base_family = "",
  collect_guides = TRUE,
  legend_position = c("bottom", "right", "top", "left", "none", "keep"),
  legend_direction = NULL,
  panel_margin = ggplot2::margin(4, 5, 4, 5, unit = "pt"),
  plot_margin = ggplot2::margin(4, 4, 4, 4, unit = "pt"),
  title = NULL,
  subtitle = NULL,
  caption = NULL,
  preset = NULL,
  width = NULL,
  height = NULL,
  units = c("in", "mm", "cm"),
  ...
) {
  existing_size <- attr(x, "size")
  units_missing <- missing(units)
  units <- match.arg(units)
  legend_position <- match.arg(legend_position)

  if (is.list(x) && !inherits(x, "ggplot")) {
    if (!length(x)) {
      thisutils::log_message(
        "{.arg x} must be a ggplot, patchwork, or non-empty list of plots",
        message_type = "error"
      )
    }
    x <- patchwork::wrap_plots(x)
  } else if (inherits(x, "ggplot") && !inherits(x, "patchwork")) {
    x <- patchwork::wrap_plots(x)
  } else if (!inherits(x, "patchwork")) {
    thisutils::log_message(
      "{.arg x} must be a ggplot, patchwork, or list of plots",
      message_type = "error"
    )
  }

  tag_family <- if (nzchar(base_family)) base_family else NULL
  panel_theme_args <- list(
    plot.margin = panel_margin,
    plot.tag = ggplot2::element_text(
      size = tag_size,
      face = tag_face,
      colour = tag_color,
      family = tag_family
    ),
    plot.tag.position = "topleft"
  )

  if (!identical(legend_position, "keep")) {
    panel_theme_args$legend.position <- legend_position
    if (!identical(legend_position, "none")) {
      if (is.null(legend_direction)) {
        legend_direction <- if (legend_position %in% c("bottom", "top")) {
          "horizontal"
        } else {
          "vertical"
        }
      }
      panel_theme_args$legend.direction <- legend_direction
      panel_theme_args$legend.box <- "horizontal"
      panel_theme_args$legend.justification <- "center"
      panel_theme_args$legend.margin <- ggplot2::margin(2, 4, 2, 4, unit = "pt")
      panel_theme_args$legend.box.margin <- ggplot2::margin(
        2,
        0,
        0,
        0,
        unit = "pt"
      )
      panel_theme_args$legend.key.size <- grid::unit(9, "pt")
      panel_theme_args$legend.spacing.x <- grid::unit(4, "pt")
      panel_theme_args$legend.spacing.y <- grid::unit(2, "pt")
    }
  }

  out <- x & do.call(ggplot2::theme, panel_theme_args)

  if (isTRUE(collect_guides)) {
    out <- out + patchwork::plot_layout(guides = "collect")
  }

  ann_theme_args <- list(
    plot.margin = plot_margin,
    plot.background = ggplot2::element_rect(fill = "white", colour = NA),
    text = ggplot2::element_text(colour = tag_color, family = tag_family)
  )
  if (is.null(title)) {
    ann_theme_args$plot.title <- ggplot2::element_blank()
  }
  if (is.null(subtitle)) {
    ann_theme_args$plot.subtitle <- ggplot2::element_blank()
  }
  dots <- list(...)
  for (n in names(dots)) {
    ann_theme_args[[n]] <- dots[[n]]
  }
  ann_theme_args <- ann_theme_args[
    names(ann_theme_args) %in% methods::formalArgs(ggplot2::theme)
  ]
  ann_theme <- do.call(ggplot2::theme, ann_theme_args)

  out <- out +
    patchwork::plot_annotation(
      title = title,
      subtitle = subtitle,
      caption = caption,
      tag_levels = tag_levels,
      tag_prefix = tag_prefix,
      tag_suffix = tag_suffix,
      theme = ann_theme
    )

  if (!is.null(preset) || !is.null(width) || !is.null(height)) {
    dims <- resolve_figure_dimensions(
      plot = x,
      width = width,
      height = height,
      units = if (units_missing) "in" else units,
      preset = preset
    )
    attr(out, "size") <- dims
  } else if (!is.null(existing_size)) {
    attr(out, "size") <- existing_size
  }

  out
}

#' @keywords internal
draw_figure_object <- function(plot) {
  if (grid::is.grob(plot)) {
    grid::grid.newpage()
    grid::grid.draw(plot)
  } else {
    print(plot)
  }
  invisible(NULL)
}

#' @keywords internal
apply_raster_family <- function(plot, family) {
  if (is.null(family) || !nzchar(family)) {
    return(plot)
  }
  if (inherits(plot, "patchwork")) {
    plot & ggplot2::theme(text = ggplot2::element_text(family = family))
  } else if (inherits(plot, "ggplot")) {
    plot + ggplot2::theme(text = ggplot2::element_text(family = family))
  } else {
    plot
  }
}

#' @title Export a figure to publication-ready PNG and vector PDF
#'
#' @description
#' Save a `ggplot`, `patchwork`, `grob`, or other printable plot object to one
#' or more publication formats in a single call. By default, writes both a
#' 300 DPI PNG and a vector PDF with true system font embedding (via
#' [grDevices::cairo_pdf()], defaulting to `"Arial"`). Automatically inherits
#' physical dimensions from `attr(plot, "size")` when produced by
#' [style_patchwork()], [panel_fix()], [plot_autosize()], or
#' [plot_autocompose()].
#'
#' @md
#' @param plot A `ggplot`, `patchwork`, `grob`/`gtable`, or printable plot
#'   object.
#' @param filename Output file path or stem. Recognized figure extensions
#'   (`.png`, `.pdf`, `.svg`, `.tiff`, `.tif`) are stripped automatically before
#'   appending each format in `formats`.
#' @param formats Character vector of output formats. Supported values are
#'   `"png"`, `"pdf"`, `"svg"`, and `"tiff"`. Default is `c("png", "pdf")`.
#' @param width,height Optional figure width and height in `units`. When
#'   `NULL`, dimensions are resolved from `preset`, then `attr(plot, "size")`,
#'   and finally the `"double"` preset (`7.1 x 5.2 in`).
#' @param units Units for `width` and `height`: `"in"`, `"mm"`, or `"cm"`.
#'   When `NULL`, inherits `attr(plot, "size")$units` if available, otherwise
#'   `"in"`.
#' @param preset Optional publication canvas preset: `"overview"`
#'   (`7.1 x 4.1 in`), `"fullpage"` (`7.1 x 7.6 in`), `"double"`
#'   (`7.1 x 5.2 in`), or `"single"` (`3.5 x 3.2 in`). Explicit `width` or
#'   `height` overrides the corresponding preset dimension.
#' @param dpi Resolution in dots per inch for raster formats (`"png"`,
#'   `"tiff"`). Default is `300`.
#' @param family Font family for embedded vector output and raster rendering.
#'   Default is `"Arial"`. Set to `""` to use the graphics device default.
#' @param bg Background colour. Default is `"white"`.
#' @param png_device Raster PNG backend: `"auto"` (default; uses `ragg::agg_png`
#'   when `ragg` is installed, otherwise `grDevices::png` with Cairo), `"ragg"`,
#'   or `"cairo"`.
#' @param overwrite Logical; whether to overwrite existing files. Default is
#'   `TRUE`.
#' @param verbose Logical; whether to print written file paths. Default is
#'   `FALSE`.
#' @param check_fonts Logical; whether to verify that the exported PDF embeds
#'   authentic Arial fonts via [verify_pdf_fonts()]. Raises an error if `"pdf"`
#'   is not in `formats`, `pdffonts` is unavailable (`"unchecked"`), or
#'   non-Arial fallback fonts are detected (`"failed"`). Default is `FALSE`.
#' @param allow_math_fonts Logical; forwarded to [verify_pdf_fonts()] as
#'   `allow_math` when `check_fonts = TRUE`. Default is `TRUE`.
#'
#' @return Invisibly returns a named character vector of written file paths
#'   keyed by format.
#'
#' @export
#'
#' @examples
#' p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg, colour = factor(cyl))) +
#'   ggplot2::geom_point(size = 2) +
#'   theme_capped()
#'
#' out <- save_figure(
#'   p,
#'   filename = file.path(tempdir(), "example_fig"),
#'   formats = "png",
#'   width = 4,
#'   height = 3,
#'   dpi = 150
#' )
#' file.exists(out)
#' unlink(out)
save_figure <- function(
  plot,
  filename,
  formats = c("png", "pdf"),
  width = NULL,
  height = NULL,
  units = NULL,
  preset = NULL,
  dpi = 300,
  family = "Arial",
  bg = "white",
  png_device = c("auto", "ragg", "cairo"),
  overwrite = TRUE,
  verbose = FALSE,
  check_fonts = FALSE,
  allow_math_fonts = TRUE
) {
  if (
    !is.character(filename) ||
      length(filename) != 1L ||
      is.na(filename) ||
      !nzchar(filename)
  ) {
    thisutils::log_message(
      "{.arg filename} must be a non-empty character string",
      message_type = "error"
    )
  }
  if (!is.character(formats) || !length(formats)) {
    thisutils::log_message(
      "{.arg formats} must be a non-empty character vector",
      message_type = "error"
    )
  }
  formats <- unique(tolower(formats))
  supported <- c("png", "pdf", "svg", "tiff")
  bad_fmt <- setdiff(formats, supported)
  if (length(bad_fmt)) {
    thisutils::log_message(
      "Unsupported format(s): {.val {bad_fmt}}. Supported: {.val {supported}}",
      message_type = "error"
    )
  }
  if (!is.numeric(dpi) || length(dpi) != 1L || !is.finite(dpi) || dpi <= 0) {
    thisutils::log_message(
      "{.arg dpi} must be a positive finite number",
      message_type = "error"
    )
  }
  if (is.null(family)) {
    family <- ""
  }
  if (!is.character(family) || length(family) != 1L || is.na(family)) {
    thisutils::log_message(
      "{.arg family} must be a single character string or {.val NULL}",
      message_type = "error"
    )
  }
  png_device <- match.arg(png_device)

  dims <- resolve_figure_dimensions(
    plot = plot,
    width = width,
    height = height,
    units = units,
    preset = preset
  )
  w_out <- dims$width
  h_out <- dims$height
  units_out <- dims$units
  w_in <- convert_length_units(w_out, units_out, "in")
  h_in <- convert_length_units(h_out, units_out, "in")

  stem <- sub("\\.(png|pdf|svg|tiff|tif)$", "", filename, ignore.case = TRUE)
  out_dir <- dirname(stem)
  if (!dir.exists(out_dir)) {
    dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  }

  written <- stats::setNames(character(length(formats)), formats)
  has_cairo <- isTRUE(capabilities("cairo"))
  has_ragg <- isTRUE(thisutils::check_pkg_status("ragg"))

  for (fmt in formats) {
    out_file <- paste0(stem, ".", fmt)
    if (!isTRUE(overwrite) && file.exists(out_file)) {
      thisutils::log_message(
        "File already exists and {.arg overwrite} is {.val FALSE}: {.file {out_file}}",
        message_type = "error"
      )
    }

    if (identical(fmt, "png")) {
      use_ragg <- identical(png_device, "ragg") ||
        (identical(png_device, "auto") && has_ragg)
      if (use_ragg) {
        if (!has_ragg) {
          thisutils::log_message(
            "Package {.pkg ragg} is required when {.arg png_device} = {.val ragg}",
            message_type = "error"
          )
        }
        plot_draw <- apply_raster_family(plot, family)
        agg_png <- thisutils::get_namespace_fun("ragg", "agg_png")
        agg_png(
          filename = out_file,
          width = w_out,
          height = h_out,
          units = units_out,
          res = dpi,
          background = bg
        )
        tryCatch(
          draw_figure_object(plot_draw),
          finally = grDevices::dev.off()
        )
      } else {
        png_args <- list(
          filename = out_file,
          width = w_out,
          height = h_out,
          units = units_out,
          res = dpi,
          bg = bg
        )
        if (has_cairo) {
          png_args$type <- "cairo"
          if (nzchar(family)) {
            png_args$family <- family
          }
        }
        do.call(grDevices::png, png_args)
        tryCatch(
          draw_figure_object(plot),
          finally = grDevices::dev.off()
        )
      }
    } else if (identical(fmt, "pdf")) {
      if (has_cairo) {
        pdf_family <- if (nzchar(family)) family else "sans"
        grDevices::cairo_pdf(
          filename = out_file,
          width = w_in,
          height = h_in,
          family = pdf_family,
          bg = bg
        )
        tryCatch(
          draw_figure_object(plot),
          finally = grDevices::dev.off()
        )
      } else {
        thisutils::log_message(
          "Cairo is unavailable; falling back to {.fn grDevices::pdf} without system TrueType font embedding",
          message_type = "warning"
        )
        grDevices::pdf(
          file = out_file,
          width = w_in,
          height = h_in,
          bg = bg
        )
        tryCatch(
          draw_figure_object(plot),
          finally = grDevices::dev.off()
        )
      }
    } else if (identical(fmt, "svg")) {
      if (has_cairo) {
        svg_family <- if (nzchar(family)) family else "sans"
        grDevices::svg(
          filename = out_file,
          width = w_in,
          height = h_in,
          family = svg_family,
          bg = bg
        )
        tryCatch(
          draw_figure_object(plot),
          finally = grDevices::dev.off()
        )
      } else {
        thisutils::log_message(
          "SVG export requires Cairo support ({.code capabilities('cairo')})",
          message_type = "error"
        )
      }
    } else if (identical(fmt, "tiff")) {
      if (has_ragg) {
        plot_draw <- apply_raster_family(plot, family)
        agg_tiff <- thisutils::get_namespace_fun("ragg", "agg_tiff")
        agg_tiff(
          filename = out_file,
          width = w_out,
          height = h_out,
          units = units_out,
          res = dpi,
          background = bg,
          compression = "lzw"
        )
        tryCatch(
          draw_figure_object(plot_draw),
          finally = grDevices::dev.off()
        )
      } else {
        tiff_args <- list(
          filename = out_file,
          width = w_out,
          height = h_out,
          units = units_out,
          res = dpi,
          bg = bg,
          compression = "lzw"
        )
        if (has_cairo) {
          tiff_args$type <- "cairo"
          if (nzchar(family)) {
            tiff_args$family <- family
          }
        }
        do.call(grDevices::tiff, tiff_args)
        tryCatch(
          draw_figure_object(plot),
          finally = grDevices::dev.off()
        )
      }
    }

    written[[fmt]] <- normalizePath(out_file, mustWork = FALSE)
    thisutils::log_message(
      "Saved {.val {fmt}} ({round(w_out, 2)} x {round(h_out, 2)} {units_out}): {.file {out_file}}",
      verbose = verbose
    )
  }

  if (isTRUE(check_fonts)) {
    if (!"pdf" %in% names(written)) {
      thisutils::log_message(
        "PDF font audit unchecked: {.val pdf} was not included in {.arg formats}",
        message_type = "error"
      )
    }
    audit <- verify_pdf_fonts(written[["pdf"]], allow_math = allow_math_fonts)
    if (!isTRUE(audit$ok)) {
      thisutils::log_message(
        "PDF font audit {.val {audit$status}} for {.file {written[['pdf']]}}: {audit$reason}",
        message_type = "error"
      )
    }
  }

  invisible(written)
}

#' @title Verify embedded fonts in an exported PDF
#'
#' @description
#' Inspect fonts embedded in a PDF file using the external `pdffonts` CLI
#' (from Poppler) to check for authentic Arial embedding and catch unintended
#' fallback fonts. Mirrors `verify_pdf_fonts()` in `py-thisplot`.
#'
#' @md
#' @param pdf_path Path to a PDF file.
#' @param allow_math Logical; whether standard math fonts (STIX, Computer
#'   Modern, Latin Modern) are permitted alongside Arial. Default is `TRUE`.
#'
#' @return A list with elements `status` (`"passed"`, `"failed"`, or
#'   `"unchecked"`), `ok`, `skipped`, `reason`, `has_arial`, `fonts`, and
#'   `non_arial`.
#'
#' @export
verify_pdf_fonts <- function(pdf_path, allow_math = TRUE) {
  if (
    !is.character(pdf_path) ||
      length(pdf_path) != 1L ||
      is.na(pdf_path) ||
      !nzchar(pdf_path)
  ) {
    thisutils::log_message(
      "{.arg pdf_path} must be a non-empty character string",
      message_type = "error"
    )
  }
  exe <- Sys.which("pdffonts")
  if (!nzchar(exe)) {
    return(list(
      status = "unchecked",
      ok = FALSE,
      skipped = TRUE,
      reason = "pdffonts not installed; PDF font compliance was not checked",
      has_arial = FALSE,
      fonts = character(0),
      non_arial = character(0)
    ))
  }
  if (!file.exists(pdf_path)) {
    thisutils::log_message(
      "PDF file does not exist: {.file {pdf_path}}",
      message_type = "error"
    )
  }
  out <- system2(exe, args = shQuote(pdf_path), stdout = TRUE, stderr = TRUE)
  status_code <- attr(out, "status")
  if (!is.null(status_code) && status_code != 0L) {
    thisutils::log_message(
      "pdffonts failed on {.file {pdf_path}}: {paste(out, collapse = ' ')}",
      message_type = "error"
    )
  }
  lines <- if (length(out) > 2L) out[-c(1L, 2L)] else character(0)
  fonts <- vapply(
    lines,
    function(ln) {
      parts <- strsplit(trimws(ln), "\\s+")[[1L]]
      if (length(parts) >= 1L) parts[[1L]] else ""
    },
    character(1),
    USE.NAMES = FALSE
  )
  fonts <- fonts[nzchar(fonts)]

  math_pattern <- "stix|cmr|cmmi|cmsy|cmex|latinmodern|lmmath"
  has_arial <- any(grepl("arial", fonts, ignore.case = TRUE))
  is_allowed <- grepl("arial", fonts, ignore.case = TRUE) |
    (isTRUE(allow_math) & grepl(math_pattern, fonts, ignore.case = TRUE))
  non_arial <- fonts[!is_allowed]

  if (length(non_arial) > 0L) {
    return(list(
      status = "failed",
      ok = FALSE,
      skipped = FALSE,
      reason = paste0(
        "Non-Arial or fallback fonts detected: ",
        paste(non_arial, collapse = ", ")
      ),
      has_arial = has_arial,
      fonts = fonts,
      non_arial = non_arial
    ))
  }
  if (length(fonts) > 0L && !has_arial) {
    return(list(
      status = "failed",
      ok = FALSE,
      skipped = FALSE,
      reason = "No embedded Arial font detected in PDF",
      has_arial = FALSE,
      fonts = fonts,
      non_arial = character(0)
    ))
  }
  list(
    status = "passed",
    ok = TRUE,
    skipped = FALSE,
    reason = "",
    has_arial = has_arial,
    fonts = fonts,
    non_arial = character(0)
  )
}
