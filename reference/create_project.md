# Create a project folder

Makes one folder that holds everything for a study, with numbered
folders in the order you use them. Open `START_HERE.html` in that folder
at any time to see what is done and what comes next.

## Usage

``` r
create_project(path, name = basename(path))
```

## Arguments

- path:

  Folder to create.

- name:

  Project name. Defaults to the folder name.

## Value

A project, used by the other project functions and by the companion
package pointcoralstudio.

## Details

Every change is saved as you make it. Original files are copied to
`2_original_data` and are never edited.

|                   |                                              |
|-------------------|----------------------------------------------|
| Folder            | Contents                                     |
| `1_photos`        | Photo list, and the photos if you copy them  |
| `2_original_data` | The files you imported, unchanged            |
| `3_points`        | Current points, label list, backups          |
| `4_quality_check` | Overlays, photo checks, edit history         |
| `5_composites`    | Contact sheets and strips                    |
| `6_results`       | Cover tables, charts, Excel workbook, report |
| `7_exports`       | Files for CoralNet and model training        |

## Examples

``` r
project <- create_project(file.path(tempdir(), "My_Reef"))
project
#> My_Reef
#> /tmp/RtmpF4o1JP/My_Reef
#> • 0 photos, 0 reviewed
#> • 0 points, 0 without a label, 0 flagged
#> • 0 labels, 0 edits
```
