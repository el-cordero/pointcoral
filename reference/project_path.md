# Get the path of a folder or file in a project

Get the path of a folder or file in a project

## Usage

``` r
project_path(project, folder, ...)
```

## Arguments

- project:

  A project.

- folder:

  One of `"photos"`, `"original"`, `"points"`, `"quality"`,
  `"composites"`, `"results"`, and `"exports"`.

- ...:

  File name inside that folder.

## Value

A path. The file does not need to exist.

## Examples

``` r
project <- create_project(file.path(tempdir(), "Path_Example"))
project_path(project, "results", "Results.xlsx")
#> [1] "/tmp/RtmpF4o1JP/Path_Example/6_results/Results.xlsx"
```
