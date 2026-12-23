# Link a project photo to its file

Use this when a photo was renamed or moved after its points were
imported.

## Usage

``` r
link_photo(project, image_id, path)
```

## Arguments

- project:

  A project.

- image_id:

  Photo in the project.

- path:

  The photo file.

## Value

The project.

## Examples

``` r
project <- create_project(file.path(tempdir(), "Link_Example"))
project <- add_points(project, system.file("extdata", package = "pointcoral"))
photo <- system.file("extdata", "H_211_E_U-1.jpg", package = "pointcoral")
project <- link_photo(project, "H_211_E_U-1", photo)
```
