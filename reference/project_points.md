# Get the points of a project as a table

Joins points with photo details, label names, and groups. The result
works with every other pointcoral function.

## Usage

``` r
project_points(project, grouping = "group")
```

## Arguments

- project:

  A project.

- grouping:

  Which grouping to use for `group`, `major_category`, and `ml_class`.

## Value

A point table.

## Examples

``` r
project <- create_project(file.path(tempdir(), "Table_Example"))
project <- add_points(project, system.file("extdata", package = "pointcoral"))
head(project_points(project)[c("image_id", "point_id", "label", "group")])
#> # A tibble: 6 × 4
#>   image_id      point_id label group
#>   <chr>            <int> <chr> <chr>
#> 1 HIW_158_W_U-1        1 SPO   SPO  
#> 2 HIW_158_W_U-1        2 S     S    
#> 3 HIW_158_W_U-1        3 CALG  CALG 
#> 4 HIW_158_W_U-1        4 SPO   SPO  
#> 5 HIW_158_W_U-1        5 SPO   SPO  
#> 6 HIW_158_W_U-1        6 SPO   SPO  
```
