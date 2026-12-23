# Describe the photos in a project

Adds site, transect, depth, date, or any other field to the photo list,
from a table or from a pattern in the photo names. See
[`add_image_metadata()`](https://el-cordero.github.io/pointcoral/reference/add_image_metadata.md)
for how `pattern` and `fields` work.

## Usage

``` r
set_photo_info(project, info = NULL, pattern = NULL, fields = NULL)
```

## Arguments

- project:

  A project.

- info:

  Data frame, or path to a table, with an `image_id` or `image_file`
  column.

- pattern, fields:

  See
  [`add_image_metadata()`](https://el-cordero.github.io/pointcoral/reference/add_image_metadata.md).

## Value

The project.

## Examples

``` r
project <- create_project(file.path(tempdir(), "Info_Example"))
project <- add_points(project, system.file("extdata", package = "pointcoral"))
project <- set_photo_info(project, pattern = "^(.*)-[0-9]+$", fields = "transect")
project$photos[c("image_id", "site", "transect")]
#> # A tibble: 2 × 3
#>   image_id      site             transect   
#>   <chr>         <chr>            <chr>      
#> 1 HIW_158_W_U-1 Hole in the Wall HIW_158_W_U
#> 2 H_211_E_U-1   Hoyo Terrace     H_211_E_U  
```
