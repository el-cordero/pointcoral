# Find out which program wrote a point count file

Find out which program wrote a point count file

## Usage

``` r
detect_point_format(path)
```

## Arguments

- path:

  Path to a file.

## Value

One of `"cpce"`, `"cpce_workbook"`, `"coralnet"`, `"table"`, or
`"unknown"`.

## Examples

``` r
detect_point_format(system.file("extdata", "HIW_158_W_U-1.cpc", package = "pointcoral"))
#> [1] "cpce"
```
