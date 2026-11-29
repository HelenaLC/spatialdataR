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