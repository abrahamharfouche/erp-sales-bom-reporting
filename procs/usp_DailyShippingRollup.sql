USE ErpReportingDemo;
GO
/*
    usp_DailyShippingRollup
    One-row summary of the previous calendar day's shipping for a business unit:
    orders shipped, lines shipped and pieces shipped. Built to be scheduled
    (SQL Agent / SSRS subscription) with no parameters.
*/
CREATE OR ALTER PROCEDURE dbo.usp_DailyShippingRollup
    @BusinessUnit VARCHAR(3) = '020',
    @AsOfDate     DATE       = NULL      -- defaults to today; reports the day before
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @BU    CHAR(3) = RIGHT('000' + LTRIM(RTRIM(@BusinessUnit)), 3);
    DECLARE @Day   DATE    = DATEADD(DAY, -1, COALESCE(@AsOfDate, CAST(GETDATE() AS DATE)));

    SELECT  ShipDate       = @Day,
            BusinessUnit   = @BU,
            OrdersShipped  = COUNT(DISTINCT s.SalesId),
            LinesShipped   = COUNT(DISTINCT CONCAT(s.SalesId, '|', s.LineNum)),
            PiecesShipped  = COALESCE(SUM(s.QtyShipped), 0)
    FROM    dbo.Shipments   s
    JOIN    dbo.SalesOrders so ON so.SalesId   = s.SalesId
    JOIN    dbo.Customers   c  ON c.CustomerId = so.CustomerId
    WHERE   s.ShipDate = @Day                -- sargable: no function on the column
      AND   c.BusinessUnit = @BU;
END;
GO

-- EXEC dbo.usp_DailyShippingRollup;
