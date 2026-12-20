## R CMD check results

0 errors | 0 warnings | 0 notes

* Checked the built source tarball with `R CMD check --as-cran` on macOS arm64
  using R 4.6.2, with all package dependencies and suggested packages
  installed.
* The remote CRAN incoming check was disabled for this local run because the
  local CRAN `PACKAGES` response was malformed. It should be rerun from a
  clean network environment or through the CRAN release workflow.

## Changes

* Standardized plotting utilities and documentation.
* Added SVG and PNG color inversion support and fixes for SVG references,
  zero-weight network layouts, y-axis labels, and color-map handling.
* Requires ggplot2 >= 4.0.0 and thisutils >= 0.5.4.
* ComplexHeatmap remains optional and heatmap-specific helpers check for it
  when used.
