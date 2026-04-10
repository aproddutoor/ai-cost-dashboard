# Cortex AI Cost Dashboard

A unified cost reporting dashboard for all Snowflake Cortex AI services, with dynamic tiered pricing based on account configuration and a Cortex Analyst chatbot.

#### You must hard code your customer's credit rate in the `MERGE INTO CREDIT_BASE_RATES tgt` statement and the `INSERT INTO ADMIN_DB.AI_COSTS.CREDIT_BASE_RATES` statement (currently lines 270 & 278)

## Overview

This dashboard aggregates usage data from Cortex AI service views in `SNOWFLAKE.ACCOUNT_USAGE` into local tables for fast querying, computes dollar costs using a **service-tier and region-based pricing model**, then visualizes the data in a Streamlit app with an integrated Cortex Analyst chatbot.

## Pricing Model

### Service Tiers

Services are classified into two tiers:

| Tier | Services |
|------|----------|
| AI_SERVICES | Cortex Code CLI, Cortex Code Snowsight, Cortex Agent, Snowflake Intelligence |
| STANDARD | All other services (AISQL, Analyst, Search, Document Processing, etc.) |

### Credit Rates (`CREDIT_BASE_RATES` table) - Customize with your account pricing

| Service Tier | Region Type | Base Rate | Tier Discount | Effective Rate | Period |
|--------------|-------------|-----------|---------------|----------------|--------|
| AI_SERVICES | GLOBAL | $2.00 | 3% | $1.94/credit | 2026-04-01 onwards |
| AI_SERVICES | REGIONAL | $2.20 | 3% | $2.13/credit | 2026-04-01 onwards |
| STANDARD | ANY | $2.88 | 0% | $2.88/credit | 2026-04-01 onwards |
| STANDARD | ANY | $3.01 | 0% | $3.01/credit | 2025-01-01 to 2026-03-31 |

### Region Detection

At refresh time, the stored procedures run `SHOW PARAMETERS LIKE 'CORTEX_ENABLED_CROSS_REGION' IN ACCOUNT`.
This applies to **AI_SERVICES tier only** — STANDARD services use a flat rate regardless of cross-region setting:

| Parameter Value | Region Type |
|-----------------|-------------|
| `ANY_REGION`, `AWS_GLOBAL`, `GCP_GLOBAL`, `AZURE_GLOBAL` | GLOBAL |
| Any other value | REGIONAL |

### Cost Formula

- **AI_SERVICES tier**: `COST_USD = CREDITS × BASE_RATE × (1 - TIER_DISCOUNT_PCT / 100)` (rate depends on GLOBAL/REGIONAL)
- **STANDARD tier**: `COST_USD = CREDITS × BASE_RATE` (flat rate, no region classification)
- **REST API**: `COST_USD = (INPUT_TOKENS × INPUT_RATE + OUTPUT_TOKENS × OUTPUT_RATE) / 1,000,000 × (1 - DISCOUNT_PCT/100)` from `REST_API_TOKEN_RATES` table (per Snowflake Credit Consumption Table 6(c))

## Cortex AI Services Covered

| Service | Description | Cost Basis |
|---------|-------------|------------|
| CORTEX_AISQL | AI SQL functions (COMPLETE, EXTRACT, SUMMARIZE, etc.) | Credits (STANDARD) |
| CORTEX_ANALYST | Text-to-SQL natural language queries | Credits (STANDARD) |
| CORTEX_DOCUMENT_PROCESSING | Document parsing and extraction | Credits (STANDARD) |
| CORTEX_FINE_TUNING | Model fine-tuning | Credits (STANDARD) |
| CORTEX_FUNCTIONS_QUERY | Per-query LLM function details | Credits (STANDARD) |
| CORTEX_PROVISIONED_THROUGHPUT | PTU consumption | Credits (STANDARD) |
| CORTEX_REST_API | REST API calls | $ per 1M tokens |
| CORTEX_SEARCH | Cortex Search daily usage | Credits (STANDARD) |
| CORTEX_SEARCH_SERVING | Search serving costs | Credits (STANDARD) |
| DOCUMENT_AI | Document AI extraction | Credits (STANDARD) |
| CORTEX_CODE_CLI | Cortex Code CLI usage | Credits (AI_SERVICES) |
| CORTEX_CODE_SNOWSIGHT | Cortex Code Snowsight usage | Credits (AI_SERVICES) |
| CORTEX_AGENT | Cortex Agent invocations | Credits (AI_SERVICES) |
| SNOWFLAKE_INTELLIGENCE | Snowflake Intelligence queries | Credits (AI_SERVICES) |

## Setup Instructions

### Step 1: Run the SQL Setup Script

1. Connect to your Snowflake account with `SYSADMIN` role
2. Open `setup.sql` in a Snowflake worksheet
3. (Optional) Modify the configuration at the top:
   ```sql
   USE ROLE SYSADMIN;
   USE WAREHOUSE DEMO_WH;
   USE DATABASE ADMIN_DB;
   ```
4. Run the entire script

This will create:
- 16 tables (1 unified summary + 1 user costs + 14 detail tables)
- 1 reference table (`CREDIT_BASE_RATES`) with tiered/regional rates
- 1 reference table (`REST_API_TOKEN_RATES`) with per-model token rates
- 2 stored procedures (`REFRESH_CORTEX_AI_COSTS`, `REFRESH_USER_AI_COSTS`) with dynamic pricing logic
- 1 daily refresh task (runs at 6 AM UTC on `ADMIN_WH`, auto-resumed)
- Initial data load for the last 365 days

### Step 2: Deploy Streamlit App

```sql
CREATE STAGE IF NOT EXISTS ADMIN_DB.AI_COSTS.STREAMLIT_STAGE;

PUT file:///path/to/streamlit_app.py @ADMIN_DB.AI_COSTS.STREAMLIT_STAGE OVERWRITE=TRUE AUTO_COMPRESS=FALSE;
PUT file:///path/to/cortex_ai_costs_model.yaml @ADMIN_DB.AI_COSTS.STREAMLIT_STAGE OVERWRITE=TRUE AUTO_COMPRESS=FALSE;

CREATE OR REPLACE STREAMLIT ADMIN_DB.AI_COSTS.CORTEX_AI_COST_DASHBOARD
  ROOT_LOCATION='@ADMIN_DB.AI_COSTS.STREAMLIT_STAGE'
  MAIN_FILE='/streamlit_app.py'
  QUERY_WAREHOUSE='ASH_WH'
  TITLE='Cortex AI Cost Dashboard';
```

### Step 3 (Optional): Grant Access to Other Roles

```sql
GRANT USAGE ON DATABASE ADMIN_DB TO ROLE AI_COST_ROLE;
GRANT USAGE ON SCHEMA ADMIN_DB.AI_COSTS TO ROLE AI_COST_ROLE;
GRANT SELECT ON ALL TABLES IN SCHEMA ADMIN_DB.AI_COSTS TO ROLE AI_COST_ROLE;
GRANT USAGE ON STREAMLIT ADMIN_DB.AI_COSTS.CORTEX_AI_COST_DASHBOARD TO ROLE AI_COST_ROLE;
GRANT USAGE ON WAREHOUSE ASH_WH TO ROLE AI_COST_ROLE;
```

## Usage

### Dashboard Features

- **KPI Metrics**: Total credits, total cost ($), tokens, requests, services used, active days, active users
- **Credit Distribution by Category**: Metric cards showing cost breakdown per service category
- **Month over Month Costs**: Bar chart with credit and dollar tooltips
- **Daily Credit Trend**: Area chart showing usage over time
- **Credits by Service**: Bar chart per service
- **Tokens by Model**: Pie chart showing top 10 models by token consumption

### Detailed Data Tabs

| Tab | Description |
|-----|-------------|
| Unified Summary | Aggregated costs by date, service, and model |
| By Service | Costs grouped by service category |
| By Model | Costs grouped by AI model |
| By User | Per-user cost breakdown with drill-down to individual queries |
| Cortex Agent | Costs by agent name (nulls shown as 'API CALL'), with daily detail |
| Snowflake Intelligence | Costs by SI name (nulls shown as 'API CALL'), with daily detail |
| Cortex Code | Credits by user for the last 30 days — Snowsight grid on top, CLI grid below. Rows = users (A-Z), columns = dates (newest → oldest), values rounded to 2 decimals |

### Cortex Analyst Chatbot

The dashboard includes an integrated Cortex Analyst chatbot at the bottom, powered by a semantic model (`cortex_ai_costs_model.yaml`). Ask natural language questions about your AI costs, e.g.:
- "What is the total cost in dollars over the last 30 days?"
- "Which service has the highest credit usage this month?"
- "Show me daily costs for Cortex Agent"

### Sidebar Controls

- **Time Range**: Filter by last 7/14/30/60/90/365 days or custom range
- **Service Categories**: Filter by specific service types
- **Refresh Data**: Click to call both stored procedures and pull latest data

### Refreshing Data

```sql
CALL ADMIN_DB.AI_COSTS.REFRESH_CORTEX_AI_COSTS(90);
CALL ADMIN_DB.AI_COSTS.REFRESH_USER_AI_COSTS(90);
```

### Scheduled Refresh

The daily task runs automatically at 6 AM UTC on `ADMIN_WH`. To check status:

```sql
SHOW TASKS LIKE 'REFRESH_CORTEX_AI_COSTS_DAILY' IN SCHEMA ADMIN_DB.AI_COSTS;
```

## File Structure

```
cortex_ai_cost_dashboard/
├── README.md                          # This file
├── setup.sql                          # Snowflake DDL (tables, procedures, task) with tiered pricing
├── streamlit_app.py                   # Streamlit dashboard (ADMIN_DB.AI_COSTS)
├── streamlit_app_snowhouse.py         # Streamlit dashboard variant (TEMP.AICD — Snowhouse account)
├── cortex_ai_costs_model.yaml         # Semantic model for Cortex Analyst
└── snowflake.yml                      # Snowflake project config
```

## Requirements

- Snowflake account with SYSADMIN role (or equivalent with ACCOUNT_USAGE access)
- Warehouse for query execution
- Streamlit in Snowflake (SiS) for deployment
