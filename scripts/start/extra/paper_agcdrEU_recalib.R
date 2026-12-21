# |  (C) 2008-2026 Potsdam Institute for Climate Impact Research (PIK)
# |  authors, and contributors see CITATION.cff file. This file is part
# |  of MAgPIE and licensed under AGPL-3.0-or-later. Under Section 7 of
# |  AGPL-3.0, you are granted additional permissions described in the
# |  MAgPIE License Exception, version 1.0 (see LICENSE file).
# |  Contact: magpie@pik-potsdam.de

# --------------------------------------------------------
# description: recalculate land conversion cost calibration
# factors for the paper_agcdrEU input families (h12, FSEC)
# and archive them as new calibration tgz files
# --------------------------------------------------------

# The calibration runs GAMS inside this R process (calibrateLandconversion), so submit
# this script with sbatch rather than running it on a login node.
# start_run continues with the main model run after the calibration. That main run is
# incidental here but kept as a sanity check on the new factors.
# The new archives are written to /p/projects/landuse/data/input/calibration by
# magpie4::submitCalibration and named calibration_<FAM>_agriCDR_<fallowFixVariant>_<date>.tgz.
# Once per family and fallow-fix variant, since the calibration loop runs the model itself
# and can therefore produce different factors for fallow responding vs pinned.
# Afterwards, point cfg$input["calibration"] in paper_agcdrEU.R to the returned names.

library(magpie4)
library(magclass)

# Load start_run(cfg) function which is needed to start MAgPIE runs
source("scripts/start_functions.R")
source("config/default.cfg")
defaultCfg <- cfg

families <- c(H12 = "h12", FSEC = "FSEC")
# LPJmL ssp126 run (same as in paper_agcdrEU.R)
cellularSsp126 <- function(fam) {
  paste0("rev4.140_", fam,
         "_6819938d_cellularmagpie_c200_MRI-ESM2-0-ssp126_lpjml-8e6c5eb1.tgz")
}
# archived calibration of each family (supplies f14_yld_calib.csv, f39 files are replaced)
calibrationOld <- c(h12 = "calibration_H12_FAO_penalties_30Oct26.tgz",
                    FSEC = "calibration_FSEC_penalties_30Oct26.tgz")

calibFiles <- c("modules/14_yields/input/f14_yld_calib.csv",
                "modules/39_landconversion/input/f39_calib.csv",
                "modules/39_landconversion/input/f39_calib_past.csv")

# The calibration writes its factors into the model folder, where all later runs would
# pick them up. Keep the archived factors and put them back at the end.
backupFolder <- tempfile("calib_backup_")
dir.create(backupFolder)
stopifnot(all(file.copy(calibFiles, backupFolder)))
on.exit({
  file.copy(file.path(backupFolder, basename(calibFiles)), calibFiles, overwrite = TRUE)
  message("Archived calibration factors restored")
}, add = TRUE)

newCalibration <- c()
for (inp in names(families)) {
  fam <- families[[inp]]
  for (ff in c(FALSE, TRUE)) {
    ffToken <- if (ff) "fallowFixOn" else "fallowFixOff"
    # Drop leftover calibration files from the previous iteration so the input files are
    # (re-)deployed from this family's calibration archive (madrat keeps existing files).
    file.remove(calibFiles[file.exists(calibFiles)])

    cfg <- defaultCfg
    cfg$title <- paste0("recalib_luc_", inp, "_", ffToken)
    cfg$results_folder <- "output/:title:"
    cfg$force_replace <- TRUE
    cfg$recalibrate <- FALSE                        # leave yield calibration untouched
    cfg$recalibrate_landconversion_cost <- TRUE
    cfg$gms$s29_fallow_fix <- as.integer(ff)        # calibration runs the model itself
    cfg$input["regional"]    <- paste0("rev4.140_", fam, "_magpie.tgz")
    cfg$input["cellular"]    <- cellularSsp126(fam)
    cfg$input["validation"]  <- paste0("rev4.140_", fam, "_92e02314_validation.tgz")
    cfg$input["calibration"] <- calibrationOld[fam]

    resultsFolder <- start_run(cfg, codeCheck = FALSE)

    # Archive the new factors (f14_yld_calib.csv unchanged from the family archive,
    # the two f39 files from this recalibration). Returns the new tgz name.
    newFile <- submitCalibration(name = paste0(inp, "_agriCDR_", ffToken))

    # keep the calibration files of this run next to its results
    file.copy(calibFiles, resultsFolder, overwrite = TRUE)
    writeLines(newFile, file.path(resultsFolder, "new_calibration.txt"))
    newCalibration[paste0(inp, "_", ffToken)] <- newFile
  }
}

cat("\nNew calibration archives in /p/projects/landuse/data/input/calibration:\n")
print(newCalibration)
cat("Set these as cfg$input[\"calibration\"] in paper_agcdrEU.R.\n")
