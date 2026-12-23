# Export point labels in CoralNet's annotation CSV format

Writes a CSV with CoralNet's annotation-upload columns `Name`, `Row`,
`Column`, and `Label`. Rows and columns are 0-based pixel positions in
the image, matching CoralNet. This helper only writes a local file; it
does not connect to CoralNet. Every label must exist (as a short code)
in the CoralNet source's labelset, so `class_col` usually should be
`"raw_code"`.

## Usage

``` r
export_coralnet_points(points, out_dir, class_col = "raw_code")
```

## Arguments

- points:

  A tidy point table.

- out_dir:

  Output directory.

- class_col:

  Label column written to `Label`. Defaults to the raw CPCe code.

## Value

Path to the written CSV.

## Examples

``` r
cpc <- system.file("extdata", "HIW_158_W_U-1.cpc", package = "pointcoral")
export_coralnet_points(
  read_cpce_file(cpc),
  file.path(tempdir(), "pointcoral-coralnet-example")
)
#> [1] "/tmp/RtmpNR4g2p/pointcoral-coralnet-example/coralnet_points.csv"
```
