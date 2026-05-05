# Telecom Customer Churn Risk Analysis

End-to-end analytics system built on the IBM Telco Customer Churn dataset.

## Project Structure

```
churn_project/
├── telecom_churn_analysis.ipynb
├── data/
│   └── telecom_churn_data.csv              # Source data (7,043 records)
├── sql/
│   └── churn_queries.sql            # 10 SQL KPI queries
├── python/
│   ├── churn_pipeline.py            # ETL + scoring pipeline
├── excel/
│   └── telecom_churn_dashboard.xlsx # 3-sheet Excel dashboard
├── ppt/
│   └── telecom_churn_casestudy.pptx # 12-slide case study deck
└── outputs/
    ├── churn_dashboard.png
    └── telecom_churn_analytics.csv  # Final scored dataset (27 cols)
```

## Dataset

- **Source**: IBM Telco Customer Churn (Kaggle)
- **Records**: 7,043 customers
- **Features**: 21 raw → 27 after feature engineering
- **Target**: churn (Yes/No)

## Key Findings

| Metric                    | Value       |
|---------------------------|-------------|
| Overall churn rate        | 26.5%       |
| Month-to-month churn rate | 42.7%       |
| Electronic check churn    | 45.3%       |
| 0–12 month tenure churn   | 47.4%       |
| Monthly revenue at risk   | $139,131    |
| High-risk customers       | 3,303       |

## Risk Score Formula

```
risk_score = (tenure_risk × 0.35)
           + (contract_risk × 0.30)
           + (charge_risk × 0.20)
           + (service_risk × 0.15)
           × 100
```

Risk tiers: High (≥66), Medium (33–65), Low (<33)

## How to Run

```bash
# Python pipeline
cd python
python churn_pipeline.py

# Excel dashboard
python build_excel.py

# PowerPoint deck
node build_pptx.js
```

## Dependencies

```
Python: pandas, numpy, scikit-learn, openpyxl
Node:   pptxgenjs
```

## Resume Bullets

- Built end-to-end telecom churn analytics system identifying 3,303 high-risk customers from 7,043 records using Python, SQL, Excel, and Power BI
- Engineered 4-factor churn risk scoring model (tenure, contract, charges, services) producing 0–100 risk scores for active customer prioritization
- Discovered month-to-month customers churn at 42.7% vs 2.8% for 2-year contracts — a 15x gap driving targeted contract upgrade campaigns
- Quantified $139K monthly revenue at risk from churned customers; identified $578K annual retention ROI from 20% conversion of high-risk segment
- Designed 10 optimized SQL KPI queries using CTEs, window functions, and aggregations across churn rate, CLV, and retention opportunity dimensions
