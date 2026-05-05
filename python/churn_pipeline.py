import pandas as pd
import numpy as np
from sklearn.preprocessing import LabelEncoder

DATA_PATH = "telecom_churn_data.csv"
OUTPUT_PATH = "telecom_churn_analytics.csv"


def load_data(path=DATA_PATH):
    df = pd.read_csv(path)
    df.columns = df.columns.str.lower().str.replace(" ", "_")
    return df


def clean_data(df):
    df = df.copy()
    # Fix TotalCharges which has spaces for new customers
    df["totalcharges"] = pd.to_numeric(df["totalcharges"], errors="coerce")
    df["totalcharges"].fillna(df["monthlycharges"], inplace=True)
    # Standardize churn to binary
    df["churn_flag"] = (df["churn"].str.lower() == "yes").astype(int)
    # Strip whitespace from string columns
    for col in df.select_dtypes(include="object").columns:
        df[col] = df[col].str.strip()
    return df


def feature_engineering(df):
    df = df.copy()

    # Tenure buckets
    df["tenure_bucket"] = pd.cut(
        df["tenure"],
        bins=[0, 12, 24, 48, 72],
        labels=["0-12 mo", "13-24 mo", "25-48 mo", "49-72 mo"],
        include_lowest=True,
    )

    # Monthly charge buckets
    df["charge_bucket"] = pd.cut(
        df["monthlycharges"],
        bins=[0, 35, 65, 95, 200],
        labels=["Low (<35)", "Mid (35-65)", "High (65-95)", "Premium (>95)"],
        include_lowest=True,
    )

    # Service count (addons)
    service_cols = [
        "phoneservice", "multiplelines", "internetservice",
        "onlinesecurity", "onlinebackup", "deviceprotection",
        "techsupport", "streamingtv", "streamingmovies",
    ]
    df["service_count"] = df[service_cols].apply(
        lambda row: sum(
            1 for v in row if str(v).lower() not in ["no", "no phone service", "no internet service", "nan"]
        ),
        axis=1,
    )

    # Contract risk flag
    df["is_month_to_month"] = (df["contract"].str.lower() == "month-to-month").astype(int)

    # Electronic check flag
    df["is_electronic_check"] = (
        df["paymentmethod"].str.lower() == "electronic check"
    ).astype(int)

    # Senior citizen as int
    df["seniorcitizen"] = df["seniorcitizen"].astype(int)

    # Paperless billing
    df["is_paperless"] = (df["paperlessbilling"].str.lower() == "yes").astype(int)

    # Estimated CLV
    df["estimated_clv"] = df["monthlycharges"] * (72 - df["tenure"] + 1)

    return df


def churn_scoring(df):
    df = df.copy()

    # Normalize tenure to 0-1 (lower tenure = higher risk)
    max_tenure = df["tenure"].max()
    tenure_score = 1 - (df["tenure"] / max_tenure)

    # Contract risk (month-to-month = 1.0, one year = 0.5, two year = 0.0)
    contract_map = {"month-to-month": 1.0, "one year": 0.5, "two year": 0.0}
    contract_score = df["contract"].str.lower().map(contract_map).fillna(0.5)

    # Charge risk (higher charges = higher risk)
    max_charges = df["monthlycharges"].max()
    charge_score = df["monthlycharges"] / max_charges

    # Service score (fewer services = higher risk)
    max_services = df["service_count"].max()
    service_score = 1 - (df["service_count"] / max_services)

    # Weighted composite risk score (0-100)
    df["risk_score"] = (
        tenure_score * 0.35
        + contract_score * 0.30
        + charge_score * 0.20
        + service_score * 0.15
    ) * 100

    # Risk tier
    df["risk_tier"] = pd.cut(
        df["risk_score"],
        bins=[0, 33, 66, 100],
        labels=["Low Risk", "Medium Risk", "High Risk"],
        include_lowest=True,
    )

    return df


def export_dataset(df, path=OUTPUT_PATH):
    export_cols = [
        "customerid", "gender", "seniorcitizen", "partner", "dependents",
        "tenure", "tenure_bucket", "contract", "is_month_to_month",
        "monthlycharges", "totalcharges", "charge_bucket",
        "paymentmethod", "is_electronic_check", "internetservice",
        "techsupport", "streamingtv", "streamingmovies", "deviceprotection",
        "paperlessbilling", "is_paperless", "service_count",
        "churn", "churn_flag", "risk_score", "risk_tier", "estimated_clv",
    ]
    df[export_cols].to_csv(path, index=False)
    return path


def run_pipeline():
    print("Loading data...")
    df = load_data()
    print(f"  {len(df)} records loaded")

    print("Cleaning data...")
    df = clean_data(df)

    print("Engineering features...")
    df = feature_engineering(df)

    print("Computing churn risk scores...")
    df = churn_scoring(df)

    print("Exporting dataset...")
    path = export_dataset(df)
    print(f"  Exported to: {path}")

    # Summary stats
    churn_rate = df["churn_flag"].mean() * 100
    high_risk = (df["risk_tier"] == "High Risk").sum()
    revenue_at_risk = df[df["churn_flag"] == 1]["monthlycharges"].sum()
    print(f"\nSummary:")
    print(f"  Overall churn rate:    {churn_rate:.1f}%")
    print(f"  High risk customers:   {high_risk:,}")
    print(f"  Revenue at risk/mo:    ${revenue_at_risk:,.0f}")

    return df


if __name__ == "__main__":
    df = run_pipeline()
