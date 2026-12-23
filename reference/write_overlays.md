# Draw overlays for every photo in a project

Writes one image per photo to `4_quality_check/overlays`, with points
colored by label, the outlines and lengths you drew, and a key.

## Usage

``` r
write_overlays(project, image_id = NULL)
```

## Arguments

- project:

  A project.

- image_id:

  Photos to draw. Defaults to all photos with points or outlines.

## Value

Paths of the overlays.

## Examples

``` r
project <- create_project(file.path(tempdir(), "Overlay_Example"))
project <- add_points(project, system.file("extdata", package = "pointcoral"))
write_overlays(project, "H_211_E_U-1")
#> [1] "/tmp/RtmpNR4g2p/Overlay_Example/4_quality_check/overlays/H_211_E_U-1.jpg"
```
