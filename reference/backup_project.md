# Back up the points in a project, or restore a backup

pointcoralstudio makes a backup each time it opens a project. The newest
20 are kept in `3_points/backups`.

## Usage

``` r
backup_project(project)

list_backups(project)

restore_backup(project, backup)
```

## Arguments

- project:

  A project.

- backup:

  Name of a backup from `list_backups()`.

## Value

`backup_project()` returns the backup name. `list_backups()` returns all
names, newest first. `restore_backup()` returns the restored project,
after backing up the current state so that it can be undone.

## Examples

``` r
project <- create_project(file.path(tempdir(), "Backup_Example"))
backup_project(project)
list_backups(project)
#> [1] "2026-12-24_211301"
```
