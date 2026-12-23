id <- "H_211_E_U-1"
at <- function(p, k) p$points[p$points$image_id == id & p$points$point_id %in% k, ]

test_that("moves need a reason and keep the first position", {
  p <- new_project()
  old <- at(p, 1)
  expect_error(move_points(p, id, 1, 5, 6), "reason")
  expect_error(move_points(p, id, 1, 5, 6, reason = " "), "reason")
  p <- move_points(p, id, 1, 5, 6, reason = "crop")
  p <- move_points(p, id, 1, 9, 9, reason = "crop")
  new <- at(p, 1)
  expect_equal(c(new$x_px, new$y_px), c(9L, 9L))
  expect_equal(c(new$x_px_orig, new$y_px_orig), c(old$x_px, old$y_px))
  expect_true(new$moved)
  p <- undo_edit(undo_edit(p))
  expect_equal(at(p, 1)$x_px, old$x_px)
  expect_false(at(p, 1)$moved)
})

test_that("a shift moves every point of one photo and undoes in one step", {
  p <- new_project()
  before <- p$points
  p <- quiet(shift_points(p, id, 3, -2, reason = "crop"))
  here <- p$points$image_id == id
  expect_equal(p$points$x_px[here], before$x_px[here] + 3L)
  expect_equal(p$points$y_px[here], before$y_px[here] - 2L)
  expect_equal(p$points$x_px[!here], before$x_px[!here])
  p <- undo_edit(p)
  expect_equal(p$points$x_px, before$x_px)
  expect_equal(sum(p$history$undone), sum(here))
})

test_that("labels, notes, and flags are recorded and undone in order", {
  p <- new_project()
  old <- at(p, 1:2)$label
  p <- relabel_points(p, id, 1:2, "NEW")
  expect_true("NEW" %in% p$labels$label)
  expect_equal(at(p, 1)$raw_label, old[1])
  p <- flag_points(p, id, 1, note = "WBD")
  expect_equal(at(p, 1)$note, "WBD")
  p <- undo_edit(p)
  expect_false(at(p, 1)$flagged)
  expect_true(is.na(at(p, 1)$note))
  expect_equal(at(p, 1)$label, "NEW")
  p <- undo_edit(p)
  expect_equal(at(p, 1:2)$label, old)
  expect_message(undo_edit(p), "nothing to undo")
  expect_error(relabel_points(p, id, 999, "S"), "no point")
})

test_that("every layout stays inside the photo", {
  for (layout in c("random", "stratified", "grid", "square")) {
    p <- place_points(new_project(FALSE), n = 3, layout = layout, rows = 4, columns = 6, margin = 0.1)
    w <- p$photos$image_width[1]
    q <- p$points[p$points$image_id == p$photos$image_id[1], ]
    expect_true(all(q$x_px >= floor(0.1 * w) & q$x_px <= ceiling(0.9 * w)), info = layout)
    if (layout == "stratified") expect_equal(nrow(q), 72L)
    if (layout == "grid") expect_equal(nrow(q), 24L)
    if (layout == "square") expect_equal(diff(sort(unique(q$x_px)))[1], diff(sort(unique(q$y_px)))[1], tolerance = 0.02)
    expect_error(place_points(p), "already has points")
  }
})

test_that("the same seed gives the same points", {
  a <- place_points(new_project(FALSE), n = 20, seed = 7)
  b <- place_points(new_project(FALSE), n = 20, seed = 7)
  expect_equal(a$points$x_px, b$points$x_px)
})
