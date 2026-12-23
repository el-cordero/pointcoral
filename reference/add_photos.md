# Add photos to a project

By default photos stay where they are and the project remembers their
location. Set `copy = TRUE` to copy them into `1_photos`, which makes
the project self-contained but uses more disk space.

## Usage

``` r
add_photos(project, path, copy = FALSE)
```

## Arguments

- project:

  A project.

- path:

  Folder of photos, or the paths of individual photos.

- copy:

  Whether to copy the photos into the project.

## Value

The project.

## Details

Photos that share a file name keep separate entries, told apart by
folder.

## Examples

``` r
project <- create_project(file.path(tempdir(), "Photo_Example"))
project <- add_photos(project, system.file("extdata", package = "pointcoral"))
project$photos[c("image_id", "image_width", "image_height")]
#> # A tibble: 2 × 3
#>   image_id      image_width image_height
#>   <chr>               <int>        <int>
#> 1 H_211_E_U-1           900          570
#> 2 HIW_158_W_U-1         900          566
```
