zs <- file.path("extdata", "blobs.zarr")
zs <- system.file(zs, package="spatialdataR")

test_that("Only existing table elements are rewritten", {
    sd <- readSpatialData(zs)
    expect_error(writeTable(sd, i = "table2"))
})

# copy store to temporary location
td <- withr::local_tempdir()
file.copy(zs, td, recursive=TRUE)
zs_new <- file.path(td, basename(zs))
sd <- readSpatialData(zs_new)

# update table
t0 <- table(sd, 1)
t0[["sample"]] <- "sample"
t0[["index"]] <- seq_len(ncol(t0))
assay(t0) <- as.matrix(assay(t0)) * 2
assay(t0, "new") <- as.matrix(assay(t0))
a0 <- sapply(assayNames(t0), \(a) as.matrix(assay(t0, a)), simplify=FALSE)
table(sd,1) <- t0

# write table back to disk
sd <- writeTable(sd, i=1)

test_that("writeTable round-trips a table element", {
    
    # check class
    expect_s4_class(sd, "SpatialData")
    
    # compare table metadata
    expect_identical(
        Rarr::read_zarr_attributes(file.path(zs, "tables/table")),
        Rarr::read_zarr_attributes(file.path(zs_new, "tables/table"))
    )
    
    # compare consolidated metadata
    expect_identical(
        Rarr::read_zarr_attributes(zs),
        Rarr::read_zarr_attributes(zs_new)
    )
    
    # re-read & compare in R
    sd <- readSpatialData(zs_new)
    t1 <- table(sd, 1)
    expect_identical(colData(t1), colData(t0))
    expect_identical(dimnames(t1), dimnames(t0))
    expect_setequal(assayNames(t1), assayNames(t0))
    a1 <- sapply(assayNames(t0), \(a) as.matrix(assay(t1, a)), simplify=FALSE)
    expect_identical(a1, a0)
})

test_that("spatialdata (Python) can read the updated table", {
    
    testthat::skip_if_not_installed("basilisk")
    testthat::skip_if_not_installed("reticulate")
    testthat::skip_if_not_installed("withr")
    
    # runs in a separate R process, so only return plain R objects
    sd_env <- setupBasiliskEnv()
    res <- with_python({
        sd  <- reticulate::import("spatialdata", convert = FALSE)
        ad  <- reticulate::import("anndata", convert = FALSE)
        bi  <- reticulate::import_builtins(convert = FALSE)
        p2r <- reticulate::py_to_r
        adata <- sd$read_zarr(path)$tables[["table"]]
        list(
            obs    = p2r(adata$obs_keys()),
            sample = as.vector(p2r(adata$obs_vector("sample"))),
            index  = as.vector(p2r(adata$obs_vector("index"))),
            layers = p2r(bi$list(adata$layers$keys())))
    }, path = zs_new, env = sd_env)
    
    expect_contains(res$obs, c("sample", "index"))
    expect_identical(res$sample, rep("sample", ncol(t0)))
    expect_identical(res$index, seq_len(ncol(t0)))
    expect_contains(res$layers, "new")
})