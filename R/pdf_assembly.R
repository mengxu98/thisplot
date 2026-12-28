#' @title Specify a panel for vector PDF figure assembly
#'
#' @description
#' Create a panel specification list for [assemble_pdf_figure()], placing a
#' vector PDF panel at exact millimeter coordinates on the composite canvas.
#'
#' @md
#' @param id Panel identifier (e.g., `"A"`, `"B"`).
#' @param x Horizontal coordinate (in mm) of the panel's north-west corner.
#' @param y Vertical coordinate (in mm) of the panel's north-west corner.
#' @param width Target width of the panel in mm.
#' @param height Optional maximum height of the panel in mm (applied with
#' `keepaspectratio`). Default is `NULL`.
#' @param label_x Horizontal coordinate (in mm) of the panel label. Default is
#' `x - 1.5`.
#' @param label_y Vertical coordinate (in mm) of the panel label. Default is `y`.
#' @param source Optional path or filename of the source panel PDF. When `NULL`,
#' defaults to `paste0(stem, id, ".pdf")` inside the output directory.
#' @param label Text drawn for the panel label. Default is `id`; pass `""` or
#' `NULL` to omit the label.
#' @param crop Logical; whether to crop the source panel PDF with `pdfcrop`
#' before embedding. Default is `TRUE`.
#'
#' @return A named list describing one panel for [assemble_pdf_figure()].
#'
#' @export
pdf_panel <- function(
  id,
  x,
  y,
  width,
  height = NULL,
  label_x = x - 1.5,
  label_y = y,
  source = NULL,
  label = id,
  crop = TRUE
) {
  list(
    id = id,
    x = x,
    y = y,
    width = width,
    height = height,
    label_x = label_x,
    label_y = label_y,
    source = source,
    label = label,
    crop = crop
  )
}

pdf_tool_bins <- function() {
  bins <- c(
    "/Library/TeX/texbin",
    Sys.glob(path.expand("~/.local/TinyTeX/bin/*")),
    "/opt/homebrew/bin",
    "/usr/local/bin"
  )
  unique(bins[dir.exists(bins)])
}

find_pdf_tool <- function(program, bins = pdf_tool_bins()) {
  candidates <- c(unname(Sys.which(program)), file.path(bins, program))
  candidates <- candidates[
    nzchar(candidates) & file.access(candidates, mode = 1L) == 0L
  ]
  if (length(candidates) == 0L) {
    stop("Required external tool not found on PATH: ", program, call. = FALSE)
  }
  candidates[[1L]]
}

run_pdf_tool <- function(command, args, work_dir, bins = pdf_tool_bins()) {
  output <- system2(
    command,
    args = args,
    stdout = TRUE,
    stderr = TRUE,
    env = c(
      paste0("TMPDIR=", shQuote(work_dir)),
      paste0(
        "PATH=",
        shQuote(paste(
          c(bins, Sys.getenv("PATH")),
          collapse = .Platform$path.sep
        ))
      )
    )
  )
  status <- attr(output, "status")
  if (!is.null(status) && status != 0L) {
    stop(
      "Command failed: ",
      command,
      " ",
      paste(args, collapse = " "),
      "\n",
      paste(output, collapse = "\n"),
      call. = FALSE
    )
  }
  invisible(output)
}

#' @title Tightly crop a PDF in place
#'
#' @description
#' Crop margins around a PDF file using `pdfcrop` while isolating intermediate
#' temporary files in a private directory.
#'
#' @md
#' @param pdf_path Path to the PDF file to crop in place.
#' @param margins Margin string passed to `pdfcrop --margins`. Default is
#' `"2 2 2 2"`.
#'
#' @return `pdf_path`, invisibly.
#'
#' @export
crop_pdf_tight <- function(pdf_path, margins = "2 2 2 2") {
  bins <- pdf_tool_bins()
  crop_bin <- find_pdf_tool("pdfcrop", bins)
  work <- tempfile("thisplot_crop_")
  dir.create(work, recursive = TRUE, showWarnings = FALSE)
  on.exit(unlink(work, recursive = TRUE), add = TRUE)
  tmp_out <- file.path(work, basename(pdf_path))
  run_pdf_tool(
    crop_bin,
    c("--margins", shQuote(margins), shQuote(pdf_path), shQuote(tmp_out)),
    work_dir = work,
    bins = bins
  )
  if (!file.copy(tmp_out, pdf_path, overwrite = TRUE)) {
    stop("Unable to overwrite cropped PDF: ", pdf_path, call. = FALSE)
  }
  invisible(pdf_path)
}

#' @title Measure PDF page dimensions and aspect ratio
#'
#' @description
#' Query a PDF's page width, height (in points), and height-to-width aspect
#' ratio via `pdfinfo`.
#'
#' @md
#' @param pdf_path Path to a PDF file.
#'
#' @return
#' `measure_pdf_dims()` returns a named numeric vector `c(w, h, aspect)`.
#' `measure_pdf_aspect()` returns the scalar `h / w` aspect ratio.
#'
#' @export
measure_pdf_dims <- function(pdf_path) {
  bins <- pdf_tool_bins()
  info_bin <- find_pdf_tool("pdfinfo", bins)
  info <- run_pdf_tool(
    info_bin,
    shQuote(pdf_path),
    work_dir = dirname(pdf_path),
    bins = bins
  )
  line <- grep("^Page size:", info, value = TRUE)[1L]
  if (is.na(line)) {
    stop("Unable to parse page size from pdfinfo for ", pdf_path, call. = FALSE)
  }
  nums <- as.numeric(regmatches(line, gregexpr("[0-9]+\\.?[0-9]*", line))[[1L]])
  if (length(nums) < 2L) {
    stop("Unable to parse page size from pdfinfo for ", pdf_path, call. = FALSE)
  }
  c(w = nums[1L], h = nums[2L], aspect = nums[2L] / nums[1L])
}

#' @rdname measure_pdf_dims
#' @export
measure_pdf_aspect <- function(pdf_path) {
  unname(measure_pdf_dims(pdf_path)["aspect"])
}

#' @title Compute equal-height row positions for PDF panels
#'
#' @description
#' Calculate horizontal positions and widths (in mm) so a row of PDF panels
#' shares a uniform rendered height between `x_left` and `x_right`.
#'
#' @md
#' @param panel_paths Character vector of panel PDF file paths.
#' @param x_left Left edge coordinate in mm. Default is `6`.
#' @param x_right Right edge coordinate in mm. Default is `180`.
#' @param gap_col Horizontal gap between adjacent panels in mm. Default is `5.5`.
#'
#' @return A list with elements `height` (numeric scalar) and `coords` (a
#' `data.frame` with columns `x` and `width`).
#'
#' @export
layout_equal_height_row <- function(
  panel_paths,
  x_left = 6,
  x_right = 180,
  gap_col = 5.5
) {
  n <- length(panel_paths)
  if (n == 0L) {
    stop("panel_paths must not be empty", call. = FALSE)
  }
  usable_w <- (x_right - x_left) - gap_col * (n - 1L)
  aspects <- vapply(panel_paths, measure_pdf_aspect, numeric(1))
  h_row <- usable_w / sum(1 / aspects)
  widths <- h_row / aspects
  xs <- x_left + c(0, cumsum(widths[-n] + gap_col))
  list(height = h_row, coords = data.frame(x = xs, width = widths))
}

#' @title Assemble vector PDF panels into a composite figure
#'
#' @description
#' Combine individually rendered vector PDF panels onto a millimeter-scale
#' TikZ canvas using `pdfcrop` and `xelatex`, preserving crisp vector graphics
#' and embedded fonts without rasterizing text or legends.
#'
#' @md
#' @param stem Base output filename (without `.pdf` extension).
#' @param page Numeric vector `c(width_mm, height_mm)` giving the canvas size.
#' @param panels List of panel specifications created by [pdf_panel()].
#' @param repo Optional repository root directory; used when `output_dir` and
#' `figure_root` are not supplied (`file.path(repo, "figures")`).
#' @param output_dir Output directory for the assembled PDF. Defaults to
#' `figure_root`, `file.path(repo, "figures")`, or `"."`.
#' @param figure_root Alias for `output_dir` for backward compatibility.
#' @param work_root Directory under which temporary assembly files are created.
#' Default is `tempdir()`.
#' @param panel_margins Margin string passed to `pdfcrop` for cropped panels.
#' Default is `"3 3 3 3"`.
#' @param page_margins Margin string passed to `pdfcrop` for the final page.
#' Default is `"6 6 6 6"`.
#' @param font Sans-serif font family used by `fontspec` for panel labels.
#' Default is `"Arial"`.
#' @param label_size Panel label font size in pt. Default is `10`.
#' @param png_dpi Optional resolution for exporting a companion PNG via
#' `pdftoppm`. Default is `NULL` (PDF only).
#' @param quiet Logical; suppress status messages. Default is `FALSE`.
#'
#' @return The path to the assembled PDF file, invisibly.
#'
#' @export
assemble_pdf_figure <- function(
  stem,
  page,
  panels,
  repo = NULL,
  output_dir = NULL,
  figure_root = NULL,
  work_root = tempdir(),
  panel_margins = "3 3 3 3",
  page_margins = "6 6 6 6",
  font = "Arial",
  label_size = 10,
  png_dpi = NULL,
  quiet = FALSE
) {
  target_dir <- output_dir
  if (is.null(target_dir)) {
    target_dir <- figure_root
  }
  if (is.null(target_dir)) {
    target_dir <- if (!is.null(repo)) file.path(repo, "figures") else "."
  }

  dir.create(work_root, recursive = TRUE, showWarnings = FALSE)
  current_work <- tempfile(paste0("thisplot_", stem, "_"), tmpdir = work_root)
  on.exit(unlink(current_work, recursive = TRUE), add = TRUE)
  cropped_root <- file.path(current_work, "cropped")
  dir.create(target_dir, recursive = TRUE, showWarnings = FALSE)
  dir.create(cropped_root, recursive = TRUE, showWarnings = FALSE)

  bins <- pdf_tool_bins()
  pdfcrop_bin <- find_pdf_tool("pdfcrop", bins)
  xelatex_bin <- find_pdf_tool("xelatex", bins)
  pdftoppm_bin <- if (!is.null(png_dpi)) {
    find_pdf_tool("pdftoppm", bins)
  } else {
    NULL
  }

  panel_ids <- vapply(panels, `[[`, character(1), "id")
  if (anyDuplicated(panel_ids)) {
    stop("Duplicate panel ids in ", stem, call. = FALSE)
  }

  source_paths <- stats::setNames(
    vapply(
      panels,
      function(current) {
        candidate <- current$source
        if (is.null(candidate)) {
          candidate <- paste0(stem, current$id, ".pdf")
        }
        if (!grepl("^(/|[A-Za-z]:[/\\\\])", candidate)) {
          candidate <- file.path(target_dir, candidate)
        }
        normalizePath(candidate, mustWork = FALSE)
      },
      character(1)
    ),
    panel_ids
  )
  missing_files <- source_paths[!file.exists(source_paths)]
  if (length(missing_files) > 0L) {
    stop(
      "Missing panel PDFs: ",
      paste(missing_files, collapse = ", "),
      call. = FALSE
    )
  }

  cropped_paths <- stats::setNames(
    file.path(cropped_root, paste0(stem, "_", panel_ids, ".pdf")),
    panel_ids
  )
  for (i in seq_along(panels)) {
    id <- panel_ids[[i]]
    do_crop <- !isFALSE(panels[[i]]$crop)
    if (do_crop) {
      run_pdf_tool(
        pdfcrop_bin,
        c(
          "--margins",
          shQuote(panel_margins),
          shQuote(source_paths[[id]]),
          shQuote(cropped_paths[[id]])
        ),
        work_dir = current_work,
        bins = bins
      )
    } else if (
      !file.copy(source_paths[[id]], cropped_paths[[id]], overwrite = TRUE)
    ) {
      stop("Unable to copy panel: ", source_paths[[id]], call. = FALSE)
    }
  }

  tex_path <- function(path) {
    normalizePath(path, winslash = "/", mustWork = TRUE)
  }
  nodes <- unlist(lapply(panels, function(current) {
    dimensions <- paste0("width=", current$width, "mm")
    if (!is.null(current$height)) {
      dimensions <- paste0(
        dimensions,
        ",height=",
        current$height,
        "mm,keepaspectratio"
      )
    }
    panel_node <- sprintf(
      paste0(
        "  \\node[anchor=north west,inner sep=0pt] at (%s,%s) ",
        "{\\includegraphics[%s]{\\detokenize{%s}}};"
      ),
      current$x,
      current$y,
      dimensions,
      tex_path(cropped_paths[[current$id]])
    )
    lbl <- if ("label" %in% names(current)) current$label else current$id
    if (is.null(lbl) || !nzchar(lbl)) {
      panel_node
    } else {
      c(
        panel_node,
        sprintf(
          "  \\panellabel{%s}{%s}{%s}",
          current$label_x,
          current$label_y,
          lbl
        )
      )
    }
  }))

  tex_lines <- c(
    "\\documentclass{article}",
    sprintf(
      "\\usepackage[paperwidth=%smm,paperheight=%smm,margin=0mm]{geometry}",
      page[[1L]],
      page[[2L]]
    ),
    "\\usepackage{fontspec}",
    sprintf("\\setsansfont{%s}", font),
    "\\usepackage{graphicx}",
    "\\usepackage{tikz}",
    "\\pagestyle{empty}",
    "\\setlength{\\parindent}{0pt}",
    "\\newcommand{\\panellabel}[3]{%",
    sprintf(
      paste0(
        "  \\node[anchor=north west,inner sep=0pt,font=\\sffamily",
        "\\bfseries\\fontsize{%g}{%g}\\selectfont] at (#1,#2) {#3};%%"
      ),
      label_size,
      label_size
    ),
    "}",
    "\\begin{document}",
    "\\noindent",
    "\\begin{tikzpicture}[x=1mm,y=1mm]",
    sprintf(
      "  \\useasboundingbox (0,0) rectangle (%s,%s);",
      page[[1L]],
      page[[2L]]
    ),
    nodes,
    "\\end{tikzpicture}",
    "\\end{document}"
  )
  tex_file <- file.path(current_work, paste0(stem, ".tex"))
  writeLines(tex_lines, tex_file, useBytes = TRUE)
  run_pdf_tool(
    xelatex_bin,
    c(
      "-halt-on-error",
      "-interaction=nonstopmode",
      paste0("-output-directory=", shQuote(current_work)),
      shQuote(tex_file)
    ),
    work_dir = current_work,
    bins = bins
  )

  compiled_pdf <- file.path(current_work, paste0(stem, ".pdf"))
  output_pdf <- file.path(target_dir, paste0(stem, ".pdf"))
  run_pdf_tool(
    pdfcrop_bin,
    c(
      "--margins",
      shQuote(page_margins),
      shQuote(compiled_pdf),
      shQuote(output_pdf)
    ),
    work_dir = current_work,
    bins = bins
  )
  if (!is.null(pdftoppm_bin) && !is.null(png_dpi)) {
    run_pdf_tool(
      pdftoppm_bin,
      c(
        "-png",
        "-r",
        as.character(png_dpi),
        "-singlefile",
        shQuote(output_pdf),
        shQuote(file.path(target_dir, stem))
      ),
      work_dir = current_work,
      bins = bins
    )
  }
  if (!quiet) {
    message("Saved assembled ", stem, " to ", output_pdf)
  }
  invisible(output_pdf)
}
