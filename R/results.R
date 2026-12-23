#' Write the results of a project
#'
#' Calculates cover, notes, and diversity from the current points and writes
#' them to `6_results`: one Excel workbook, the same tables as CSV files, and a
#' chart. Run it again after more edits to bring everything up to date.
#'
#' @param project A project.
#' @param grouping Grouping to use for categories; see [set_groups()].
#'
#' @return A named list of the tables, invisibly. Files are in `6_results`.
#' @export
#'
#' @examples
#' project <- create_project(file.path(tempdir(), "Results_Example"))
#' project <- add_points(project, system.file("extdata", package = "pointcoral"))
#' write_results(project)
#' list.files(file.path(project$path, "6_results"))
write_results <- function(project, grouping = "group") {
  res <- pc_results(project, grouping)
  root <- pc_dir(project, "results")
  tables <- file.path(root, "tables")
  dir.create(tables, recursive = TRUE, showWarnings = FALSE)
  for (n in names(res)) pc_save_csv(res[[n]], file.path(tables, paste0(gsub(" ", "_", tolower(n)), ".csv")))
  chart <- pc_cover_chart(res[["Cover by site"]], file.path(root, "Cover_by_site.png"))
  pc_write_workbook(res, file.path(root, "Results.xlsx"), project, chart)
  pc_write_start_page(project)
  invisible(res)
}

pc_results <- function(project, grouping = "group") {
  p <- project_points(project, grouping)
  done <- p[!is.na(p$label) & p$label != "", ]
  if (nrow(done) == 0L) {
    cli::cli_abort(c("There are no labeled points yet.", "i" = "Import points or label some first."))
  }
  # A site or transect that was not entered is shown as such, not dropped.
  for (col in c("site", "transect")) p[[col]] <- dplyr::coalesce(p[[col]], "Not entered")
  s <- project_status(project)
  tidy <- function(x, class = "category") {
    names(x)[names(x) %in% c("major_category", "clean_label")] <- class
    names(x)[names(x) == "image_id"] <- "photo"
    x
  }
  unit <- if (any(!is.na(project$photos$transect))) "transect" else "image_id"
  site <- summarize_sites(p, class_col = "major_category", unit = "image_id")
  names(site)[names(site) == "n_units"] <- "n_photos"
  trans <- summarize_transects(p, class_col = "major_category")
  names(trans)[names(trans) == "n_units"] <- "n_photos"
  species <- summarize_sites(p, class_col = "clean_label", unit = "image_id")
  names(species)[names(species) == "n_units"] <- "n_photos"
  used <- pc_retained_points(p, "major_category")
  about <- tibble::tribble(
    ~item, ~value,
    "Project", project$settings[["name"]],
    "Written", format(Sys.time(), "%Y-%m-%d %H:%M"),
    "pointcoral version", as.character(utils::packageVersion("pointcoral")),
    "Photos", as.character(s$photos),
    "Photos with labeled points", as.character(length(unique(done$image_id))),
    "Points used for cover", as.character(sum(used)),
    "Points left out", as.character(nrow(p) - sum(used)),
    "Points without a label", as.character(s$unlabeled),
    "Points flagged for another look", as.character(s$flagged),
    "Points moved", as.character(sum(project$points$moved)),
    "Labels left out of cover", paste(project$labels$name[!project$labels$include], collapse = ", "),
    "Cover for one photo", "Points in the category divided by all points used, times 100",
    "Cover for a site or transect", "Mean of its photos. SE is across photos.",
    "Shannon index", "Natural logarithm, from pooled points"
  )
  out <- list(
    "About" = about,
    "Cover by site" = tidy(site),
    "Cover by transect" = tidy(trans),
    "Cover by photo" = tidy(summarize_images(p, class_col = "major_category")),
    "Labels by site" = tidy(species, "label"),
    "Diversity" = summarize_diversity(p, by = c("site", "transect"), class_col = "clean_label")
  )
  notes <- summarize_notes(p, by = "site", class_col = "clean_label")
  if (nrow(notes) > 0L) out[["Notes"]] <- tidy(notes, "label")
  if (nrow(project$measurements) > 0L) {
    m <- project$measurements
    at <- match(m$image_id, project$photos$image_id)
    code <- dplyr::coalesce(project$labels$name[match(m$label, project$labels$label)], m$label)
    out[["Measurements"]] <- tibble::tibble(
      site = project$photos$site[at], transect = project$photos$transect[at], photo = m$image_id,
      kind = m$kind, label = code, name = m$name, size = m$value, unit = ifelse(is.na(m$value), NA, m$unit),
      percent_of_photo = m$percent_of_photo, size_px = m$size_px,
      scale = ifelse(is.na(m$px_per_cm), "No scale set", sprintf("%.2f pixels per cm", m$px_per_cm))
    )
    areas <- out[["Measurements"]][m$kind == "area", ]
    if (nrow(areas) > 0L) {
      areas$label <- dplyr::coalesce(areas$label, "No label")
      out[["Areas by label"]] <- areas |>
        dplyr::group_by(.data$label) |>
        dplyr::summarise(
          outlines = dplyr::n(), without_scale = sum(is.na(.data$size)),
          mean_cm2 = if (all(is.na(.data$size))) NA_real_ else mean(.data$size, na.rm = TRUE),
          total_cm2 = if (all(is.na(.data$size))) NA_real_ else sum(.data$size, na.rm = TRUE),
          mean_percent_of_photo = mean(.data$percent_of_photo, na.rm = TRUE), .groups = "drop"
        ) |>
        dplyr::arrange(dplyr::desc(.data$outlines))
    }
  }
  out[["Label list"]] <- project$labels
  cols <- c(
    "site", "transect", "depth_m", "survey_date", "image_id", "point_id", "x_px", "y_px",
    "label", "full_label", "group", "note", "flagged", "moved", "raw_label"
  )
  pts <- project_points(project, grouping)[, cols]
  names(pts)[names(pts) == "image_id"] <- "photo"
  names(pts)[names(pts) == "full_label"] <- "label_name"
  names(pts)[names(pts) == "raw_label"] <- "original_label"
  out[["Points"]] <- pts
  live <- project$history[!project$history$undone, setdiff(names(project$history), "undone")]
  if (nrow(live) > 0L) out[["Edit history"]] <- live
  out
}

# Look shared by the chart, workbook, report, and start page.
pc_ink <- "#12303A"
pc_teal <- "#0E6070"
pc_tape_yellow <- "#F5C93A"
pc_gray_text <- "#5B6B73"

# Column names as people read them. The CSV files keep the plain names.
pc_nice_names <- function(x, sheet = "") {
  mean_of <- if (sheet %in% c("Cover by site", "Cover by transect", "Labels by site")) "Mean cover (%)" else "Cover (%)"
  nice <- c(
    n_class = "Points with this label", n = "Points", n_points = "Points used", n_excluded = "Points left out", n_photos = "Photos",
    percent = mean_of, sd_percent = "SD", se_percent = "SE", percent_pooled = "Cover from pooled points (%)",
    depth_m = "Depth (m)", survey_date = "Date", point_id = "Point", x_px = "X (pixels)", y_px = "Y (pixels)",
    percent_of_photo = "Share of photo (%)", size_px = "Size in pixels", kind = "Type", photo = "Photo",
    mean_cm2 = "Mean area (cm\u00b2)", total_cm2 = "Total area (cm\u00b2)", mean_percent_of_photo = "Mean share of photo (%)",
    percent_of_class = "Share of label (%)", percent_of_points = "Share of points (%)"
  )
  out <- unname(nice[names(x)])
  plain <- gsub("_", " ", names(x))
  ifelse(is.na(out), paste0(toupper(substr(plain, 1, 1)), substring(plain, 2)), out)
}

# Mean and SE of every category at every site, side by side.
pc_cover_matrix <- function(site) {
  site$site <- as.character(site$site)
  avg <- sort(tapply(site$percent, as.character(site$category), mean), decreasing = TRUE)
  avg <- avg[avg > 0]
  sites <- unique(site$site)
  at <- function(col, s) site[[col]][match(paste(names(avg), s), paste(site$category, site$site))]
  list(
    category = names(avg), sites = sites,
    photos = vapply(sites, function(s) max(site$n_photos[site$site == s]), numeric(1)),
    mean = vapply(sites, function(s) dplyr::coalesce(as.numeric(at("percent", s)), 0), numeric(length(avg))) |> matrix(ncol = length(sites)),
    se = vapply(sites, function(s) as.numeric(at("se_percent", s)), numeric(length(avg))) |> matrix(ncol = length(sites))
  )
}

pc_write_workbook <- function(tables, file, project, chart) {
  wb <- openxlsx::createWorkbook()
  openxlsx::modifyBaseFont(wb, fontSize = 11, fontColour = "#1B2830", fontName = "Calibri")
  style <- openxlsx::createStyle
  head <- style(textDecoration = "bold", fontColour = "#FFFFFF", fgFill = pc_ink, wrapText = TRUE, valign = "center")
  one <- style(numFmt = "0.0")
  two <- style(numFmt = "0.00")

  # First page, to read and print.
  m <- pc_cover_matrix(tables[["Cover by site"]])
  n <- "Summary"
  about <- stats::setNames(tables[["About"]]$value, tables[["About"]]$item)
  num <- function(x) format(as.numeric(x), big.mark = ",", trim = TRUE)
  # No tab color here: together with fitToWidth, openxlsx writes a damaged file.
  openxlsx::addWorksheet(wb, n, gridLines = FALSE)
  openxlsx::writeData(wb, n, project$settings[["name"]], startRow = 1)
  openxlsx::addStyle(wb, n, style(fontSize = 20, textDecoration = "bold", fontColour = pc_ink), 1, 1)
  openxlsx::writeData(wb, n, paste0(
    "Percent cover from ", num(about[["Points used for cover"]]), " points on ", num(about[["Photos with labeled points"]]),
    " photos. Written ", format(Sys.time(), "%B %d, %Y"), "."
  ), startRow = 2)
  openxlsx::addStyle(wb, n, style(fontColour = pc_gray_text), 2, 1)
  row <- 4L
  look <- c("Points without a label", "Points flagged for another look", "Points moved")
  look <- look[as.numeric(about[look]) > 0]
  if (length(look) > 0L) {
    openxlsx::writeData(wb, n, data.frame(look, as.numeric(about[look])), startRow = row, colNames = FALSE)
    openxlsx::addStyle(wb, n, style(fgFill = "#FDF6DF"), row + seq_along(look) - 1L, 1:2, gridExpand = TRUE)
    row <- row + length(look) + 1L
  }
  k <- length(m$sites)
  openxlsx::writeData(wb, n, "Mean cover by site (%)", startRow = row)
  openxlsx::addStyle(wb, n, style(fontSize = 13, textDecoration = "bold", fontColour = pc_ink), row, 1)
  row <- row + 1L
  for (j in seq_len(k)) {
    col <- 2L * j
    openxlsx::writeData(wb, n, paste0(m$sites[j], " (", m$photos[j], if (m$photos[j] == 1) " photo)" else " photos)"), startRow = row, startCol = col)
    openxlsx::mergeCells(wb, n, cols = col:(col + 1L), rows = row)
    openxlsx::writeData(wb, n, data.frame(Mean = m$mean[, j], SE = m$se[, j]), startRow = row + 1L, startCol = col, keepNA = FALSE)
  }
  body <- row + 1L + seq_along(m$category)
  openxlsx::writeData(wb, n, data.frame(Category = m$category), startRow = row + 1L, startCol = 1)
  openxlsx::addStyle(wb, n, head, row:(row + 1L), seq_len(2L * k + 1L), gridExpand = TRUE)
  openxlsx::addStyle(wb, n, style(halign = "center", textDecoration = "bold", fontColour = "#FFFFFF", fgFill = pc_ink, wrapText = TRUE), row, 2:(2L * k + 1L))
  openxlsx::addStyle(wb, n, style(halign = "right", textDecoration = "bold", fontColour = "#FFFFFF", fgFill = pc_ink), row + 1L, 2:(2L * k + 1L))
  openxlsx::addStyle(wb, n, style(border = "bottom", borderColour = "#D9E1E4"), body, seq_len(2L * k + 1L), gridExpand = TRUE)
  openxlsx::addStyle(wb, n, one, body, 2:(2L * k + 1L), gridExpand = TRUE, stack = TRUE)
  openxlsx::addStyle(wb, n, style(fontColour = pc_gray_text), body, 2L * seq_len(k) + 1L, gridExpand = TRUE, stack = TRUE)
  # One scale for all sites, so that shades can be compared across the table.
  for (j in seq_len(k)) {
    openxlsx::conditionalFormatting(wb, n, cols = 2L * j, rows = body, type = "colourScale", style = c("#FFFFFF", "#7DB9C3"), rule = c(0, max(m$mean)))
  }
  openxlsx::setColWidths(wb, n, seq_len(2L * k + 1L), c(min(48, max(nchar(m$category), 22) + 3), rep(c(max(12, nchar(m$sites) + 6), 9), k)))
  openxlsx::setRowHeights(wb, n, row, 32)
  size <- pc_image_size(chart)
  wide <- min(10, size[1] / 200)
  openxlsx::insertImage(wb, n, chart, width = wide, height = wide * size[2] / size[1], startRow = max(body) + 2L, startCol = 1)
  openxlsx::pageSetup(wb, n, orientation = "landscape", fitToWidth = TRUE, fitToHeight = FALSE)

  # Every table, for filtering and further analysis.
  for (n in names(tables)) {
    x <- as.data.frame(tables[[n]])
    raw <- names(x)
    names(x) <- pc_nice_names(x, n)
    openxlsx::addWorksheet(wb, n, tabColour = if (grepl("^Cover|^Labels|^Diversity", n)) pc_teal else "#B9C6CB")
    openxlsx::writeData(wb, n, x, headerStyle = head, withFilter = n != "About" && nrow(x) > 0L, keepNA = FALSE)
    openxlsx::setRowHeights(wb, n, 1, 32)
    openxlsx::freezePane(wb, n, firstRow = TRUE)
    if (nrow(x) > 0L) {
      rows <- seq_len(nrow(x)) + 1L
      pct <- which(grepl("percent|cm2", raw) | raw == "size")
      idx <- which(raw %in% c("shannon", "evenness", "simpson"))
      if (length(pct)) openxlsx::addStyle(wb, n, one, rows, pct, gridExpand = TRUE)
      if (length(idx)) openxlsx::addStyle(wb, n, two, rows, idx, gridExpand = TRUE)
      if ("percent" %in% raw) openxlsx::conditionalFormatting(wb, n, cols = which(raw == "percent"), rows = rows, type = "databar", style = c("#8CC3CC", "#8CC3CC"), rule = c(0, 100), gradient = FALSE, border = FALSE)
      if ("scale" %in% raw && any(x$Scale == "No scale set")) {
        openxlsx::addStyle(wb, n, style(fgFill = "#FDF6DF"), rows[x$Scale == "No scale set"], which(raw == "scale"))
      }
      w <- vapply(seq_along(x), function(j) {
        v <- x[[j]]
        if (is.double(v)) v <- round(v, 2)
        max(nchar(c(names(x)[j], utils::head(as.character(v), 200))) / c(1.6, rep(1, min(nrow(x), 200))), na.rm = TRUE)
      }, numeric(1))
      openxlsx::setColWidths(wb, n, seq_along(x), pmin(pmax(w + 4, 10), 50))
    }
  }
  openxlsx::saveWorkbook(wb, file, overwrite = TRUE)
  file
}

# One panel per site, with the categories in the same order in each, so a row
# can be compared across sites. One color is enough because position says which
# category and which site a bar belongs to.
pc_cover_chart <- function(site, file, max_categories = 15) {
  m <- pc_cover_matrix(site)
  if (length(m$category) > max_categories) {
    keep <- seq_len(max_categories - 1L)
    rest <- length(m$category) - length(keep)
    m$mean <- rbind(m$mean[keep, , drop = FALSE], colSums(m$mean[-keep, , drop = FALSE]))
    m$se <- rbind(m$se[keep, , drop = FALSE], NA)
    m$category <- c(m$category[keep], paste("Other,", rest, "categories"))
  }
  # Long names go on the chart shortened; the tables have them in full.
  cats <- ifelse(nchar(m$category) > 34, paste0(substr(m$category, 1, 32), "..."), m$category)
  k <- length(m$sites)
  per <- if (k <= 4L) k else if (k <= 6L || k == 9L) 3L else 4L
  blocks <- ceiling(k / per)
  nc <- length(cats)
  label_in <- min(3, 0.35 + 0.078 * max(nchar(cats)))
  panel_in <- if (per == 1L) 5.5 else if (per == 2L) 3.4 else 2.5
  block_in <- 0.62 + 0.27 * nc
  W <- label_in + per * panel_in + 0.1
  H <- blocks * block_in + 0.55
  grDevices::png(file, width = W, height = H, units = "in", res = 200)
  on.exit(grDevices::dev.off())
  hi <- max(m$mean + dplyr::coalesce(m$se, 0), na.rm = TRUE)
  ticks <- pretty(c(0, hi), n = if (per > 2L) 3 else 5)
  ticks <- ticks[ticks <= hi * 1.02]
  graphics::layout(
    rbind(
      do.call(rbind, lapply(seq_len(blocks), function(b) (b - 1L) * (per + 1L) + seq_len(per + 1L))),
      rep(blocks * (per + 1L) + 1L, per + 1L)
    ),
    widths = c(label_in, rep(panel_in, per)), heights = c(rep(block_in, blocks), 0.55)
  )
  y <- rev(seq_len(nc))
  room <- hi * if (per > 2L) 1.32 else 1.18
  mar <- c(1.3, 0.2, 2.6, 0.4)
  open <- function(x) {
    graphics::par(mar = mar, family = "sans", cex = 0.83)
    graphics::plot(NULL, xlim = x, ylim = c(0.4, nc + 0.6), axes = FALSE, xlab = "", ylab = "", xaxs = "i", yaxs = "i")
  }
  for (b in seq_len(blocks)) {
    open(c(0, 1))
    graphics::text(0.97, y, cats, adj = c(1, 0.5), col = "#1B2830", xpd = NA)
    for (q in seq_len(per)) {
      j <- (b - 1L) * per + q
      if (j > k) {
        graphics::plot.new()
        next
      }
      open(c(0, room))
      graphics::abline(v = ticks, col = "#E4EAEC", lwd = 1)
      v <- m$mean[, j]
      e <- m$se[, j]
      graphics::rect(0, y - 0.3, v, y + 0.3, col = pc_teal, border = NA)
      has <- !is.na(e) & e > 0
      if (any(has)) graphics::segments(pmax(0, v - e)[has], y[has], (v + e)[has], y[has], col = pc_ink, lwd = 1.6)
      graphics::text(v + dplyr::coalesce(e, 0) + hi * 0.02, y, sprintf("%.1f", v), adj = c(0, 0.5), col = ifelse(v == 0, "#9AA7AD", "#1B2830"), cex = 0.92, xpd = NA)
      graphics::segments(0, 0.4, 0, nc + 0.6, col = "#9AA7AD", lwd = 1.2)
      graphics::axis(1, at = ticks, labels = ticks, tick = FALSE, line = -0.9, col.axis = pc_gray_text, cex.axis = 0.88)
      title <- m$sites[j]
      if (nchar(title) > 26 && per > 1L) title <- paste0(substr(title, 1, 24), "...")
      graphics::mtext(title, side = 3, line = 1.1, adj = 0, font = 2, cex = 0.83, col = pc_ink)
      graphics::mtext(paste(m$photos[j], if (m$photos[j] == 1) "photo" else "photos"), side = 3, line = 0.15, adj = 0, cex = 0.7, col = pc_gray_text)
    }
  }
  graphics::par(mar = c(0, 0.6, 0, 0.4), cex = 0.83)
  graphics::plot.new()
  graphics::text(0, 0.45, if (any(m$se > 0, na.rm = TRUE)) "Mean percent cover. Dark lines are one standard error across photos." else "Percent cover.", adj = c(0, 0.5), col = pc_gray_text, cex = 0.92)
  invisible(file)
}

pc_attr <- function(x) gsub("\"", "&quot;", pc_esc(x), fixed = TRUE)

pc_esc <- function(x) {
  x <- as.character(x)
  x[is.na(x)] <- ""
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  gsub(">", "&gt;", x, fixed = TRUE)
}

pc_html_table <- function(x, digits = 1) {
  x <- as.data.frame(x, check.names = FALSE)
  num <- vapply(x, is.numeric, logical(1))
  whole <- vapply(x, function(v) is.numeric(v) && all(v == round(v), na.rm = TRUE), logical(1))
  for (j in which(num)) {
    x[[j]] <- ifelse(is.na(x[[j]]), "", if (whole[j]) format(x[[j]], trim = TRUE) else formatC(x[[j]], format = "f", digits = digits))
  }
  cls <- ifelse(num, " class=\"num\"", "")
  row <- function(v, tag) paste0("<tr>", paste0("<", tag, cls, ">", v, "</", tag, ">", collapse = ""), "</tr>")
  body <- if (nrow(x) > 0L) apply(as.matrix(as.data.frame(lapply(x, pc_esc))), 1, row, tag = "td") else character()
  c("<table><thead>", row(pc_esc(gsub("_", " ", names(x))), "th"), "</thead><tbody>", body, "</tbody></table>")
}

pc_html_page <- function(title, body, lead = NULL) {
  c(
    "<!DOCTYPE html>", "<html lang=\"en\"><head><meta charset=\"utf-8\">",
    "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">",
    paste0("<title>", pc_esc(title), "</title>"), "<style>",
    "*{box-sizing:border-box}body{font:16px/1.6 -apple-system,'Segoe UI',Helvetica,Arial,sans-serif;color:#1b2830;margin:0;background:#fff}",
    "header{background:#12303a;color:#fff;padding:38px 0 30px;border-bottom:6px solid #f5c93a}header>div,main{max-width:940px;margin:0 auto;padding:0 28px}",
    "h1{font-size:32px;line-height:1.2;margin:0;font-weight:650;letter-spacing:-.01em}header p{margin:8px 0 0;color:#c4d3d8}",
    "main{padding-top:14px;padding-bottom:70px}h2{font-size:21px;margin:40px 0 10px;font-weight:650;color:#12303a}p,li{max-width:74ch}",
    "table{border-collapse:collapse;width:100%;font-size:14.5px;margin:14px 0}th,td{text-align:left;padding:7px 12px 7px 0;border-bottom:1px solid #e1e8ea;vertical-align:top}",
    "th{border-bottom:2px solid #12303a;font-weight:600;vertical-align:bottom}.num{text-align:right;font-variant-numeric:tabular-nums;white-space:nowrap}",
    ".se,.muted{color:#5b6b73}.muted,figcaption,.cap{font-size:14px}figcaption,.cap{color:#5b6b73;margin:6px 0 0;max-width:80ch}figure{margin:14px 0}img{max-width:100%;display:block}a{color:#0e6070}",
    ".scroll{overflow-x:auto}.check{border-left:5px solid #f5c93a;background:#fdf8e7;padding:12px 18px;margin:26px 0}.check ul{margin:4px 0;padding-left:20px}.check p{margin:0}",
    ".photos{display:grid;grid-template-columns:repeat(auto-fit,minmax(270px,1fr));gap:16px}.photos figure{margin:0}",
    ".tape{height:16px;border-radius:2px;background:linear-gradient(#f5c93a,#f5c93a) 0/var(--done) 100% no-repeat,#e4eaec;position:relative;margin:20px 0 6px}",
    ".tape:after{content:'';position:absolute;inset:0;background:repeating-linear-gradient(90deg,transparent 0,transparent calc(2% - 1px),rgba(18,48,58,.5) calc(2% - 1px),rgba(18,48,58,.5) 2%) 0 0/100% 5px no-repeat,repeating-linear-gradient(90deg,transparent 0,transparent calc(10% - 1.5px),rgba(18,48,58,.8) calc(10% - 1.5px),rgba(18,48,58,.8) 10%) 0 0/100% 10px no-repeat}",
    ".done{color:#2c7a4b;font-weight:600}.todo{color:#5b6b73}.next{font-weight:600;color:#12303a}",
    "@media print{header{background:none;color:#12303a;padding:0 0 14px}header p{color:#5b6b73}header>div,main{padding-left:0;padding-right:0}h2{break-after:avoid}figure,tr,.check{break-inside:avoid}}",
    "</style></head><body>",
    paste0("<header><div><h1>", pc_esc(title), "</h1>", if (!is.null(lead)) paste0("<p>", lead, "</p>"), "</div></header><main>"), body, "</main></body></html>"
  )
}

# Cover as a table with one column per site: mean, then SE in gray.
# Long lists end in one line for the rest. The workbook has every category.
pc_cover_html <- function(site, plain = FALSE, most = 25L) {
  m <- pc_cover_matrix(site)
  gray <- function(x) if (plain) x else paste0("<span class=\"se\">", x, "</span>")
  cell <- function(v, e) {
    out <- ifelse(v == 0, gray("0"), ifelse(v < 0.05, "&lt;0.1", sprintf("%.1f", v)))
    ifelse(is.na(e) | v < 0.05, out, paste0(out, gray(sprintf(" \u00b1 %.1f", e))))
  }
  row <- function(name, v, e = NA_real_) {
    paste0("<tr><td>", pc_esc(name), "</td>", paste0("<td class=\"num\">", cell(v, e), "</td>", collapse = ""), "</tr>")
  }
  n <- length(m$category)
  top <- if (n > most + 5L) seq_len(most) else seq_len(n)
  rows <- vapply(top, function(i) row(m$category[i], m$mean[i, ], m$se[i, ]), character(1))
  if (n > length(top)) {
    rows <- c(rows, row(paste0("Other, ", n - length(top), " categories"), colSums(m$mean[-top, , drop = FALSE])))
  }
  c(
    "<div class=\"scroll\"><table><thead><tr><th>Category</th>",
    paste0("<th class=\"num\">", pc_esc(m$sites), "<br><span class=\"se\">", m$photos, ifelse(m$photos == 1, " photo", " photos"), "</span></th>"),
    "</tr></thead><tbody>", rows, "</tbody></table></div>"
  )
}

#' Write a report
#'
#' Writes a short report with methods text, tables, a cover chart, and what to
#' cite. It uses the current points, and also updates `6_results`.
#'
#' @param project A project.
#' @param format `"html"` or `"word"`. Word needs pandoc, which comes with
#'   RStudio.
#' @param grouping Grouping to use for categories.
#'
#' @return Path of the report.
#' @export
#'
#' @examples
#' project <- create_project(file.path(tempdir(), "Report_Example"))
#' project <- add_points(project, system.file("extdata", package = "pointcoral"))
#' write_report(project)
write_report <- function(project, format = c("html", "word"), grouping = "group") {
  format <- match.arg(format)
  if (format == "word" && !(requireNamespace("rmarkdown", quietly = TRUE) && rmarkdown::pandoc_available())) {
    cli::cli_abort(c(
      "Word reports need the rmarkdown package and pandoc.",
      "i" = "Run this in RStudio after {.code install.packages(\"rmarkdown\")}, or use {.code format = \"html\"}."
    ))
  }
  res <- write_results(project, grouping)
  root <- pc_dir(project, "results")
  s <- project_status(project)
  p <- project$points
  photos <- project$photos[project$photos$image_id %in% p$image_id, ]
  per <- table(p$image_id)
  per <- if (length(unique(per)) == 1L) per[[1]] else paste(range(per), collapse = " to ")
  sites <- unique(stats::na.omit(photos$site))
  trans <- unique(paste(photos$site, photos$transect)[!is.na(photos$transect)])
  num <- function(x) format(x, big.mark = ",")
  many <- function(n, word) paste(num(n), if (n == 1) word else paste0(word, "s"))
  out <- res[["About"]]$value[res[["About"]]$item == "Labels left out of cover"]
  layout <- if ("point_layout" %in% names(project$settings)) paste0(" Points were placed with the ", sub(",.*", "", project$settings[["point_layout"]]), " layout.") else ""
  methods <- paste0(
    "Experts labeled ", many(nrow(p), "point"), " on ", many(nrow(photos), "photo"),
    " (", per, " per photo)",
    if (length(sites) > 0L) paste0(" from ", many(length(sites), "site")) else "",
    if (length(trans) > 0L) paste0(" and ", many(length(trans), "transect")) else "", ".", layout,
    " Percent cover for each photo was the number of points in a category divided by the number of points used, times 100.",
    if (!is.na(out) && nzchar(out)) paste0(" Points on ", pc_and(tolower(strsplit(out, ", ", fixed = TRUE)[[1]])), " were left out.") else "",
    " Site and transect values are means across photos with standard errors.",
    " Calculations used the R package pointcoral, version ", utils::packageVersion("pointcoral"), "."
  )
  warn <- c(
    if (s$unlabeled > 0) paste(many(s$unlabeled, "point"), "had no label and did not count."),
    if (s$flagged > 0) paste(many(s$flagged, "point"), "still flagged for another look."),
    if (s$without_transect > 0) paste(many(s$without_transect, "photo"), "had no transect entered."),
    if (sum(p$moved) > 0) paste(many(sum(p$moved), "point"), "moved after import. Reasons are in the edit history.")
  )
  word <- format == "word"
  root_path <- pc_normalize_path(root)
  picture <- function(f, alt, type = "image/jpeg", width = 620) {
    src <- if (word) pc_normalize_path(f) else paste0("data:", type, ";base64,", pc_base64(f))
    paste0("<img alt=\"", pc_attr(alt), "\" src=\"", src, "\"", if (word) paste0(" width=\"", width, "\""), ">")
  }
  # Numbers are filled in at the end, in the order the tables appear.
  caption <- function(text) paste0("<p class=\"cap\"><strong>Table @@.</strong> ", text, "</p>")
  nice <- function(x, sheet = "", digits = 1) {
    names(x) <- pc_nice_names(x, sheet)
    c("<div class=\"scroll\">", pc_html_table(x, digits), "</div>")
  }
  any_se <- any(!is.na(res[["Cover by site"]]$se_percent))
  # One example photo from each of up to three sites.
  show <- photos[!is.na(photos$image_path) & !pc_is_damaged_photo(photos$image_path) & photos$image_id %in% p$image_id[!is.na(p$x_px)], ]
  show <- show[file.exists(show$image_path), ]
  show <- show[order(duplicated(dplyr::coalesce(show$site, "")), !show$image_id %in% project$measurements$image_id), ]
  show <- show[seq_len(min(if (word) 2L else 3L, nrow(show))), ]
  examples <- vapply(seq_len(nrow(show)), function(i) {
    f <- tempfile(fileext = ".jpg")
    pc_draw_overlay(project, show$image_id[i], f, width = 900L, text = FALSE, legend = FALSE)
    paste0(
      "<figure>", picture(f, paste("Photo", show$image_id[i], "with its points"), width = 430), "<figcaption>", pc_esc(show$image_id[i]),
      if (!is.na(show$site[i])) paste0(", ", pc_esc(show$site[i])) else "", "</figcaption></figure>"
    )
  }, character(1))
  m <- project$measurements
  measured <- if (nrow(m) > 0L) {
    bare <- sum(is.na(m$px_per_cm))
    a <- res[["Areas by label"]]
    len <- res[["Measurements"]][m$kind == "length", c("photo", "label", "name", "size", "unit", "scale")]
    c(
      "<h2>Outlines and lengths</h2>",
      paste0("<p>", many(sum(m$kind == "area"), "area"), " and ", many(sum(m$kind == "length"), "length"), " were drawn on ", many(length(unique(m$image_id)), "photo"), ".",
        if (bare > 0L) paste0(" No scale was set for ", num(bare), " of them, so ", if (bare == 1L) "its size is" else "their sizes are", " given only as a share of the photo or in pixels.") else "", "</p>"),
      if (!is.null(a)) {
        a$without_scale[a$without_scale == 0] <- NA
        if (all(is.na(a$without_scale))) a$without_scale <- NULL
        for (col in c("mean_cm2", "total_cm2")) if (all(is.na(a[[col]]))) a[[col]] <- NULL
        c(nice(a), caption("Outlined areas by label."))
      },
      if (nrow(len) > 0L) c(nice(utils::head(len, 25)), caption(if (nrow(len) > 25L) paste("The first 25 of", nrow(len), "lengths. The rest are in the workbook.") else "Lengths."))
    )
  }
  div <- res[["Diversity"]]
  by_site <- nrow(div) > 15L
  if (by_site) {
    q <- project_points(project, grouping)
    q$site <- dplyr::coalesce(q$site, "Not entered")
    div <- summarize_diversity(q, by = "site", class_col = "clean_label")
  }
  div <- div[, names(div) != "n_points"]
  cover <- pc_cover_html(res[["Cover by site"]], plain = word)
  body <- c(
    if (length(warn) > 0L) c("<div class=\"check\"><p><strong>Before you use these results</strong></p><ul>", paste0("<li>", pc_esc(warn), "</li>"), "</ul></div>"),
    "<h2>Cover by site</h2>",
    paste0("<figure>", picture(file.path(root, "Cover_by_site.png"), "Bar chart of mean cover by category and site", "image/png"),
      "<figcaption><strong>Figure 1.</strong> Mean percent cover by site.", if (any_se) " Lines are one standard error across photos." else "", "</figcaption></figure>"),
    cover,
    caption(paste0("Percent cover by site.", if (any_se) " Mean \u00b1 standard error across photos." else "", if (any(grepl("<td>Other, ", cover, fixed = TRUE))) " The workbook lists every category." else "")),
    if (length(examples) > 0L) c("<h2>Example photos</h2>", if (!word) "<div class=\"photos\">", examples, if (!word) "</div>"),
    measured,
    "<h2>Diversity</h2>", nice(div, digits = 2), caption(paste0("Richness, Shannon index, evenness, and Simpson index from pooled points.", if (by_site) " Values for each transect are in the workbook." else "")),
    if (!is.null(res[["Notes"]])) {
      notes <- as.data.frame(res[["Notes"]])
      total <- nrow(notes)
      notes <- utils::head(notes[order(-notes$n), ], 20)
      c("<h2>Notes on points</h2>", nice(notes), caption(paste0("Notes recorded at points, such as disease.", if (total > 20L) paste0(" The 20 most common of ", total, ". The rest are in the workbook.") else "")))
    },
    "<h2>Methods</h2>", paste0("<p>", pc_esc(methods), "</p>"),
    "<h2>References</h2>",
    "<p>Cordero, E. (2026). pointcoral: Local Point-Count Processing for Coral Photoquadrats. R package. https://doi.org/10.32614/CRAN.package.pointcoral</p>",
    if (any(grepl("^cpce", p$source_format))) "<p>Kohler, K. E., and Gill, S. M. (2006). Coral Point Count with Excel extensions (CPCe). Computers &amp; Geosciences, 32(9), 1259-1269. https://doi.org/10.1016/j.cageo.2005.11.009</p>"
  )
  tables <- grep("@@", body, fixed = TRUE)
  for (i in seq_along(tables)) body[tables[i]] <- sub("@@", i, body[tables[i]], fixed = TRUE)
  if (word) body <- gsub("class=\"num\"", "align=\"right\"", body, fixed = TRUE)
  lead <- paste0(
    many(nrow(p), "point"), " on ", many(nrow(photos), "photo"), if (length(sites) > 0L) paste0(" from ", many(length(sites), "site")) else "",
    ". Written ", format(Sys.time(), "%B %d, %Y"), "."
  )
  if (word) {
    html <- tempfile(fileext = ".html")
    writeLines(enc2utf8(c(
      "<html><head><meta charset=\"utf-8\"><title></title></head><body>", paste0("<h1>", pc_esc(project$settings[["name"]]), "</h1><p>", lead, "</p>"), body, "</body></html>"
    )), html, useBytes = TRUE)
    doc <- file.path(root, "Report.docx")
    look <- system.file("templates", "report.docx", package = "pointcoral")
    rmarkdown::pandoc_convert(pc_normalize_path(html),
      to = "docx", output = file.path(root_path, "Report.docx"),
      options = if (nzchar(look)) paste0("--reference-doc=", look)
    )
    pc_write_start_page(project)
    return(doc)
  }
  html <- file.path(root, "Report.html")
  writeLines(enc2utf8(pc_html_page(project$settings[["name"]], body, lead)), html, useBytes = TRUE)
  pc_write_start_page(project)
  html
}

pc_and <- function(x) {
  n <- length(x)
  if (n < 2L) x else if (n == 2L) paste(x, collapse = " and ") else paste0(paste(x[-n], collapse = ", "), ", and ", x[n])
}

pc_base64 <- function(file) {
  b <- as.integer(readBin(file, "raw", file.size(file)))
  pad <- (3L - length(b) %% 3L) %% 3L
  b <- matrix(c(b, rep(0L, pad)), nrow = 3)
  code <- c(LETTERS, letters, 0:9, "+", "/")
  v <- b[1, ] * 65536L + b[2, ] * 256L + b[3, ]
  out <- rbind(v %/% 262144L, (v %/% 4096L) %% 64L, (v %/% 64L) %% 64L, v %% 64L)
  out <- code[out + 1L]
  if (pad > 0L) out[length(out) - seq_len(pad) + 1L] <- "="
  paste(out, collapse = "")
}

#' Export points for other programs
#'
#' Writes files to `7_exports`, using the current labels and positions.
#'
#' @param project A project.
#' @param to `"coralnet"`, `"table"` (one plain CSV that any program can read),
#'   or `"training"` (labels, patches, and masks for image models).
#' @param grouping Grouping used as the class for `"training"`.
#' @param ... For `"training"`, passed to [write_pointcoral_dataset()].
#'
#' @return Path of the file or folder.
#' @export
#'
#' @examples
#' project <- create_project(file.path(tempdir(), "Export_Example"))
#' project <- add_points(project, system.file("extdata", package = "pointcoral"))
#' export_points(project, "coralnet")
export_points <- function(project, to = c("coralnet", "table", "training"), grouping = "group", ...) {
  to <- match.arg(to)
  p <- project_points(project, grouping)
  p <- p[!is.na(p$label) & p$label != "", ]
  if (nrow(p) == 0L) cli::cli_abort("There are no labeled points to export.")
  root <- pc_dir(project, "exports")
  out <- switch(to,
    coralnet = export_coralnet_points(p, file.path(root, "coralnet"), class_col = "label"),
    table = pc_save_csv(p[, c("image_id", "image_file", "site", "transect", "depth_m", "survey_date", "point_id", "x_px", "y_px", "label", "full_label", "group", "note")], file.path(root, "points_table.csv")),
    training = {
      p <- p[!is.na(p$image_path) & !is.na(p$x_px), ]
      if (nrow(p) == 0L) cli::cli_abort("Training files need photos and point positions.")
      p$include_in_ml <- p$include_in_analysis
      dir <- file.path(root, "training")
      write_pointcoral_dataset(p, image_root = dirname(p$image_path[1]), out_dir = dir, class_col = "ml_class", ...)
      dir
    }
  )
  pc_write_start_page(project)
  out
}

#' Draw overlays for every photo in a project
#'
#' Writes one image per photo to `4_quality_check/overlays`, with points colored
#' by label, the outlines and lengths you drew, and a key.
#'
#' @param project A project.
#' @param image_id Photos to draw. Defaults to all photos with points or
#'   outlines.
#'
#' @return Paths of the overlays.
#' @export
#'
#' @examples
#' project <- create_project(file.path(tempdir(), "Overlay_Example"))
#' project <- add_points(project, system.file("extdata", package = "pointcoral"))
#' write_overlays(project, "H_211_E_U-1")
write_overlays <- function(project, image_id = NULL) {
  p <- project$points[!is.na(project$points$x_px), ]
  if (is.null(image_id)) image_id <- unique(c(p$image_id, project$measurements$image_id))
  ph <- project$photos[match(image_id, project$photos$image_id), ]
  ph <- ph[!is.na(ph$image_path), ]
  root <- pc_dir(project, "quality", "overlays")
  bad <- character()
  out <- vapply(ph$image_id, function(id) {
    f <- pc_draw_overlay(project, id, file.path(root, paste0(pc_file_name(id), ".jpg")))
    if (is.na(f)) bad <<- c(bad, id)
    f
  }, character(1), USE.NAMES = FALSE)
  pc_warn_unreadable(bad)
  pc_write_start_page(project)
  out[!is.na(out)]
}

# One photo with its points and outlines, and a key under it. NA if the photo
# cannot be opened.
pc_draw_overlay <- function(project, id, file, width = 1600L, text = TRUE, legend = TRUE) {
  ph <- project$photos[match(id, project$photos$image_id), ]
  img <- tryCatch(pc_read_small(ph$image_path, as.integer(min(width, ph$image_width))), error = function(e) NULL)
  if (is.null(img)) {
    return(NA_character_)
  }
  q <- project$points[project$points$image_id == id & !is.na(project$points$x_px), ]
  m <- project$measurements[project$measurements$image_id == id, ]
  colors <- stats::setNames(project$labels$color, project$labels$label)
  W <- min(width, ph$image_width)
  k <- W / ph$image_width
  H <- round(ph$image_height * k)
  u <- max(0.65, W / 1600)
  # The key: every label on the photo with its count, in as many lines as needed.
  used <- sort(table(q$label), decreasing = TRUE)
  name <- project$labels$name[match(names(used), project$labels$label)]
  key <- paste0(names(used), ifelse(is.na(name) | name == names(used), "", paste0(" ", name)), ", ", used)
  wide <- (nchar(key) * 11.5 + 52) * u
  line <- x0 <- numeric(length(key))
  at <- 24 * u
  row <- 0
  for (i in seq_along(key)) {
    if (at + wide[i] > W && at > 24 * u) {
      row <- row + 1
      at <- 24 * u
    }
    line[i] <- row
    x0[i] <- at
    at <- at + wide[i]
  }
  bar <- if (legend) round((70 + 34 * (row + 1)) * u) else 0
  halo <- function(x, y, label, col = "white", ...) {
    for (o in list(c(-1, 0), c(1, 0), c(0, -1), c(0, 1), c(1, 1), c(-1, -1))) graphics::text(x + 1.2 * u * o[1], y + 1.2 * u * o[2], label, col = "#0C1A1F", ...)
    graphics::text(x, y, label, col = col, ...)
  }
  pc_draw_canvas(file, W, H + bar, pc_ink, function() {
    graphics::rasterImage(grDevices::as.raster(img), 0, H, W, 0)
    for (i in seq_len(nrow(m))) {
      x <- pc_split_num(m$x_px[i]) * k
      y <- pc_split_num(m$y_px[i]) * k
      col <- unname(colors[m$label[i]]) %|na|% pc_tape_yellow
      if (m$kind[i] == "area") {
        graphics::polygon(x, y, border = "#0C1A1F", lwd = 6 * u)
        graphics::polygon(x, y, border = col, col = grDevices::adjustcolor(col, 0.18), lwd = 3 * u)
      } else {
        graphics::lines(x, y, col = "#0C1A1F", lwd = 6 * u)
        graphics::lines(x, y, col = col, lwd = 3 * u)
      }
      if (text) {
        size <- if (!is.na(m$value[i])) paste(format(round(m$value[i], 1), nsmall = 1), if (m$kind[i] == "area") "cm\u00b2" else "cm") else if (m$kind[i] == "area") paste0(round(m$percent_of_photo[i], 1), "% of photo") else paste(round(m$size_px[i]), "pixels")
        halo(mean(range(x)), mean(range(y)), paste(c(m$name[i] %|na|% (m$label[i] %|na|% ""), size), collapse = "\n"), cex = 1.35 * u, font = 2)
      }
    }
    x <- (q$x_px + 0.5) * k
    y <- (q$y_px + 0.5) * k
    pc_draw_dots(x, y, q, "label", colors, cex = if (text) 1.9 * u else 2.8 * u)
    if (text && nrow(q) > 0L) {
      halo(x, y, q$label, col = ifelse(q$flagged, "#FF8A80", "white"), pos = ifelse(x > W * 0.93, 2, 4), cex = 1.05 * u, offset = 0.45)
    }
    if (legend) {
      graphics::text(24 * u, H + 34 * u, id, adj = c(0, 0.5), col = "white", font = 2, cex = 1.7 * u)
      where <- c(ph$site, ph$transect, if (!is.na(ph$depth_m)) paste(ph$depth_m, "m"))
      where <- paste(c(where[!is.na(where)], paste(nrow(q), "points")), collapse = ", ")
      graphics::text(W - 24 * u, H + 34 * u, where, adj = c(1, 0.5), col = "#C4D3D8", cex = 1.4 * u)
      if (length(key) > 0L) {
        yy <- H + (76 + 34 * line) * u
        graphics::points(x0 + 8 * u, yy, pch = 21, bg = colors[names(used)], col = "white", cex = 1.5 * u)
        graphics::text(x0 + 24 * u, yy, key, adj = c(0, 0.5), col = "white", cex = 1.45 * u)
      }
    }
  })
  file
}

# START_HERE.html ------------------------------------------------------------

#' @rdname project_status
#' @export
project_steps <- function(project) {
  s <- project_status(project)
  n <- function(x) format(x, big.mark = ",", trim = TRUE)
  book <- pc_dir(project, "results", "Results.xlsx")
  wrote <- file.exists(book)
  tibble::tribble(
    ~step, ~done, ~detail, ~file, ~tab,
    "Add photos", s$photos > 0, paste(n(s$photos), "photos"), "1_photos", "Import",
    "Import or place points", s$points > 0, paste(n(s$points), "points"), "3_points", "Import",
    "Enter site and transect", s$photos > 0 && s$without_transect == 0,
    if (s$photos > 0) paste(n(s$photos - s$without_transect), "of", n(s$photos), "photos have a transect") else "",
    "1_photos/photo_list.csv", "Import",
    "Check label names and groups", "labels_checked" %in% names(project$settings), paste(nrow(project$labels), "labels"),
    "3_points/label_list.csv", "Labels",
    "Label every point", s$points > 0 && s$unlabeled == 0,
    if (s$points > 0) paste(n(s$points - s$unlabeled), "of", n(s$points), "labeled") else "", "3_points/points.csv", "Points",
    "Review photos", s$photos > 0 && s$photos_reviewed == s$photos && s$flagged == 0,
    paste0(n(s$photos_reviewed), " of ", n(s$photos), " reviewed, ", n(s$flagged), " points flagged"), "4_quality_check", "Points",
    "Write results", wrote, if (wrote) paste("Last written", format(file.mtime(book), "%b %d, %Y %H:%M")) else "", "6_results", "Results"
  )
}

pc_write_start_page <- function(project) {
  steps <- project_steps(project)
  first <- which(!steps$done)[1]
  s <- project_status(project)
  num <- function(x) format(x, big.mark = ",", trim = TRUE)
  rows <- sprintf(
    "<tr><td><a href=\"%s\">%s</a></td><td class=\"muted\">%s</td><td class=\"%s</td></tr>", steps$file, steps$step, pc_esc(steps$detail),
    ifelse(steps$done, "done\">Done", ifelse(seq_len(nrow(steps)) %in% first, "next\">Next", "todo\">To do"))
  )
  files <- c(
    "Results workbook" = "6_results/Results.xlsx", "Report" = "6_results/Report.html",
    "Report (Word)" = "6_results/Report.docx", "Cover chart" = "6_results/Cover_by_site.png",
    "Current points" = "3_points/points.csv", "Label list" = "3_points/label_list.csv",
    "Edit history" = "4_quality_check/edit_history.csv", "Photo list" = "1_photos/photo_list.csv"
  )
  files <- files[file.exists(file.path(project$path, files))]
  body <- c(
    if (s$points > 0) {
      paste0(
        "<div class=\"tape\" style=\"--done:", round(100 * (s$points - s$unlabeled) / s$points, 1), "%\"></div><p class=\"muted\">",
        num(s$points - s$unlabeled), " of ", num(s$points), " points labeled</p>"
      )
    },
    "<p>To continue, open <code>Open_project.R</code> in RStudio and click Source.</p>",
    "<h2>Steps</h2>", "<table><tbody>", rows, "</tbody></table>",
    if (length(files) > 0L) c("<h2>Files</h2>", "<ul>", paste0("<li><a href=\"", files, "\">", names(files), "</a></li>"), "</ul>"),
    "<h2>Folders</h2>",
    pc_html_table(data.frame(
      Folder = unname(pc_project_dirs),
      Contents = c(
        "Photo list, and the photos if you copied them", "The files you imported. These never change.",
        "Current points, outlines, label list, and backups", "Overlays, photo checks, and edit history",
        "Contact sheets and transect strips", "Tables, chart, Excel workbook, and report",
        "Files for CoralNet and model training"
      )
    ))
  )
  writeLines(
    enc2utf8(pc_html_page(project$settings[["name"]], body, paste0("Updated ", format(Sys.time(), "%B %d, %Y at %H:%M")))),
    file.path(project$path, "START_HERE.html"),
    useBytes = TRUE
  )
}
