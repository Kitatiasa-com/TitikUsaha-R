# Akun sederhana untuk TitikUsaha: daftar dan masuk.
# Data akun disimpan di komputer/server tempat aplikasi berjalan (data/users.rds).
# Kata sandi tidak pernah disimpan apa adanya, hanya hasil hash dengan salt acak.
# Catatan: ini cukup untuk membatasi akses ke aplikasi, bukan sistem keamanan tingkat bank.

USERS_FILE <- file.path("data", "users.rds")
HASH_ROUNDS <- 5000L

.empty_users <- function() {
  data.frame(id = character(), name = character(), email = character(),
             salt = character(), hash = character(), created = character(),
             stringsAsFactors = FALSE)
}

auth_read_users <- function() {
  if (!file.exists(USERS_FILE)) return(.empty_users())
  u <- tryCatch(readRDS(USERS_FILE), error = function(e) NULL)
  if (is.null(u) || !is.data.frame(u)) .empty_users() else u
}

auth_write_users <- function(u) {
  dir.create(dirname(USERS_FILE), showWarnings = FALSE, recursive = TRUE)
  tmp <- paste0(USERS_FILE, ".tmp")
  saveRDS(u, tmp)
  file.rename(tmp, USERS_FILE)
  invisible(TRUE)
}

auth_hash <- function(password, salt) {
  h <- paste0(salt, enc2utf8(password))
  for (i in seq_len(HASH_ROUNDS)) h <- digest::digest(paste0(salt, h), algo = "sha256", serialize = FALSE)
  h
}

auth_new_salt <- function() paste(as.character(openssl::rand_bytes(16)), collapse = "")

auth_clean_email <- function(x) tolower(trimws(as.character(x %||% "")))
`%||%` <- function(a, b) if (is.null(a)) b else a

auth_valid_email <- function(x) grepl("^[^@[:space:]]+@[^@[:space:]]+\\.[^@[:space:]]+$", x)

# Hasil: list(ok = TRUE/FALSE, msg = pesan untuk pengguna, user = list(name, email))
auth_register <- function(name, email, password) {
  name <- trimws(as.character(name %||% ""))
  email <- auth_clean_email(email)
  password <- as.character(password %||% "")
  if (!nzchar(name)) return(list(ok = FALSE, msg = "Isi namamu dulu ya."))
  if (nchar(name) > 60) return(list(ok = FALSE, msg = "Namanya terlalu panjang. Maksimal 60 huruf."))
  if (!auth_valid_email(email)) return(list(ok = FALSE, msg = "Alamat email belum benar. Contoh: nama@email.com"))
  if (nchar(password) < 6) return(list(ok = FALSE, msg = "Kata sandi minimal 6 karakter."))
  users <- auth_read_users()
  if (email %in% users$email) return(list(ok = FALSE, msg = "Email ini sudah terdaftar. Coba masuk saja."))
  salt <- auth_new_salt()
  users[nrow(users) + 1, ] <- list(
    id = paste0("u", format(Sys.time(), "%Y%m%d%H%M%S"), sample.int(9999, 1)),
    name = name, email = email, salt = salt, hash = auth_hash(password, salt),
    created = format(Sys.time(), "%Y-%m-%d %H:%M:%S"))
  auth_write_users(users)
  list(ok = TRUE, msg = "Akun berhasil dibuat.", user = list(name = name, email = email))
}

auth_login <- function(email, password) {
  email <- auth_clean_email(email)
  password <- as.character(password %||% "")
  fail <- list(ok = FALSE, msg = "Email atau kata sandi belum cocok. Coba cek lagi.")
  if (!nzchar(email) || !nzchar(password)) return(list(ok = FALSE, msg = "Isi email dan kata sandi dulu ya."))
  users <- auth_read_users()
  i <- match(email, users$email)
  if (is.na(i)) { Sys.sleep(0.4); return(fail) }
  if (!identical(auth_hash(password, users$salt[i]), users$hash[i])) { Sys.sleep(0.4); return(fail) }
  list(ok = TRUE, msg = "Berhasil masuk.", user = list(name = users$name[i], email = users$email[i]))
}
