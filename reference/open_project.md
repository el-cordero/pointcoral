# Open or save a project

Open or save a project

## Usage

``` r
open_project(path)

save_project(project, parts = NULL)
```

## Arguments

- path:

  Project folder.

- project:

  A project from
  [`create_project()`](https://el-cordero.github.io/pointcoral/reference/create_project.md)
  or `open_project()`.

- parts:

  What to save: any of `"settings"`, `"photos"`, `"points"`, `"labels"`,
  `"history"`, `"measurements"`, and `"start_page"`. Everything by
  default. The project functions save by themselves, so this is only
  needed after changing a table by hand.

## Value

The project, invisibly for `save_project()`.

## Examples

``` r
project <- create_project(file.path(tempdir(), "Open_Example"))
open_project(project$path)
#> Open_Example
#> /tmp/RtmpNR4g2p/Open_Example
#> • 0 photos, 0 reviewed
#> • 0 points, 0 without a label, 0 flagged
#> • 0 labels, 0 edits
```
