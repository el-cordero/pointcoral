# Look at point files before importing them

Says what kind of files were found. For a table, it also shows the first
rows and suggests which column holds the photo, position, and label.

## Usage

``` r
preview_points(path)
```

## Arguments

- path:

  A file, or a folder of files.

## Value

A list with `path`, `format`, `columns` (column names), `guess` (the
suggested columns), `preview` (the first rows), and `summary` (one
sentence).

## See also

[`add_points()`](https://el-cordero.github.io/pointcoral/reference/add_points.md)
and
[`import_points()`](https://el-cordero.github.io/pointcoral/reference/import_points.md)

## Examples

``` r
f <- tempfile(fileext = ".csv")
write.csv(data.frame(File = "a.jpg", X = 10, Y = 20, Taxon = "SPO"), f, row.names = FALSE)
look <- preview_points(f)
look$summary
#> [1] "1 table found."
look$guess
#>   photo       x       y   label   point    note  expert 
#>  "file"     "x"     "y" "taxon"      NA      NA      NA 
```
