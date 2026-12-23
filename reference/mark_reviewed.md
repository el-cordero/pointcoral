# Mark photos as reviewed

Mark photos as reviewed

## Usage

``` r
mark_reviewed(project, image_id, reviewed = TRUE)
```

## Arguments

- project:

  A project.

- image_id:

  Photos.

- reviewed:

  `TRUE` or `FALSE`.

## Value

The project.

## Examples

``` r
project <- create_project(file.path(tempdir(), "Review_Example"))
project <- add_photos(project, system.file("extdata", package = "pointcoral"))
project <- mark_reviewed(project, "H_211_E_U-1")
```
