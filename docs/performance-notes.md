# Performance notes

These are the changes that made the biggest difference when tuning reporting procedures against a large ERP database.

## Stage in #temp tables instead of one big join

A single query joining orders, lines, customers, an aggregation table and BOM versions produced a different plan on every run, and row estimates were badly off after the third or fourth join. Breaking it into steps:

1. Filter the order lines in scope into `#Lines` and give it a clustered index on the join key.
2. De-duplicate the aggregation table into `#Agg`, reading only keys that exist in `#Lines`.
3. Expand BOM requirements into `#Bom`.
4. Join the small staged tables for the final result.

Each `#temp` table gets its own statistics, so the optimizer sees real row counts at every step.

## Keep filters sargable

- `WHERE ShipDate = @Day`, not `WHERE CONVERT(date, ShipDate) = ...`.
- Date ranges as `>= @From AND < DATEADD(DAY, 1, @To)`, which works for both `date` and `datetime` columns.
- Clean the parameter (pad `'20'` to `'020'`), not the column.

## Check that date filters are actually applied

One month-end procedure that normally ran in minutes ran for hours with billions of logical reads. There was no blocking and nothing waiting; the plan was simply scanning full history because date filters in several steps had been commented out during testing. When a procedure suddenly runs long with no waits, compare its filters against the last good version before looking at indexes.

## Indexes that supported these reports

- Filtered index on BOM versions: `WHERE IsActive = 1 AND IsApproved = 1`.
- `(SalesId, LineNum, ItemId, CreatedAt DESC)` on the aggregation table, which matches the `ROW_NUMBER()` partition and order.
- `ShipDate` with included columns for the daily and weekly shipping reports.

## Useful while tuning

```sql
SET STATISTICS IO, TIME ON;
-- run the procedure, then compare logical reads per table between versions
```
