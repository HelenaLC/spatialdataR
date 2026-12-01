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

# with_python <- function(.expr, ..., 
#                         modules = c(sd = "spatialdata", bi = "builtins"),
#                         env = env) {
#     worker <- function(.py_expr, .py_args, .py_mods) {
#         mods <- lapply(.py_mods, reticulate::import, convert = FALSE)
#         vars <- c(.py_args, mods, list(p2r = reticulate::py_to_r))
#         eval(.py_expr, list2env(vars, parent = baseenv()))
#     }
#     environment(worker) <- baseenv()
#     proc <- basilisk::basiliskStart(env, shared=FALSE, fork=FALSE)
#     withr::defer(basilisk::basiliskStop(proc))
#     basilisk::basiliskRun(proc, 
#                           worker, 
#                           .py_expr = substitute(.expr),
#                           .py_args = list(...), 
#                           .py_mods = modules)
# }

with_python <- function(.expr, ..., env, .proc = NULL) {
    .py_cache <- new.env()
    proc <- basilisk::basiliskStart(env, shared=FALSE, fork=FALSE)
    withr::defer(basilisk::basiliskStop(proc))
    worker <- function(.py_expr, .py_args) {
        eval(.py_expr, list2env(.py_args, parent = baseenv()))
    }
    environment(worker) <- baseenv()
    basilisk::basiliskRun(proc, worker,
                          .py_expr = substitute(.expr), .py_args = list(...))
}