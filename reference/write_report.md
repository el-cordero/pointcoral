# Write a report

Writes a short report with methods text, tables, a cover chart, and what
to cite. It uses the current points, and also updates `6_results`.

## Usage

``` r
write_report(project, format = c("html", "word"), grouping = "group")
```

## Arguments

- project:

  A project.

- format:

  `"html"` or `"word"`. Word needs pandoc, which comes with RStudio.

- grouping:

  Grouping to use for categories.

## Value

Path of the report.

## Examples

``` r
project <- create_project(file.path(tempdir(), "Report_Example"))
project <- add_points(project, system.file("extdata", package = "pointcoral"))
write_report(project)
#> [1] "/tmp/RtmpF4o1JP/Report_Example/6_results/Report.html"
```
