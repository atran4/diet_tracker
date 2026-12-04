import json
from pathlib import Path
import urllib.request

import numpy as np
import pandas as pd
import statsmodels.api as sm

project_dir = Path(__file__).resolve().parent.parent

data_dir = project_dir / "food_data"
model_path = project_dir / "assets" / "model" / "risk_model.json"

nhanes_url = "https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/2017/DataFiles/{name}.xpt"
nhanes_files = ["DEMO_J", "DR1TOT_J", "BMX_J", "GHB_J", "DIQ_J", "BPX_J", "BPQ_J"]
fped_path = data_dir / "fped_dr1tot_1718.sas7bdat"

nutrients = [
    "added_sugar_pct_kcal",
    "sat_fat_pct_kcal",
    "sodium_mg_per_1000kcal",
    "fiber_g_per_1000kcal",
]
continuous_covariates = ["age", "bmi", "kcal"]
unadjusted_covariates = ["age", "kcal"]
outcomes = ["dysglycemia", "elevated_bp"]


def load_nhanes(name):
    path = data_dir / f"{name}.xpt"
    if not path.exists():
        urllib.request.urlretrieve(nhanes_url.format(name=name), path)
    return pd.read_sas(path, format="xport")


def load_fped():
    if not fped_path.exists():
        raise FileNotFoundError(
            f"Missing {fped_path}: download the FPED 2017-2018 DR1TOT file from USDA ARS."
        )
    return pd.read_sas(fped_path)[["SEQN", "DR1T_ADD_SUGARS"]]


def build_dataset():
    data_dir.mkdir(exist_ok=True)
    df = load_nhanes("DEMO_J")
    for name in nhanes_files[1:]:
        df = df.merge(load_nhanes(name), on="SEQN", how="left")
    df = df.merge(load_fped(), on="SEQN", how="left")

    df = df[(df.RIDAGEYR >= 20) & (df.DR1DRSTZ == 1) & (df.RIDEXPRG != 1)]
    df = df[df.DR1TKCAL.between(500, 5000)]

    out = pd.DataFrame({
        "age": df.RIDAGEYR,
        "female": (df.RIAGENDR == 2).astype(int),
        "bmi": df.BMXBMI,
        "kcal": df.DR1TKCAL,
        "added_sugar_pct_kcal": df.DR1T_ADD_SUGARS * 4.2 * 4 / df.DR1TKCAL * 100,
        "sat_fat_pct_kcal": df.DR1TSFAT * 9 / df.DR1TKCAL * 100,
        "sodium_mg_per_1000kcal": df.DR1TSODI / df.DR1TKCAL * 1000,
        "fiber_g_per_1000kcal": df.DR1TFIBE / df.DR1TKCAL * 1000,
    })

    eligible = (df.DIQ010 == 2) & (df.DIQ160 != 1) & df.LBXGH.notna()
    out["dysglycemia"] = (df.LBXGH >= 5.7).astype(float).where(eligible)

    systolic = df[["BPXSY1", "BPXSY2", "BPXSY3"]].mean(axis=1)
    diastolic = df[["BPXDI1", "BPXDI2", "BPXDI3"]].replace(0, np.nan).mean(axis=1)
    eligible = (df.BPQ020 == 2) & systolic.notna() & diastolic.notna()
    out["elevated_bp"] = ((systolic >= 130) | (diastolic >= 80)).astype(float).where(eligible)
    return out


def fit(data, outcome, covariates):
    # Drop on the full covariate set either way, so the adjusted and
    # unadjusted fits describe the same people.
    d = data.dropna(subset=[outcome] + nutrients + continuous_covariates)
    cont = nutrients + covariates

    means = d[cont].mean()
    stds = d[cont].std()

    X = d[cont + ["female"]].copy()
    X[cont] = (X[cont] - means) / stds

    model = sm.Logit(d[outcome], sm.add_constant(X)).fit(disp=False)

    # The app scores one person at a time, so it needs the raw-scale mean and
    # SD to standardize their numbers the same way the fit did.
    return {
        "n": int(len(d)),
        "cases": int(d[outcome].sum()),
        "prevalence": float(d[outcome].mean()),
        "intercept": float(model.params["const"]),
        "coefficients": {name: float(model.params[name]) for name in cont + ["female"]},
        "p_values": {name: float(model.pvalues[name]) for name in cont + ["female"]},
        "means": {name: float(means[name]) for name in cont},
        "stds": {name: float(stds[name]) for name in cont},
        # Quartile cut points let the app say where a user sits in the
        # population without shipping the whole dataset.
        "quartiles": {
            name: [float(v) for v in d[name].quantile([0.25, 0.5, 0.75])]
            for name in nutrients
        },
    }


if __name__ == "__main__":
    data = build_dataset()

    # BMI sits on the causal path from diet to both outcomes (diet -> weight
    # gain -> disease), so adjusting for it hides the part of diet's effect
    # that runs through weight. The app ships the unadjusted fit for that
    # reason; the adjusted one is kept for the writeup.
    model = {
        "source": "NHANES 2017-2018 (CDC) with USDA FPED added sugars",
        "nutrients": nutrients,
        "covariates": unadjusted_covariates + ["female"],
        "outcomes": {
            outcome: fit(data, outcome, unadjusted_covariates)
            for outcome in outcomes
        },
        "bmi_adjusted": {
            outcome: fit(data, outcome, continuous_covariates)
            for outcome in outcomes
        },
    }

    model_path.parent.mkdir(parents=True, exist_ok=True)
    with open(model_path, "w") as f:
        json.dump(model, f, indent=2)

    print("Risk model exported!")
    for outcome in outcomes:
        info = model["outcomes"][outcome]
        print(f"\n=== {outcome}: n={info['n']:,}, cases={info['cases']:,} ===")
        for name in nutrients:
            adjusted = model["bmi_adjusted"][outcome]
            print(
                f"{name:<26}"
                f"OR {np.exp(info['coefficients'][name]):.3f} "
                f"(p {info['p_values'][name]:.3f})   "
                f"BMI-adjusted OR {np.exp(adjusted['coefficients'][name]):.3f} "
                f"(p {adjusted['p_values'][name]:.3f})"
            )
    print(f"\nModel location: {model_path}")
