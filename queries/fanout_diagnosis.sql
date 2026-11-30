USE ErpReportingDemo;
GO
/*
    Diagnosing inflated totals caused by join fan-out.

    Symptom: an order's dollar value in a report is higher than the sum of its
    lines in the ERP. Cause: a joined table has more than one row per key.
*/

-- 1. The wrong total: joining the aggregation table directly
SELECT  sl.SalesId,
        ReportedAmount = SUM(sl.LineAmount)
FROM    dbo.SalesLines sl
JOIN    dbo.OrderAggregates oa ON oa.SalesId = sl.SalesId AND oa.LineNum = sl.LineNum
GROUP BY sl.SalesId;

-- 2. The correct total
SELECT  SalesId, TrueAmount = SUM(LineAmount)
FROM    dbo.SalesLines
GROUP BY SalesId;

-- 3. Find keys with more than one row (the source of the fan-out)
SELECT  SalesId, LineNum, ItemId, RowsPerKey = COUNT(*)
FROM    dbo.OrderAggregates
GROUP BY SalesId, LineNum, ItemId
HAVING  COUNT(*) > 1;

-- 4. Separate true duplicates (every column equal) from legitimately different rows
SELECT  SalesId, LineNum, ItemId, AggregateId, ColorGroup, CreatedAt, Copies = COUNT(*)
FROM    dbo.OrderAggregates
GROUP BY SalesId, LineNum, ItemId, AggregateId, ColorGroup, CreatedAt
HAVING  COUNT(*) > 1;

-- 5. The fix: keep one row per key before joining (most recent wins)
WITH OneRow AS (
    SELECT  *, rn = ROW_NUMBER() OVER (PARTITION BY SalesId, LineNum ORDER BY CreatedAt DESC, AggregateId DESC)
    FROM    dbo.OrderAggregates
)
SELECT  sl.SalesId, FixedAmount = SUM(sl.LineAmount)
FROM    dbo.SalesLines sl
LEFT JOIN OneRow o ON o.SalesId = sl.SalesId AND o.LineNum = sl.LineNum AND o.rn = 1
GROUP BY sl.SalesId;
