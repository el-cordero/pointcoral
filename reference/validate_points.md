# Validate a point table

Checks required fields, missing coordinates, duplicated point IDs within
images, coordinates outside image bounds (using pointcoral's 0-based
pixel convention), points outside the CPCe annotation border, mismatched
CPCe and image aspect ratios, missing image files and dimensions, and
missing site or transect information.

## Usage

``` r
validate_points(points)
```

## Arguments

- points:

  A tidy point table.

## Value

A validation report tibble.

## Examples

``` r
cpc <- system.file("extdata", "HIW_158_W_U-1.cpc", package = "pointcoral")
validate_points(read_cpce_file(cpc))
#> # A tibble: 1 × 4
#>   check            severity     n details                                       
#>   <chr>            <chr>    <int> <chr>                                         
#> 1 missing_transect info         1 No transect recorded; add it with add_image_m…
```
