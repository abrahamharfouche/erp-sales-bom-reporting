# ERP Sales & BOM Reporting (SQL Server)

Stored procedures and diagnostic queries for sales, bill-of-materials and shipping reporting on top of an ERP database. The patterns come from production reporting work on Microsoft Dynamics AX 2012 in a manufacturing company. Everything here is rebuilt on a small **fictional** schema and sample data so it can be run and read without any company data.

## What's inside

| File | What it shows |
|---|---|
| `procs/usp_SalesOrderValueWithBom.sql` | Order value plus raw-material requirement per line from the active, approved BOM version. Staged `#temp` tables, `OUTER APPLY TOP (1)` version selection, `ROW_NUMBER()` de-duplication, `STRING_AGG` component lists. |
| `procs/usp_DailyShippingRollup.sql` | Parameterless previous-day rollup (orders, lines, pieces) for a business unit, built to run from SQL Agent or an SSRS subscription. |
| `procs/usp_OnTimeShipping.sql` | Weekly on-time shipping % by customer for a dashboard. A line is on time only when the shipment that completed it was on or before the requested date. |
| `queries/fanout_diagnosis.sql` | Step-by-step diagnosis of inflated dollar totals caused by duplicate rows in a joined table, and the fix. |
| `queries/hidden_whitespace_joins.sql` | Finding keys that look equal but don't join (tabs, line breaks, non-breaking spaces) and normalising them. |
| `queries/linked_server_consolidation.sql` | Consolidating a legacy Oracle system with SQL Server through a linked server and `OPENQUERY`, with collation-safe staging. |
| `docs/performance-notes.md` | How the procedures were tuned and why. |

## Run it

Requires SQL Server 2017 or later (uses `STRING_AGG`, `TRIM`-style cleanup and `CREATE OR ALTER`).

```sql
:r schema/01_tables.sql
:r schema/02_sample_data.sql
:r procs/usp_SalesOrderValueWithBom.sql
:r procs/usp_DailyShippingRollup.sql
:r procs/usp_OnTimeShipping.sql

EXEC dbo.usp_SalesOrderValueWithBom @FromDate = '2000-01-01', @ToDate = '2100-01-01', @BusinessUnit = '20';
EXEC dbo.usp_DailyShippingRollup;
EXEC dbo.usp_OnTimeShipping @FromDate = '2000-01-01', @ToDate = '2100-01-01';
```

Or run the files in order in SSMS / Azure Data Studio.

## Problems these solve

- **Report totals that didn't match the ERP.** An aggregation table had true duplicate rows per order line, so joining it multiplied line amounts. `fanout_diagnosis.sql` walks through finding and fixing it.
- **Orders silently missing from a report.** Item keys imported with non-breaking spaces didn't match the item master. `hidden_whitespace_joins.sql` shows how to spot them.
- **Wrong BOM used for requirements.** Items with more than one BOM version must use the active, approved one, and only one of them.
- **Business-unit filters returning nothing.** The dimension stores `'020'`, not `'20'`, so the procedures pad the parameter.
- **Slow procedures on wide date ranges.** See `docs/performance-notes.md`.

## Tech

T-SQL · SQL Server · SSRS · Microsoft Dynamics AX 2012 data model · Oracle linked servers
