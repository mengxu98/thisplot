#' @title Compute velocity on grid
#'
#' @md
#' @param x_emb A numeric coordinate matrix with observations in rows.
#' @param v_emb A numeric vector matrix with the same dimensions as `x_emb`.
#' @param density A numeric value specifying the density of the grid points along each dimension.
#' Default is `1`.
#' @param smooth A numeric value specifying the smoothing factor for the velocity vectors.
#' Default is `0.5`.
#' @param n_neighbors A numeric value specifying the number of nearest neighbors for each grid point.
#' Default is `ceiling(n_obs / 50)`.
#' @param min_mass A numeric value specifying the minimum mass required for a grid point to be considered.
#' Default is `1`.
#' @param scale A numeric value specifying the scaling factor for the velocity vectors.
#' Default is `1`.
#' @param adjust_for_stream Whether to adjust the velocity vectors for streamlines.
#' Default is `FALSE`.
#' @param cutoff_perc A numeric value specifying the percentile cutoff for removing low-density grid points.
#' Default is `5`.
#'
#' @return
#' A list with two components:
#' `x_grid`, the grid coordinates, and `v_grid`, the smoothed velocity vectors on the grid.
#'
#' @references
#' <https://github.com/theislab/scvelo/blob/master/scvelo/plotting/velocity_embedding_grid.py>
#'
#' @export
compute_velocity_on_grid <- function(
  x_emb,
  v_emb,
  density = 1,
  smooth = 0.5,
  n_neighbors = ceiling(n_obs / 50),
  min_mass = 1,
  scale = 1,
  adjust_for_stream = FALSE,
  cutoff_perc = 5
) {
  reshape_rowmajor <- function(x, dim) {
    values <- if (is.null(dim(x))) {
      as.vector(x)
    } else {
      as.vector(aperm(x, rev(seq_along(dim(x)))))
    }
    aperm(array(values, dim = rev(dim)), rev(seq_along(dim)))
  }

  n_obs <- nrow(x_emb)
  n_dim <- ncol(x_emb)

  grs <- list()
  for (dim_i in 1:n_dim) {
    m1 <- min(x_emb[, dim_i], na.rm = TRUE)
    m2 <- max(x_emb[, dim_i], na.rm = TRUE)
    gr <- seq(m1, m2, length.out = ceiling(50 * density))
    grs <- c(grs, list(gr))
  }
  x_grid <- as_matrix(expand.grid(grs))

  n_neighbors <- as.integer(min(max(1L, n_neighbors), n_obs))
  x_emb_mat <- as.matrix(x_emb)
  storage.mode(x_emb_mat) <- "double"
  v_emb_mat <- as.matrix(v_emb)
  storage.mode(v_emb_mat) <- "double"
  storage.mode(x_grid) <- "double"

  if (
    requireNamespace("RANN", quietly = TRUE) &&
      all(is.finite(x_emb_mat)) &&
      all(is.finite(x_grid))
  ) {
    rann_nn2 <- thisutils::get_namespace_fun("RANN", "nn2")
    nn <- rann_nn2(data = x_emb_mat, query = x_grid, k = n_neighbors)
    neighbors <- nn$nn.idx
    dists <- nn$nn.dists
  } else {
    check_r("proxyC", install = FALSE, strict = TRUE, verbose = FALSE)
    proxyc_dist <- thisutils::get_namespace_fun("proxyC", "dist")
    d <- as.matrix(proxyc_dist(
      x = thisutils::as_matrix(x_emb_mat, return_sparse = TRUE),
      y = thisutils::as_matrix(x_grid, return_sparse = TRUE),
      method = "euclidean",
      use_nan = TRUE
    ))
    n_grid <- nrow(x_grid)
    neighbors <- matrix(0L, nrow = n_grid, ncol = n_neighbors)
    dists <- matrix(0, nrow = n_grid, ncol = n_neighbors)
    for (g_i in seq_len(n_grid)) {
      col_d <- d[, g_i]
      ord <- order(col_d, decreasing = FALSE)[seq_len(n_neighbors)]
      neighbors[g_i, ] <- ord
      dists[g_i, ] <- col_d[ord]
    }
  }

  sd_w <- mean(vapply(grs, function(g) g[2] - g[1], numeric(1))) * smooth
  if (!is.finite(sd_w) || sd_w <= 0) {
    weight <- matrix(1, nrow = nrow(dists), ncol = ncol(dists))
  } else {
    weight <- stats::dnorm(dists, sd = sd_w)
  }
  p_mass <- p_mass_v <- rowSums(weight)
  p_mass_v[p_mass_v < 1] <- 1

  n_grid <- nrow(x_grid)
  n_vdim <- ncol(v_emb_mat)
  v_grid <- matrix(0, nrow = n_grid, ncol = n_vdim)
  for (d_i in seq_len(n_vdim)) {
    v_mat <- matrix(
      v_emb_mat[neighbors, d_i],
      nrow = n_grid,
      ncol = n_neighbors
    )
    v_grid[, d_i] <- rowSums(v_mat * weight) / p_mass_v
  }

  if (isTRUE(adjust_for_stream)) {
    x_grid <- matrix(
      c(unique(x_grid[, 1]), unique(x_grid[, 2])),
      nrow = 2,
      byrow = TRUE
    )
    ns <- floor(sqrt(length(v_grid[, 1])))
    v_grid <- reshape_rowmajor(t(v_grid), c(2, ns, ns))

    mass <- sqrt(apply(v_grid**2, c(2, 3), sum))
    min_mass <- 10**(min_mass - 6) # default min_mass = 1e-5
    min_mass[min_mass > max(mass, na.rm = TRUE) * 0.9] <- max(
      mass,
      na.rm = TRUE
    ) *
      0.9
    cutoff <- reshape_rowmajor(mass, c(ns, ns)) < min_mass

    abs_mean_sum <- numeric(n_grid)
    for (d_i in seq_len(n_vdim)) {
      v_mat <- matrix(
        abs(v_emb_mat[neighbors, d_i]),
        nrow = n_grid,
        ncol = n_neighbors
      )
      abs_mean_sum <- abs_mean_sum + rowMeans(v_mat)
    }
    length <- reshape_rowmajor(matrix(abs_mean_sum, nrow = 1L), c(ns, ns))
    cutoff <- cutoff | length < stats::quantile(length, cutoff_perc / 100)
    v_grid[1, , ][cutoff] <- NA
  } else {
    min_mass <- min_mass * stats::quantile(p_mass, 0.99) / 100
    keep_grid <- p_mass > min_mass
    x_grid <- x_grid[keep_grid, , drop = FALSE]
    v_grid <- v_grid[keep_grid, , drop = FALSE]
    if (!is.null(scale)) {
      v_grid <- v_grid * scale
    }
  }
  return(list(x_grid = x_grid, v_grid = v_grid))
}
