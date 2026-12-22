# |  (C) 2008-2025 Potsdam Institute for Climate Impact Research (PIK)
# |  authors, and contributors see CITATION.cff file. This file is part
# |  of MAgPIE and licensed under AGPL-3.0-or-later. Under Section 7 of
# |  AGPL-3.0, you are granted additional permissions described in the
# |  MAgPIE License Exception, version 1.0 (see LICENSE file).
# |  Contact: magpie@pik-potsdam.de

# --------------------------------------------------------
# description: agri-CDR runs for EU and global
# (treecover + SCM + biochar, adapted to single-realization
#  jan23 with s59_scm_mode and 63_biochar exo_oct26)
# --------------------------------------------------------

library(magpie4)
library(magclass)

version <- "EUCDR-27"

# Load start_run(cfg) function which is needed to start MAgPIE runs
source("scripts/start_functions.R")
source("config/default.cfg")

### input data: rev4.140, two families (h12 and FSEC)
inputSets <- c(H12 = "h12", FSEC = "FSEC")
# LPJmL ssp126 run (all mitigation scenarios here are SSP2-based with RCP26 GST)
cellularSsp126 <- function(fam) {
  paste0("rev4.140_", fam,
         "_6819938d_cellularmagpie_c200_MRI-ESM2-0-ssp126_lpjml-8e6c5eb1.tgz")
}

### REMIND version for pollutant prices and 2nd generation bioenergy demand
# *** TO DECIDE: which REMIND generation to use ***
remindVersion <- "R34M410"
if (remindVersion == "R34M410") {
  prices <- c(npi = "R34M410-SSP2-NPi2025",
              deg2 = "R34M410-SSP2-PkBudg1000",
              deg15 = "R34M410-SSP2-PkBudg650")
} else if (remindVersion == "R36M414") {
  prices <- c(npi = "R36M414-SSP2-NPi2025",
              deg2 = "R36M414-SSP2-PkBudg1000",
              deg15 = "R36M414-SSP2-PkBudg750")
} else {stop("unknown remindVersion")}

### calibration: regionalisation specific, must match the input family
### land conversion cost factors recalibrated per fallow-fix variant (Dec 2026),
### f14 yield calibration ships in the Off archives and persists in the checkout
calibration <- list(h12 = c(fallowFixOff = "calibration_H12_agriCDR_fallowFixOff_21Dec26.tgz",
                            fallowFixOn  = "calibration_H12_agriCDR_fallowFixOn_22Dec26.tgz"),
                    FSEC = c(fallowFixOff = "calibration_FSEC_agriCDR_fallowFixOff_22Dec26.tgz",
                             fallowFixOn  = "calibration_FSEC_agriCDR_fallowFixOn_22Dec26.tgz"))

EU_countries <- c("ALA", "AUT", "BEL", "BGR", "CYP", "CZE", "DEU", "DNK", "ESP",
                  "EST", "FIN", "FRA", "FRO", "GBR", "GGY", "GIB", "GRC", "HRV",
                  "HUN", "IMN", "IRL", "ITA", "JEY", "LTU", "LUX", "LVA", "MLT",
                  "NLD", "POL", "PRT", "ROU", "SVK", "SVN", "SWE")

EU_countries_noUK <- setdiff(EU_countries, "GBR")

### agroforestry settings
cfg$gms$som                     <- "cellpool_jan23"

cfg$gms$s29_treecover_scenario_start <- 2025   # def = 2025
cfg$gms$s29_treecover_scenario_target <- 2050   # def = 2050
cfg$gms$s29_fader_functional_form <- 1   # linear
cfg$gms$s29_treecover_keep <- 1          # keep them
cfg$gms$s29_treecover_plantation <- 1    # plantations
cfg$gms$s29_treecover_mode <- 1                  # absolute area target
cfg$gms$s29_treecover_reference_year <- 2025     # fixed reference year

### soil carbon management
cfg$gms$s59_scm_scenario_start  <- 2025   # def = 2025
cfg$gms$s59_scm_scenario_target <- 2050   # def = 2050
cfg$gms$s59_scm_mode               <- 1   # absolute area target with endogenous allocation
cfg$gms$s59_scm_reference_year  <- 2025   # fixed reference year
cfg$gms$s59_scm_max_share_per_cell <- 1   # max SCM share per cell

### biochar settings
cfg$gms$biochar                      <- "exo_oct26"
cfg$gms$c63_biochar_mode             <- "mag-exo"
cfg$gms$s63_bc_yield_response_max    <- 0   # no yield response
cfg$gms$c63_biochar_prod             <- "stylized"
cfg$gms$s63_bcScen_stylized_startyear <- 2025
cfg$gms$s63_bcScen_stylized_targetyear <- 2050
cfg$gms$s63_bcScen_stylized_functional_form <- 1

miti      <- c("npi", "2deg")
agfScen   <- c(agfZero = 0, agfLow = 0.015, agfHigh = 0.03, agfTwic = 0.06) # 1.5%/3%/6% cropland share treecover
scmScen   <- c(scmZero = 0, scmLow= 0.15,   scmHigh = 0.3,  scmTwic = 0.6)  # 15%/30%/60% cropland SOCM share
bcScen    <- c(bcZero = 0,  bcLow = 300,    bcHigh = 600,   bcTwic = 1200)  # biochar energy per year (mio GJ) reached in 2050
# FALSE: fallow responds to the model; TRUE: fallow share pinned to land initialisation
# data via s29_fallow_fix (fallow scales with cropland, fallow penalties switched off)
fallowFix <- c(FALSE, TRUE)
cdrSet    <- c("eu")
tradeScen <- c(bilateral = "selfsuff_reduced_bilateral22")

mitiPrice <- c(npi = "npi", "2deg" = "deg2", "1p5deg" = "deg15")

# trade is not part of the title any more (bilateral is the only realization) and GAMS
# element names are limited to 63 characters, keep the total title length below that
.title <- function(version = NULL, inp = NULL, miti = NULL, agf = NULL, scm = NULL, bc = NULL, ff = NULL){
  ffToken <- if (is.null(ff)) NULL else if (ff) "fallowFixOn" else "fallowFixOff"
  return(paste(version, inp, miti, agf, scm, bc, ffToken, sep = "_"))
}

for (inp in names(inputSets)){

  fam <- inputSets[[inp]]
  # FSEC regionalisation excludes the UK from EUR, H12 includes it
  cdrRegions <- list(glo = all_iso_countries,
                     eu = if (inp == "FSEC") EU_countries_noUK else EU_countries)
  for(scen in miti){
    for (cdrReg in cdrSet){
      for (trd in names(tradeScen)){

        # mitigation scenario: SSP2-based, prices from selected REMIND version
        if (scen == "npi") {
          cfg <- gms::setScenario(cfg, c("SSP2", "NPI"))
        } else if (scen %in% c("2deg", "1p5deg")) {
          cfg <- gms::setScenario(cfg, c("SSP2", "NDC"))
        } else {stop("wrong miti setup")}
        # RCP26 GST: LPJmL ssp126 and land carbon sink RCP26
        cfg$gms$c52_land_carbon_sink_rcp <- "RCP26"
        # input family is fixed per regionalisation, set it after setScenario
        cfg$input["regional"]    <- paste0("rev4.140_", fam, "_magpie.tgz")
        cfg$input["cellular"]    <- cellularSsp126(fam)
        cfg$input["validation"]  <- paste0("rev4.140_", fam, "_92e02314_validation.tgz")
        cfg$gms$c56_mute_ghgprices_until <- "y2030"
        cfg$gms$c56_pollutant_prices <- prices[mitiPrice[scen]]
        cfg$gms$c60_2ndgen_biodem    <- prices[mitiPrice[scen]]
        # for bilateral trade cropping pattern differ a lot, so residues for 2nd BE drive
        # demand for crops -> switched off! Must stay after setScenario, SSP2 sets it to ssp2
        cfg$gms$c60_res_2ndgenBE_dem <- "off"
        # residues diverted to biochar fully replaced by dedicated crops -> bioenergy stays as before
        cfg$gms$s60_res_substitution_factor <- 1

        .startRun <- function(agf, scm, bc, ff) {
          # calibration archive chosen per fallow-fix variant, madrat deploys it by name
          cfg$input["calibration"] <- calibration[[fam]][if (ff) "fallowFixOn" else "fallowFixOff"]
          cfg$gms$trade              <- tradeScen[trd]
          cfg$gms$policy_countries29 <- cdrRegions[[cdrReg]]
          cfg$gms$s29_treecover_target <- agfScen[agf]
          cfg$gms$s29_fallow_fix     <- as.integer(ff)

          cfg$gms$policy_countries59  <- cdrRegions[[cdrReg]]
          cfg$gms$s59_scm_target      <- scmScen[scm]

          cfg$gms$scen_countries63    <- cdrRegions[[cdrReg]]
          cfg$gms$s63_bcScen_stylized_target <- bcScen[bc]

          cfg$title <- .title(version, inp, scen, agf, scm, bc, ff)
          start_run(cfg, codeCheck = FALSE)
        }

        for (ff in fallowFix) {
          #ZeroZeroZero
          .startRun("agfZero", "scmZero", "bcZero", ff)
          #ZeroZeroLow
          .startRun("agfZero", "scmZero", "bcLow", ff)
          #ZeroLowZero
          .startRun("agfZero", "scmLow", "bcZero", ff)
          #LowZeroZero
          .startRun("agfLow", "scmZero", "bcZero", ff)
          #LowLowLow
          .startRun("agfLow", "scmLow", "bcLow", ff)
          #ZeroZeroHigh
          .startRun("agfZero", "scmZero", "bcHigh", ff)
          #ZeroHighZero
          .startRun("agfZero", "scmHigh", "bcZero", ff)
          #HighLowLow
          .startRun("agfHigh", "scmZero", "bcZero", ff)
          #HighHighHigh
          .startRun("agfHigh", "scmHigh", "bcHigh", ff)
          #TwicTwicTwic
          .startRun("agfTwic", "scmTwic", "bcTwic", ff)
          #ZeroZeroTwic
          .startRun("agfZero", "scmZero", "bcTwic", ff)
          #ZeroTwicZero
          .startRun("agfZero", "scmTwic", "bcZero", ff)
          #TwicZeroZero
          .startRun("agfTwic", "scmZero", "bcZero", ff)
        }

      }
    }
  }
}
