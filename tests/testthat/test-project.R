test_that("a project survives being closed and opened", {
  p <- new_project()
  p <- relabel_points(p, "H_211_E_U-1", 1, "NA", reason = "a, \"quoted\" reason")
  p <- flag_points(p, "H_211_E_U-1", 2, note = "BL")
  p <- mark_reviewed(p, "H_211_E_U-1")
  q <- open_project(p$path)
  for (part in c("photos", "points", "labels", "history")) expect_equal(q[[part]], p[[part]], ignore_attr = TRUE, info = part)
  expect_equal(q$points$label[q$points$image_id == "H_211_E_U-1"][1], "NA")
  expect_true(all(file.exists(file.path(p$path, c("START_HERE.html", "Open_project.R", "3_points/points.csv")))))
  expect_silent(parse(file.path(p$path, "Open_project.R")))
})

test_that("projects never overwrite existing files", {
  p <- new_project()
  expect_error(create_project(p$path), "already a project")
  d <- tempfile()
  dir.create(d)
  file.create(file.path(d, "mine.txt"))
  expect_error(create_project(d), "already has files")
  expect_error(open_project(d), "not a pointcoral project")
})

test_that("importing twice adds nothing, and originals are kept", {
  p <- new_project()
  n <- nrow(p$points)
  expect_message(p <- add_points(p, example_dir()), "Skipped 2")
  expect_equal(nrow(p$points), n)
  src <- file.path(example_dir(), "H_211_E_U-1.cpc")
  expect_equal(unname(tools::md5sum(file.path(p$path, "2_original_data", basename(src)))), unname(tools::md5sum(src)))
  p <- relabel_points(p, "H_211_E_U-1", 1, "XX")
  p <- quiet(add_points(p, src, replace = TRUE))
  expect_false("XX" %in% p$points$label)
  expect_length(list_backups(p), 1L)
})

test_that("backups restore the points and can be undone", {
  p <- new_project()
  name <- backup_project(p)
  before <- p$points
  p <- relabel_points(p, "H_211_E_U-1", 1:5, "XX")
  q <- restore_backup(p, name)
  expect_equal(q$points, before, ignore_attr = TRUE)
  newest <- list_backups(q)[1]
  expect_true("XX" %in% restore_backup(q, newest)$points$label)
  for (i in 1:25) backup_project(q)
  expect_length(list_backups(q), 20L)
})

test_that("photo details and groups reach the point table", {
  p <- new_project()
  p <- quiet(set_photo_info(p, info = data.frame(image_id = "H_211_E_U-1", site = "H", transect = "211_E", depth_m = 60)))
  p <- set_groups(p, list(Sediment = c("S", "P")), grouping = "Simple")
  x <- project_points(p, "Simple")
  expect_equal(unique(x$site[x$image_id == "H_211_E_U-1"]), "H")
  expect_equal(unique(x$group[x$label %in% c("S", "P")]), "Sediment")
  expect_false("Sediment" %in% project_points(p)$group)
  expect_error(set_groups(p, list(a = "nope")), "Not in the label list")
  expect_error(project_points(p, "nope"), "no grouping")
})

test_that("photos added later are linked to their points", {
  d <- tempfile()
  dir.create(d)
  file.copy(file.path(example_dir(), "H_211_E_U-1.cpc"), d)
  p <- quiet(add_points(create_project(tempfile("late_")), d))
  expect_true(is.na(p$photos$image_path))
  p <- add_photos(p, file.path(example_dir(), "H_211_E_U-1.jpg"))
  expect_equal(nrow(p$photos), 1L)
  expect_true(file.exists(p$photos$image_path))
  expect_equal(p$photos$image_width, 900L)
})

test_that("photos without points are pointed out", {
  d <- tempfile()
  dir.create(d)
  file.copy(file.path(example_dir(), c("H_211_E_U-1.cpc", "H_211_E_U-1.jpg", "HIW_158_W_U-1.jpg")), d)
  expect_message(add_points(create_project(tempfile("bare_")), d), "1 photo in this folder has no points")
})

test_that("a photo can be linked by hand, with its points kept in place", {
  p <- new_project()
  id <- "H_211_E_U-1"
  f <- tempfile(fileext = ".jpg")
  magick::image_write(magick::image_resize(magick::image_read(p$photos$image_path[p$photos$image_id == id]), "1800x"), f)
  old <- p$points$x_px[p$points$image_id == id]
  q <- link_photo(p, id, f)
  expect_equal(q$points$x_px[q$points$image_id == id] / 2, old + 0.5, tolerance = 0.01)
  expect_error(link_photo(p, id, noise_photo(tempfile(fileext = ".jpg"), 500, 500)), "different shape")
})

test_that("problems in a project are listed", {
  p <- new_project()
  expect_true("No transect entered" %in% find_issues(p)$text)
  p <- quiet(move_points(p, "H_211_E_U-1", 1, 5000, 5, reason = "test"))
  p <- flag_points(p, "H_211_E_U-1", 2)
  p$points$label[3] <- NA
  p$points <- p$points[-200, ]
  p$photos$image_path[1] <- "/gone.jpg"
  x <- find_issues(p)
  expect_true(all(c("Points outside the photo", "Flagged points", "Points without a label", "Photos not found") %in% x$text))
})

test_that("parts of a project can be saved alone", {
  p <- new_project()
  p$labels$name[1] <- "Changed"
  p$points$label[1] <- "Not saved"
  save_project(p, "labels")
  q <- open_project(p$path)
  expect_equal(q$labels$name[1], "Changed")
  expect_false("Not saved" %in% q$points$label)
  expect_error(save_project(p, "everything"))
  expect_equal(project_path(p, "results", "a.csv"), file.path(p$path, "6_results", "a.csv"))
  expect_false(project_steps(p)$done[7])
})

test_that("notes can be added and undone", {
  p <- note_points(new_project(), "H_211_E_U-1", 1:2, "BBD")
  expect_equal(sum(open_project(p$path)$points$note %in% "BBD"), 2L)
  p <- undo_edit(p)
  expect_equal(sum(p$points$note %in% "BBD"), 0L)
})

test_that("Open_project.R opens pointcoralstudio, also in projects from test builds", {
  p <- new_project()
  f <- file.path(p$path, "Open_project.R")
  expect_match(paste(readLines(f), collapse = " "), "pointcoralstudio::open_studio", fixed = TRUE)
  writeLines("pointcoral::pointcoral_app(dirname('x'))", f)
  open_project(p$path)
  expect_match(paste(readLines(f), collapse = " "), "pointcoralstudio::open_studio", fixed = TRUE)
  writeLines("# mine", f)
  open_project(p$path)
  expect_equal(readLines(f), "# mine")
})

test_that("Open_project.R opens the project in R without pointcoralstudio", {
  skip_if(nzchar(system.file(package = "pointcoralstudio")))
  p <- new_project()
  old <- setwd(p$path)
  on.exit(setwd(old))
  e <- new.env()
  utils::capture.output(source("Open_project.R", local = e))
  expect_equal(nrow(e$project$points), nrow(p$points))
})
