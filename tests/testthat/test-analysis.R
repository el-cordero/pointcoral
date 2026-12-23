test_that("notes are counted within their class", {
  pts <- data.frame(image_id = "a", label = c("Coral", "Coral", "Coral", "Coral", "Sand"), note = c("BL", NA, NA, "", NA))
  x <- summarize_notes(pts, class_col = "label")
  expect_equal(nrow(x), 1L)
  expect_equal(x$percent_of_class, 25)
})

test_that("diversity matches values worked out by hand", {
  pts <- data.frame(site = "s", label = rep(c("a", "b", "c"), c(50, 30, 20)))
  x <- summarize_diversity(pts, by = "site", class_col = "label")
  p <- c(.5, .3, .2)
  expect_equal(x$shannon, -sum(p * log(p)))
  expect_equal(x$simpson, 1 - sum(p^2))
  expect_equal(x$evenness, -sum(p * log(p)) / log(3))
  expect_equal(x$richness, 3L)
})

test_that("the sample size estimate matches a simulation", {
  set.seed(1)
  make <- function(n, k) {
    cover <- stats::rbeta(n, 4, 12)
    hit <- stats::rbinom(n, k, cover)
    data.frame(
      image_id = rep(sprintf("p%04d", seq_len(n)), each = k),
      label = unlist(lapply(hit, function(h) rep(c("C", "S"), c(h, k - h))))
    )
  }
  est <- plan_sample_size(make(1500, 50), "C", class_col = "label", photos = 20, points_per_photo = 25)
  sim <- replicate(3000, mean(stats::rbinom(20, 25, stats::rbeta(20, 4, 12)) / 25))
  expect_equal(est$se_percent, 100 * stats::sd(sim), tolerance = 0.08)
})
