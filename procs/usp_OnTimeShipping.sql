USE ErpReportingDemo;
GO
/*
    usp_OnTimeShipping
    Feeds a shipping-performance dashboard: how much shipped, and what share of
    order lines shipped complete on or before the requested date.

    A line counts as on time only when its LAST shipment (the one that completed
    the quantity) is on or before the requested ship date. Partial shipments
    don't make a line on time.
*/
CREATE OR ALTER PROCEDURE dbo.usp_OnTimeShipping
    @FromDate DATE,
    @ToDate   DATE
AS
BEGIN
    SET NOCOUNT ON;

    WITH LineShip AS (
        SELECT  s.SalesId,
                s.LineNum,
                QtyShipped    = SUM(s.QtyShipped),
                LastShipDate  = MAX(s.ShipDate)
        FROM    dbo.Shipments s
        GROUP BY s.SalesId, s.LineNum
    ),
    Lines AS (
        SELECT  so.SalesId,
                sl.LineNum,
                c.CustomerName,
                so.RequestedShipDate,
                sl.Qty,
                ls.QtyShipped,
                ls.LastShipDate,
                IsComplete = CASE WHEN ls.QtyShipped >= sl.Qty THEN 1 ELSE 0 END,
                DaysLate   = DATEDIFF(DAY, so.RequestedShipDate, ls.LastShipDate)
        FROM    dbo.SalesOrders so
        JOIN    dbo.Customers   c  ON c.CustomerId = so.CustomerId
        JOIN    dbo.SalesLines  sl ON sl.SalesId   = so.SalesId
        JOIN    LineShip        ls ON ls.SalesId   = sl.SalesId AND ls.LineNum = sl.LineNum
        WHERE   ls.LastShipDate >= @FromDate
          AND   ls.LastShipDate <  DATEADD(DAY, 1, @ToDate)
    )
    SELECT  WeekStart       = DATEADD(DAY, 1 - DATEPART(WEEKDAY, LastShipDate), LastShipDate),
            CustomerName,
            LinesShipped    = COUNT(*),
            PiecesShipped   = SUM(QtyShipped),
            LinesOnTime     = SUM(CASE WHEN IsComplete = 1 AND DaysLate <= 0 THEN 1 ELSE 0 END),
            OnTimePct       = CAST(100.0 * SUM(CASE WHEN IsComplete = 1 AND DaysLate <= 0 THEN 1 ELSE 0 END)
                                   / NULLIF(COUNT(*), 0) AS DECIMAL(5,1)),
            AvgDaysLate     = CAST(AVG(CASE WHEN DaysLate > 0 THEN DaysLate * 1.0 END) AS DECIMAL(5,1))
    FROM    Lines
    GROUP BY DATEADD(DAY, 1 - DATEPART(WEEKDAY, LastShipDate), LastShipDate), CustomerName
    ORDER BY WeekStart, CustomerName;
END;
GO

-- EXEC dbo.usp_OnTimeShipping @FromDate = '2000-01-01', @ToDate = '2100-01-01';
