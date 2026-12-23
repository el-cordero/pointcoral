# Plan where to place quadrats along a transect

Plan where to place quadrats along a transect

## Usage

``` r
plan_quadrats(
  length_m,
  quadrats,
  width_m,
  layout = c("regular", "random"),
  transects = 1,
  seed = 1,
  file = NULL
)
```

## Arguments

- length_m:

  Transect length in meters.

- quadrats:

  Number of quadrats.

- width_m:

  Width of the quadrat along the tape, in meters.

- layout:

  `"regular"` for even spacing with a random start, or `"random"` for
  random positions that do not overlap.

- transects:

  Names of the transects, or how many there are.

- seed:

  Random seed.

- file:

  Optional field sheet to write. Use `.csv` for a table or `.html` for a
  page to print.

## Value

A tibble with `transect`, `quadrat`, `start_m`, and `end_m`.

## Examples

``` r
plan_quadrats(length_m = 10, quadrats = 5, width_m = 0.7, transects = c("A", "B"))
#> # A tibble: 10 × 4
#>    transect quadrat start_m end_m
#>    <chr>      <int>   <dbl> <dbl>
#>  1 A              1    0.34  1.04
#>  2 A              2    2.34  3.04
#>  3 A              3    4.34  5.04
#>  4 A              4    6.34  7.04
#>  5 A              5    8.34  9.04
#>  6 B              1    0.48  1.18
#>  7 B              2    2.48  3.18
#>  8 B              3    4.48  5.18
#>  9 B              4    6.48  7.18
#> 10 B              5    8.48  9.18
```
