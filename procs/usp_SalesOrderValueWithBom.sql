USE ErpReportingDemo;
GO
/*
    usp_SalesOrderValueWithBom
    Sales order dollar value with the raw-material requirement of each line,
    taken from the item's active, approved BOM version.

    Techniques shown:
      - Staged #temp tables instead of one large join, so each step gets its own
        statistics and the plan stays stable on large date ranges.
      - OUTER APPLY + TOP (1) to pick exactly one BOM version per item.
      - ROW_NUMBER() de-duplication of a table that has true duplicate rows,
        so it cannot fan out quantity and dollar totals.
      - Whitespace-safe item keys (TRIM + CHAR(160) replace).
      - Business-unit filter on a zero-padded code ('020', not '20').
*/
CREATE OR ALTER PROCEDURE dbo.usp_SalesOrderValueWithBom
    @FromDate      DATE,
    @ToDate        DATE,
    @BusinessUnit  VARCHAR(3) = NULL     -- accepts '20' or '020'
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @BU CHAR(3) = CASE WHEN @BusinessUnit IS NULL THEN NULL
                               ELSE RIGHT('000' + LTRIM(RTRIM(@BusinessUnit)), 3) END;

    /* 1. Order lines in scope, with a cleaned item key */
    DROP TABLE IF EXISTS #Lines;
    SELECT  so.SalesId,
            sl.LineNum,
            CleanItemId = LTRIM(RTRIM(REPLACE(sl.ItemId, CHAR(160), ' '))),
            so.CustomerId,
            c.CustomerName,
            c.BusinessUnit,
            so.OrderDate,
            sl.Qty,
            sl.LineAmount
    INTO    #Lines
    FROM    dbo.SalesOrders so
    JOIN    dbo.Customers   c  ON c.CustomerId = so.CustomerId
    JOIN    dbo.SalesLines  sl ON sl.SalesId   = so.SalesId
    WHERE   so.OrderDate >= @FromDate
      AND   so.OrderDate <  DATEADD(DAY, 1, @ToDate)
      AND   so.SalesStatus <> 4                              -- exclude cancelled
      AND  (@BU IS NULL OR c.BusinessUnit = @BU);

    CREATE CLUSTERED INDEX CX_Lines ON #Lines (SalesId, LineNum);

    /* 2. One aggregate row per order line: most recent wins.
          Joining dbo.OrderAggregates directly would multiply the line amount
          once for every duplicate row. */
    DROP TABLE IF EXISTS #Agg;
    SELECT  SalesId, LineNum, AggregateId, ColorGroup
    INTO    #Agg
    FROM (
        SELECT  oa.SalesId, oa.LineNum, oa.AggregateId, oa.ColorGroup,
                rn = ROW_NUMBER() OVER (PARTITION BY oa.SalesId, oa.LineNum
                                        ORDER BY oa.CreatedAt DESC, oa.AggregateId DESC)
        FROM    dbo.OrderAggregates oa
        WHERE   EXISTS (SELECT 1 FROM #Lines l WHERE l.SalesId = oa.SalesId AND l.LineNum = oa.LineNum)
    ) d
    WHERE rn = 1;

    /* 3. Raw-material requirement per line from the active, approved BOM */
    DROP TABLE IF EXISTS #Bom;
    SELECT  l.SalesId,
            l.LineNum,
            bv.BomId,
            bl.ComponentItemId,
            RequiredQty = l.Qty * bl.QtyPer
    INTO    #Bom
    FROM    #Lines l
    OUTER APPLY (
        SELECT TOP (1) v.BomId
        FROM   dbo.BomVersions v
        WHERE  v.ItemId = l.CleanItemId
          AND  v.IsActive = 1
          AND  v.IsApproved = 1
        ORDER BY v.FromDate DESC
    ) bv
    LEFT JOIN dbo.BomLines bl ON bl.BomId = bv.BomId;

    /* 4. Order-line result. Line amounts are summed here once, before any
          component rows are attached, so they are never double counted. */
    SELECT  l.SalesId,
            l.LineNum,
            l.CustomerId,
            l.CustomerName,
            l.BusinessUnit,
            l.OrderDate,
            ItemId        = l.CleanItemId,
            i.ItemName,
            i.ModelGroup,
            l.Qty,
            l.LineAmount,
            a.AggregateId,
            a.ColorGroup,
            BomId         = MAX(b.BomId),
            ComponentList = STRING_AGG(CASE WHEN b.ComponentItemId IS NOT NULL
                                            THEN CONCAT(b.ComponentItemId, ' x ', CAST(b.RequiredQty AS DECIMAL(12,2))) END, '; ')
                                WITHIN GROUP (ORDER BY b.ComponentItemId)
    FROM    #Lines l
    LEFT JOIN dbo.Items i ON i.ItemId = l.CleanItemId
    LEFT JOIN #Agg      a ON a.SalesId = l.SalesId AND a.LineNum = l.LineNum
    LEFT JOIN #Bom      b ON b.SalesId = l.SalesId AND b.LineNum = l.LineNum
    GROUP BY l.SalesId, l.LineNum, l.CustomerId, l.CustomerName, l.BusinessUnit, l.OrderDate,
             l.CleanItemId, i.ItemName, i.ModelGroup, l.Qty, l.LineAmount, a.AggregateId, a.ColorGroup
    ORDER BY l.SalesId, l.LineNum;

    /* 5. Total raw-material demand across all orders in scope */
    SELECT  b.ComponentItemId,
            i.ItemName,
            i.Uom,
            TotalRequired = SUM(b.RequiredQty)
    FROM    #Bom b
    JOIN    dbo.Items i ON i.ItemId = b.ComponentItemId
    GROUP BY b.ComponentItemId, i.ItemName, i.Uom
    ORDER BY b.ComponentItemId;
END;
GO

-- Example:
-- EXEC dbo.usp_SalesOrderValueWithBom @FromDate = '2000-01-01', @ToDate = '2100-01-01', @BusinessUnit = '20';
