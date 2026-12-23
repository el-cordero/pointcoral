#' Read a label list
#'
#' Reads the list of codes used to label points, with their full names and
#' categories. It accepts a CPCe code file (`.txt`) or any CSV, TSV, or Excel
#' table with a code column and, optionally, name and category columns.
#'
#' Every code gets one row. When a list places the same code in more than one
#' category, pointcoral does not choose between them. The code keeps a category
#' of its own, named after the label, and you can group it later with
#' [group_labels()] or [set_groups()].
#'
#' @param path Path to the label list.
#'
#' @return A tibble with `label` (the code), `name`, `group`, `color`, and
#'   `include`. Tape, wand, and shadow codes have `include = FALSE`, so they
#'   are left out of percent cover. Notes from a CPCe code file, such as disease
#'   codes, are in the `"notes"` attribute.
#' @export
#'
#' @examples
#' codes <- tempfile(fileext = ".txt")
#' writeLines(c(
#'   "2", '"C","Coral"', '"TWS","Tape, wand, shadow"',
#'   '"AA","Agaricia agaricites","C"', '"TAPE","Tape","TWS"',
#'   "NOTES,NOTES,NOTES", '"BL","Bleached coral point","NA"'
#' ), codes)
#' read_label_list(codes)
read_label_list <- function(path) {
  if (!file.exists(path)) {
    cli::cli_abort("Label list does not exist: {.file {path}}")
  }
  notes <- NULL
  if (tolower(tools::file_ext(path)) == "txt" && pc_is_cpce_codefile(path)) {
    parsed <- pc_parse_cpce_codefile(path)
    out <- parsed$labels
    notes <- parsed$notes
  } else {
    out <- pc_parse_label_table(path)
  }

  out <- out[!is.na(out$label) & out$label != "" & tolower(out$label) != "blank", , drop = FALSE]
  out$name <- ifelse(is.na(out$name) | out$name == "", out$label, out$name)
  out$group <- ifelse(is.na(out$group) | out$group == "", out$name, out$group)

  n_groups <- tapply(out$group, out$label, function(g) length(unique(g)))
  shared <- names(n_groups)[n_groups > 1]
  if (length(shared) > 0L) {
    out$group[out$label %in% shared] <- out$name[match(out$label[out$label %in% shared], out$label)]
    cli::cli_inform(c(
      "Listed under more than one category, so kept separate: {.val {shared}}.",
      "i" = "Group them any way you like with {.fn group_labels} or {.fn set_groups}."
    ))
  }
  out <- out[!duplicated(out$label), , drop = FALSE]
  if (nrow(out) == 0L) {
    cli::cli_abort("No labels found in {.file {path}}.")
  }

  if (!"include" %in% names(out)) {
    out$include <- !grepl("tape|wand|shadow|^TWS$", out$group, ignore.case = TRUE)
  }
  if (!"color" %in% names(out)) {
    out$color <- pc_palette(nrow(out))
  }
  out <- tibble::as_tibble(out)[, c("label", "name", "group", "color", "include")]
  attr(out, "notes") <- notes
  out
}

pc_is_cpce_codefile <- function(path) {
  x <- trimws(readLines(path, n = 3L, warn = FALSE))
  length(x) >= 2L && grepl("^[0-9]+$", x[1]) && grepl('^"', x[2])
}

pc_parse_cpce_codefile <- function(path) {
  x <- trimws(readLines(path, warn = FALSE))
  x <- iconv(x, from = "latin1", to = "UTF-8", sub = "")
  x <- x[x != ""]
  n <- as.integer(x[1])
  split_row <- function(z) {
    if (length(z) == 0L) {
      return(matrix(character(), ncol = 3))
    }
    t(vapply(z, function(line) {
      v <- scan(text = line, what = "", sep = ",", quote = '"', quiet = TRUE, strip.white = TRUE, na.strings = character())
      c(v, "", "", "")[1:3]
    }, character(3), USE.NAMES = FALSE))
  }
  body <- x[-1]
  cats <- split_row(body[seq_len(n)])
  rest <- body[-seq_len(n)]
  cut <- grep("^\"?NOTES\"?\\s*,", rest, ignore.case = TRUE)
  cut <- if (length(cut) > 0L) cut[1] else length(rest) + 1L
  codes <- split_row(rest[seq_len(cut - 1L)])
  notes <- if (cut < length(rest)) split_row(rest[(cut + 1L):length(rest)]) else split_row(character())
  hit <- match(codes[, 3], cats[, 1])
  list(
    labels = data.frame(
      label = codes[, 1], name = codes[, 2],
      group = ifelse(is.na(hit), codes[, 3], cats[hit, 2])
    ),
    notes = tibble::tibble(note = notes[, 1], name = notes[, 2])
  )
}

pc_parse_label_table <- function(path) {
  # na = "" so that a code spelled "NA" survives.
  dat <- pc_read_table(path, na = "")
  pick <- function(candidates) {
    hit <- intersect(candidates, names(dat))
    if (length(hit) > 0L) trimws(as.character(dat[[hit[1]]])) else rep(NA_character_, nrow(dat))
  }
  label <- pick(c("label", "code", "raw_code", "cpce_code", "label_code", "short_code", "raw_label"))
  if (all(is.na(label))) {
    cli::cli_abort(c(
      "Could not find a code column in {.file {path}}.",
      "i" = "Name the column {.field code} or {.field label}."
    ))
  }
  out <- data.frame(
    label = label,
    name = pick(c("name", "full_label", "clean_label", "full_name", "species", "taxon", "description")),
    group = pick(c("group", "category", "major_category", "functional_group", "ml_class"))
  )
  inc <- intersect(c("include", "include_in_analysis"), names(dat))
  if (length(inc) > 0L) out$include <- pc_bool(dat[[inc[1]]])
  col <- intersect(c("color", "color_hex"), names(dat))
  if (length(col) > 0L && !anyNA(dat[[col[1]]])) out$color <- as.character(dat[[col[1]]])
  out
}

# Distinct colors in a stable order; neighbors differ strongly in hue.
pc_palette <- function(n) {
  base <- c(
    "#E4572E", "#2E86AB", "#F3C13A", "#6A4C93", "#3BA55D", "#D81E5B", "#17BEBB",
    "#A05A2C", "#FF8FA3", "#4F5D75", "#9BC53D", "#B07BAC", "#FFA62B", "#0B4F6C"
  )
  if (n <= length(base)) {
    return(base[seq_len(n)])
  }
  extra <- n - length(base)
  c(base, grDevices::hcl(
    h = (seq_len(extra) * 137.5) %% 360, c = 70,
    l = rep_len(c(55, 72, 42), extra)
  ))
}

#' Group labels into your own categories
#'
#' Adds a category column that you define. Labels you do not mention keep their
#' own name, so nothing is grouped unless you ask for it. Run it again with
#' different groups, or a different `name`, to compare groupings. The original
#' labels never change.
#'
#' @param points A point table.
#' @param groups A named list, such as `list(Algae = c("AMP", "HALI"))`, or a
#'   data frame with `label` and `group` columns.
#' @param label_col Column that holds the labels.
#' @param name Name of the new column.
#'
#' @return `points` with the new column.
#' @export
#'
#' @examples
#' cpc <- system.file("extdata", "HIW_158_W_U-1.cpc", package = "pointcoral")
#' pts <- read_cpce_file(cpc)
#' pts <- group_labels(pts, list(Sediment = c("S", "R"), Sponge = "SPO"))
#' summarize_images(pts, class_col = "group")
group_labels <- function(points, groups, label_col = "raw_label", name = "group") {
  points <- tibble::as_tibble(points)
  pc_require_columns(points, label_col, "points")
  map <- pc_group_map(groups)
  labels <- as.character(points[[label_col]])
  hit <- map$group[match(labels, map$label)]
  unused <- setdiff(map$label, labels)
  if (length(unused) > 0L) {
    cli::cli_inform("Not found in {.field {label_col}}: {.val {utils::head(unused, 10)}}.")
  }
  points[[name]] <- ifelse(is.na(hit), labels, hit)
  points
}

pc_group_map <- function(groups) {
  if (is.data.frame(groups)) {
    pc_require_columns(groups, c("label", "group"), "groups")
    map <- data.frame(label = as.character(groups$label), group = as.character(groups$group))
  } else {
    if (is.null(names(groups)) || any(names(groups) == "")) {
      cli::cli_abort("{.arg groups} needs names, such as {.code list(Algae = c(\"AMP\", \"HALI\"))}.")
    }
    groups <- as.list(groups)
    map <- data.frame(
      label = as.character(unlist(groups, use.names = FALSE)),
      group = rep(names(groups), lengths(groups))
    )
  }
  map <- unique(map)
  twice <- unique(map$label[duplicated(map$label)])
  if (length(twice) > 0L) {
    cli::cli_abort("A label can only be in one group. Listed twice: {.val {twice}}.")
  }
  map
}
