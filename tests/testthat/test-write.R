zs <- file.path("extdata", "blobs.zarr")
zs <- system.file(zs, package="spatialdataR")

test_that("Only existing table elements are rewritten", {
    sd <- readSpatialData(zs)
    expect_error(writeTable(sd, i = "table2"))
})

# copy store to temporary location
td <- withr::local_tempdir()
expect_true(file.copy(zs, td, recursive=TRUE))
zs_new <- file.path(td, basename(zs))
sd <- readSpatialData(zs_new)

# update table
t0 <- table(sd, 1)
t0[["Sample"]] <- "Sample"
t0[["index"]] <- seq_len(ncol(t0))
assay(t0) <- as.matrix(assay(t0)) * 2
assay(t0, "new") <- as.matrix(assay(t0)) * 3
a0 <- sapply(assayNames(t0), \(a) as.matrix(assay(t0, a)), simplify=FALSE)
table(sd,1) <- t0

# write table back to disk
expect_s4_class(writeTable(sd, i=1), "SpatialData")

test_that("writeTable round-trips a table element", {
    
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
    expect_equal(colData(t1), colData(t0))
    expect_equal(dimnames(t1), dimnames(t0))
    expect_setequal(assayNames(t1), assayNames(t0))
    a1 <- sapply(assayNames(t0), \(a) as.matrix(assay(t1, a)), simplify=FALSE)
    expect_equal(a1, a0)
})

testthat::skip_if_not_installed("basilisk")
testthat::skip_if_not_installed("reticulate")
testthat::skip_if_not_installed("withr")

test_that("spatialdata (Python) can read the updated table", {
    sd_env <- setupBasiliskEnv()
    # proc <- basilisk::basiliskStart(sd_env, shared=FALSE, fork=FALSE)
    # withr::defer(basilisk::basiliskStop(proc))

    # # runs in a separate R process, so only return plain R objects
    # res <- basilisk::basiliskRun(proc, function(path) {
    #     sd <- reticulate::import("spatialdata")
    #     bi <- reticulate::import_builtins()
    #     ad <- sd$read_zarr(path)$tables[["table"]]
    #     print(ad$layers$keys())
    #     # TODO: these reticulate calls only fail in GHA
    #     #       for now, we only check if sd store is opened and 
    #     #       obs columns are passed
    #     # list(
    #     #     obs=ad$obs_keys(),
    #     #     layers=bi$list(ad$layers$keys()),
    #     #     index=as.vector(ad$obs_vector("index")))
    #     list(obs=ad$obs_keys())
    # }, path=zs_new)
    
    # res <- basilisk::basiliskRun(proc, function(path) {
    #     sd  <- reticulate::import("spatialdata", convert = FALSE)
    #     bi  <- reticulate::import_builtins(convert = FALSE)
    #     p2r <- reticulate::py_to_r
    #     ad  <- sd$read_zarr(path)$tables[["table"]]
    #     list(
    #         obs    = p2r(ad$obs_keys()),
    #         layers = p2r(bi$list(ad$layers$keys())),
    #         index  = as.vector(p2r(ad$obs_vector("index"))))
    # }, path = zs_new)
    # 
    # expect_contains(res$obs, c("Sample", "index"))
    # # TODO: these reticulate calls only fail in GHA
    # #       for now, we only check if sd store is opened and
    # #       obs columns are passed
    # expect_contains(res$layers, "new")
    # expect_equal(res$index, seq_len(ncol(t0)))
    
    # res <- with_python({
    #     ad <- sd$read_zarr(path)$tables[["table"]]
    #     list(
    #         obs    = p2r(ad$obs_keys()),
    #         layers = p2r(bi$list(ad$layers$keys())),
    #         index  = as.vector(p2r(ad$obs_vector("index"))))
    # }, path = zs_new, env = sd_env)
    
    res <- with_python({
        sd  <- reticulate::import("spatialdata", convert = FALSE)
        ad  <- reticulate::import("anndata", convert = FALSE)
        bi  <- reticulate::import_builtins(convert = FALSE)
        p2r <- reticulate::py_to_r
        adata <- sd$read_zarr(path)$tables[["table"]]
        list(
            obs    = p2r(adata$obs_keys()),
            layers = p2r(bi$list(adata$layers$keys())),
            index  = as.vector(p2r(adata$obs_vector("index"))))
    }, path = zs_new, env = sd_env)
    
    expect_contains(res$obs, c("Sample", "index"))
    expect_contains(res$layers, "new")
    expect_equal(res$index, seq_len(ncol(t0)))
})