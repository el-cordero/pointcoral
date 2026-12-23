# Estimate how many photos and points a survey needs

Uses data you already have to predict the standard error of mean cover
for different numbers of photos and points per photo. The variation
between photos is separated from the error that comes from counting a
limited number of points.

## Usage

``` r
plan_sample_size(
  points,
  class,
  class_col = "major_category",
  photos = c(5, 10, 20, 30, 50),
  points_per_photo = c(25, 50, 100, 200)
)
```

## Arguments

- points:

  A point table.

- class:

  Class of interest.

- class_col:

  Class column.

- photos, points_per_photo:

  Survey sizes to compare.

## Value

A tibble with `photos`, `points_per_photo`, `se_percent`, and
`ci95_percent` (half the width of an approximate 95 percent interval),
in percent cover. The pilot mean is in the `"cover"` attribute.

## Details

The estimate treats photos as independent samples of the area. If your
photos are clustered along a few transects, the real error will be
larger.

## Examples

``` r
ex <- system.file("extdata", package = "pointcoral")
pts <- read_cpce_folder(ex, recursive = FALSE)
plan_sample_size(pts, "S", class_col = "raw_label", photos = c(10, 20, 40))
#> # A tibble: 12 × 4
#>    photos points_per_photo se_percent ci95_percent
#>     <dbl>            <dbl>      <dbl>        <dbl>
#>  1     10               25       5.72        12.9 
#>  2     20               25       4.04         8.46
#>  3     40               25       2.86         5.78
#>  4     10               50       5.34        12.1 
#>  5     20               50       3.78         7.91
#>  6     40               50       2.67         5.40
#>  7     10              100       5.14        11.6 
#>  8     20              100       3.64         7.61
#>  9     40              100       2.57         5.20
#> 10     10              200       5.04        11.4 
#> 11     20              200       3.56         7.46
#> 12     40              200       2.52         5.10
```
