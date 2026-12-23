# See how far along a project is

`project_status()` counts photos, points, and edits. `project_steps()`
lists the steps from photos to results and which are done.
`find_issues()` lists what needs attention, such as points without a
label, points outside the photo, and photos that were not found.

## Usage

``` r
project_status(project)

find_issues(project)

project_steps(project)
```

## Arguments

- project:

  A project.

## Value

`project_status()` returns a one-row tibble. `project_steps()` and
`find_issues()` return one row for each step or issue. Their `tab` and
`go` columns are used by pointcoralstudio.

## Examples

``` r
project <- create_project(file.path(tempdir(), "Status_Example"))
project_status(project)
#> # A tibble: 1 × 9
#>   photos photos_missing photos_reviewed points unlabeled flagged no_position
#>    <int>          <int>           <int>  <int>     <int>   <int>       <int>
#> 1      0              0               0      0         0       0           0
#> # ℹ 2 more variables: edits <int>, without_transect <int>
project_steps(project)[c("step", "done")]
#> # A tibble: 7 × 2
#>   step                         done 
#>   <chr>                        <lgl>
#> 1 Add photos                   FALSE
#> 2 Import or place points       FALSE
#> 3 Enter site and transect      FALSE
#> 4 Check label names and groups FALSE
#> 5 Label every point            FALSE
#> 6 Review photos                FALSE
#> 7 Write results                FALSE
find_issues(project)
#> # A tibble: 0 × 3
#> # ℹ 3 variables: text <chr>, detail <chr>, go <chr>
```
