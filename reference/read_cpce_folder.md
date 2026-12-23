# Read CPCe files and exports from a folder

Recursively reads supported CPCe-related files from a folder. `.cpc`
files are parsed with
[`read_cpce_file()`](https://el-cordero.github.io/pointcoral/reference/read_cpce_file.md).
CSV/TSV/XLS/XLSX files are attempted with
[`read_cpce_export()`](https://el-cordero.github.io/pointcoral/reference/read_cpce_export.md).

## Usage

``` r
read_cpce_folder(
  path,
  image_root = NULL,
  recursive = TRUE,
  exclude = NULL,
  scale_by = c("header", "roi")
)
```

## Arguments

- path:

  Folder containing CPCe files/exports.

- image_root:

  Optional image root used to match image paths after import.

- recursive:

  Whether to search recursively.

- exclude:

  Optional regular expression; files whose path matches it are skipped.

- scale_by:

  Passed to
  [`read_cpce_file()`](https://el-cordero.github.io/pointcoral/reference/read_cpce_file.md).

## Value

A combined tidy point table.

## Details

Files written by pointcoral itself are never imported: folders
containing the `.pointcoral_output` marker written by
[`write_pointcoral_dataset()`](https://el-cordero.github.io/pointcoral/reference/write_pointcoral_dataset.md)
are skipped, as are files with pointcoral output names (for example
`points_clean.csv` or `labels_train.csv`) and crosswalk, lookup, or
metadata tables.

## Examples

``` r
example_dir <- system.file("extdata", package = "pointcoral")
read_cpce_folder(example_dir, image_root = example_dir, recursive = FALSE)
#> # A tibble: 200 × 43
#>    project_id site  transect survey_date image_id image_file image_path point_id
#>    <chr>      <chr> <chr>    <date>      <chr>    <chr>      <chr>         <int>
#>  1 NA         Hole… NA       NA          HIW_158… HIW_158_W… /home/run…        1
#>  2 NA         Hole… NA       NA          HIW_158… HIW_158_W… /home/run…        2
#>  3 NA         Hole… NA       NA          HIW_158… HIW_158_W… /home/run…        3
#>  4 NA         Hole… NA       NA          HIW_158… HIW_158_W… /home/run…        4
#>  5 NA         Hole… NA       NA          HIW_158… HIW_158_W… /home/run…        5
#>  6 NA         Hole… NA       NA          HIW_158… HIW_158_W… /home/run…        6
#>  7 NA         Hole… NA       NA          HIW_158… HIW_158_W… /home/run…        7
#>  8 NA         Hole… NA       NA          HIW_158… HIW_158_W… /home/run…        8
#>  9 NA         Hole… NA       NA          HIW_158… HIW_158_W… /home/run…        9
#> 10 NA         Hole… NA       NA          HIW_158… HIW_158_W… /home/run…       10
#> # ℹ 190 more rows
#> # ℹ 35 more variables: cpce_x <dbl>, cpce_y <dbl>, cpce_width <dbl>,
#> #   cpce_height <dbl>, image_width <int>, image_height <int>, x_px <int>,
#> #   y_px <int>, raw_code <chr>, raw_label <chr>, full_label <chr>,
#> #   clean_label <chr>, label_class <chr>, major_category <chr>, ml_class <chr>,
#> #   class_id <int>, reviewer <chr>, notes <chr>, cpce_point_label <chr>,
#> #   cpce_note_type <chr>, depth_m <dbl>, cpc_file <chr>, codefile_path <chr>, …
```
