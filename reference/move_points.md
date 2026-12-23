# Edit points in a project

Each change is saved at once and recorded in
`4_quality_check/edit_history.csv` with the old value, the new value,
the time, and the reason. `undo_edit()` reverses the latest change, and
can be repeated. Labels and positions from the original file are always
kept in `raw_label`, `x_px_orig`, and `y_px_orig`.

## Usage

``` r
move_points(project, image_id, point_id, x, y, reason)

shift_points(project, image_id, dx, dy, reason)

relabel_points(project, image_id, point_id, label, reason = NA_character_)

flag_points(
  project,
  image_id,
  point_id,
  flagged = TRUE,
  note = NULL,
  reason = NA_character_
)

note_points(project, image_id, point_id, note)

undo_edit(project)
```

## Arguments

- project:

  A project.

- image_id:

  Photo.

- point_id:

  Points to change.

- x, y:

  New pixel positions, counted from 0.

- reason:

  Why the change was made.

- dx, dy:

  Pixels to move every point of the photo right and down.

- label:

  New label.

- flagged:

  Whether the points need another look.

- note:

  Condition or comment, such as a disease code.

## Value

The project.

## When to move points

Cover estimates rely on where the points fell. Move points only when
they do not sit where they were placed, for example because the photo
was cropped after it was annotated. If the position is right and the
label is wrong, change the label. A reason is required so that others
can judge the change.

## Examples

``` r
project <- create_project(file.path(tempdir(), "Edit_Example"))
project <- add_points(project, system.file("extdata", package = "pointcoral"))
project <- relabel_points(project, "H_211_E_U-1", 1:2, "S", reason = "Checked by EC")
project <- shift_points(project, "H_211_E_U-1", dx = 4, dy = 0, reason = "Photo was cropped")
project <- undo_edit(project)
project$history[c("edit_id", "action", "reason", "undone")] |> unique()
#> # A tibble: 2 × 4
#>   edit_id action  reason            undone
#>     <int> <chr>   <chr>             <lgl> 
#> 1       1 relabel Checked by EC     FALSE 
#> 2       2 shift   Photo was cropped TRUE  
```
