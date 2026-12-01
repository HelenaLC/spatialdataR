# setup Basilisk Environment for scverse/spatialdata
setupBasiliskEnv <- function(){
    basilisk::BasiliskEnvironment(
        pkgname="spatialdataR", 
        envname="sd_env",
        packages=c("python==3.13.0"),
        pip=c("zarr==3.4.2", 
              "anndata==0.12.19",
              "spatialdata==0.9.0", 
              "setuptools==75.8.0")
    )   
}

# A basilisk wrapper for running reticulate scripts
with_python <- function(.expr, ..., env, .proc = NULL) {
    .py_cache <- new.env()
    proc <- basilisk::basiliskStart(env, shared=FALSE, fork=FALSE)
    withr::defer(basilisk::basiliskStop(proc))
    worker <- function(.py_expr, .py_args) {
        eval(.py_expr, list2env(.py_args, parent = baseenv()))
    }
    environment(worker) <- baseenv()
    basilisk::basiliskRun(proc, 
                          worker,
                          .py_expr = substitute(.expr), 
                          .py_args = list(...))
}