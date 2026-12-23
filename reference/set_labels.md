# Set the label names and groups in a project

`set_labels()` fills in names, groups, and colors from a label list.
`set_groups()` puts labels into categories you choose. Labels you leave
out of a group stay on their own. You can keep several groupings side by
side by giving each one a different `grouping` name.

## Usage

``` r
set_labels(project, labels)

set_groups(project, groups, grouping = "group", reset = FALSE)
```

## Arguments

- project:

  A project.

- labels:

  A label list from
  [`read_label_list()`](https://el-cordero.github.io/pointcoral/reference/read_label_list.md),
  or a path to one.

- groups:

  A named list or a data frame; see
  [`group_labels()`](https://el-cordero.github.io/pointcoral/reference/group_labels.md).

- grouping:

  Name of the grouping to change. `"group"` is the default one.

- reset:

  For `set_groups()`, whether to first separate every label.

## Value

The project.

## Examples

``` r
project <- create_project(file.path(tempdir(), "Group_Example"))
project <- add_points(project, system.file("extdata", package = "pointcoral"))
project <- set_groups(project, list(Sediment = c("S", "P")), reset = TRUE)
project$labels
#> # A tibble: 15 × 5
#>    label name  group    color   include
#>    <chr> <chr> <chr>    <chr>   <lgl>  
#>  1 AA    AA    AA       #E4572E TRUE   
#>  2 CALG  CALG  CALG     #2E86AB TRUE   
#>  3 LOBO  LOBO  LOBO     #F3C13A TRUE   
#>  4 MFRN  MFRN  MFRN     #6A4C93 TRUE   
#>  5 MICR  MICR  MICR     #3BA55D TRUE   
#>  6 MME   MME   MME      #D81E5B TRUE   
#>  7 P     P     Sediment #17BEBB TRUE   
#>  8 PEFL  PEFL  PEFL     #A05A2C TRUE   
#>  9 PEGI  PEGI  PEGI     #FF8FA3 TRUE   
#> 10 PEME  PEME  PEME     #4F5D75 TRUE   
#> 11 PEYS  PEYS  PEYS     #9BC53D TRUE   
#> 12 S     S     Sediment #B07BAC TRUE   
#> 13 SPO   SPO   SPO      #FFA62B TRUE   
#> 14 SS    SS    SS       #0B4F6C TRUE   
#> 15 TURF  TURF  TURF     #009949 TRUE   
```
