test_that("quadrats cover the image without gaps", {
  f <- noise_photo(tempfile(fileext = ".png"), w = 1000, h = 100)
  x <- cut_transect(f, tempfile(), quadrats = 4)
  expect_equal(x$left, c(0L, 250L, 500L, 750L))
  expect_equal(x$right, c(250L, 500L, 750L, 1000L))
  part <- magick::image_info(magick::image_read(x$image_path[2]))
  expect_equal(c(part$width, part$height), c(250, 100))
  x <- cut_transect(f, tempfile(), width = 30, gap = 10, px_per_cm = 5)
  expect_equal(x$start_cm, c(0, 40, 80, 120, 160))
  expect_error(cut_transect(f, tempfile()), "either")
  expect_error(cut_transect(f, tempfile(), quadrats = 2, width = 3), "either")
})

test_that("empty background is trimmed and empty quadrats are skipped", {
  strip <- magick::image_read(noise_photo(tempfile(fileext = ".png"), w = 600, h = 100))
  canvas <- magick::image_composite(magick::image_blank(1000, 300, "black"), strip, offset = "+0+80")
  f <- tempfile(fileext = ".png")
  magick::image_write(canvas, f)
  x <- suppressMessages(cut_transect(f, tempfile(), quadrats = 5))
  expect_equal(x$saved, c(TRUE, TRUE, TRUE, FALSE, FALSE))
  expect_equal(x$top[1], 80, tolerance = 0.05)
  expect_equal(x$bottom[1], 180, tolerance = 0.05)
  x <- suppressMessages(cut_transect(f, tempfile(), quadrats = 5, trim = FALSE))
  expect_false(any(x$saved))
})

test_that("planned quadrats fit on the transect and never overlap", {
  for (layout in c("regular", "random")) {
    x <- plan_quadrats(10, 12, 0.7, layout, transects = 20, seed = 2)
    expect_true(all(x$start_m >= 0 & x$end_m <= 10.001))
    gap <- unlist(lapply(split(x, x$transect), function(t) t$start_m[-1] - t$end_m[-nrow(t)]))
    expect_true(all(gap >= -0.011), info = layout)
  }
  expect_error(plan_quadrats(5, 10, 0.7), "do not fit")
  f <- tempfile(fileext = ".html")
  plan_quadrats(10, 5, 0.7, file = f)
  expect_match(paste(readLines(f), collapse = ""), "Quadrat field sheet")
})

test_that("lengths and areas are right", {
  s <- photo_scale(c(0, 30), c(0, 40), cm = 5)
  expect_equal(s, 10)
  expect_equal(measure_length(c(0, 100, 100), c(0, 0, 50), s), 15)
  expect_equal(measure_area(c(0, 100, 100, 0), c(0, 0, 50, 50), s), 50)
  expect_equal(measure_area(c(0, 0, 100), c(0, 100, 0), s), 50)
  a <- seq(0, 2 * pi, length.out = 400)[-1]
  expect_equal(measure_area(200 * cos(a), 200 * sin(a), s), pi * 400, tolerance = 1e-3)
  expect_error(photo_scale(c(1, 1), c(1, 1), 5), "same place")
  expect_error(measure_area(1:2, 1:2, s), "three")
})

test_that("outlines can be saved without a scale and are filled in later", {
  p <- new_project()
  id <- "H_211_E_U-1"
  p <- add_measurement(p, id, "area", c(0, 100, 100, 0), c(0, 0, 50, 50), name = "Colony 1")
  p <- add_measurement(p, id, "length", c(0, 30), c(0, 40))
  m <- p$measurements
  whole <- prod(p$photos[p$photos$image_id == id, c("image_width", "image_height")])
  expect_equal(m$size_px, c(5000, 50))
  expect_true(all(is.na(m$value)))
  expect_equal(m$percent_of_photo[1], 100 * 5000 / whole, tolerance = 1e-3)
  r <- pointcoral:::pc_results(p)
  expect_equal(unique(r[["Measurements"]]$scale), "No scale set")
  expect_equal(r[["Areas by label"]]$without_scale, 1L)
  expect_match(paste(readLines(write_report(p), encoding = "UTF-8"), collapse = " "), "No scale was set for 2 of them")

  p <- set_photo_scale(p, id, 10)
  expect_equal(p$measurements$value, c(50, 5))
  p <- set_photo_scale(p, id, 5)
  expect_equal(open_project(p$path)$measurements$value, c(200, 10))
  p <- set_photo_scale(p, id, NA)
  expect_true(all(is.na(p$measurements$value)))
})

test_that("outlines can be changed and removed", {
  p <- new_project()
  id <- "H_211_E_U-1"
  p <- add_measurement(p, id, "area", c(0, 100, 100, 0), c(0, 0, 50, 50))
  p <- update_measurement(p, 1, x = c(0, 200, 200, 0), y = c(0, 0, 50, 50), label = "SPO")
  expect_equal(p$measurements$size_px, 10000)
  expect_equal(p$measurements$label, "SPO")
  p <- update_measurement(p, 1, name = "Colony 1")
  expect_equal(p$measurements$size_px, 10000)
  expect_error(update_measurement(p, 1, x = 1:2, y = 1:2), "at least 3 corners")
  expect_error(update_measurement(p, 9, name = "a"), "no measurement")
  expect_error(add_measurement(p, id, "length", 1, 1), "at least 2 corners")
  p <- remove_measurement(p, 1)
  expect_equal(nrow(open_project(p$path)$measurements), 0L)
})
