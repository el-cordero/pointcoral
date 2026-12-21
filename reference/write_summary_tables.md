# Write ecological summary tables

Writes image-, transect-, and site-level summaries for one or more class
columns, plus a class lookup table when possible. Transect and site
tables are skipped when that column is empty.

## Usage

``` r
write_summary_tables(
  points,
  out_dir,
  class_cols = c("major_category", "clean_label", "ml_class"),
  exclude = NULL,
  use_include = TRUE
)
```

## Arguments

- points:

  A tidy point table.

- out_dir:

  Output directory for summary CSV files.

- class_cols:

  Class columns to summarize.

- exclude:

  Optional class labels (values of `class_col`) to drop from the summary
  and its denominators.

- use_include:

  Whether to drop rows where `include_in_analysis` is `FALSE`.

## Value

A named list of written file paths.

## Examples

``` r
cpc <- system.file("extdata", "HIW_158_W_U-1.cpc", package = "pointcoral")
pts <- read_cpce_file(cpc)
out_dir <- file.path(tempdir(), "pointcoral-summary-example")
write_summary_tables(pts, out_dir, class_cols = "raw_label")
#> $image_summary
#> [1] "/tmp/RtmpwPwK9N/pointcoral-summary-example/image_summary.csv"
#> 
#> $site_summary
#> [1] "/tmp/RtmpwPwK9N/pointcoral-summary-example/site_summary.csv"
#> 
#> $class_lookup
#> [1] "/tmp/RtmpwPwK9N/pointcoral-summary-example/class_lookup.csv"
#> 
```
