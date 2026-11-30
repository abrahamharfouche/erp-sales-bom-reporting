/*
    Consolidating sales from a legacy Oracle system with SQL Server ERP data.

    Pattern: pull the Oracle rows through a linked server with OPENQUERY (so the
    filter runs on Oracle, not after the whole table crosses the network), land
    them in a #temp table, then join locally.

    LEGACY_ORA is a placeholder linked-server name. Not runnable without one.
*/
USE ErpReportingDemo;
GO

DECLARE @FromDate DATE = DATEADD(MONTH, -1, CAST(GETDATE() AS DATE));

/* OPENQUERY needs a literal string, so build it with the date inside it.
   The date is formatted by us, not taken from user input. */
DECLARE @oraSql NVARCHAR(MAX) = N'
    SELECT order_no, line_no, item_code, qty, amount, invoice_date
    FROM   sales.invoice_lines
    WHERE  invoice_date >= DATE ''' + CONVERT(CHAR(10), @FromDate, 23) + N'''';

DECLARE @sql NVARCHAR(MAX) = N'
    INSERT #LegacySales (OrderNo, LineNo, ItemCode, Qty, Amount, InvoiceDate)
    SELECT ORDER_NO, LINE_NO, ITEM_CODE, QTY, AMOUNT, INVOICE_DATE
    FROM   OPENQUERY(LEGACY_ORA, ''' + REPLACE(@oraSql, '''', '''''') + N''');';

DROP TABLE IF EXISTS #LegacySales;
CREATE TABLE #LegacySales (
    OrderNo     VARCHAR(30)  COLLATE DATABASE_DEFAULT,   -- avoids collation conflicts on the join
    LineNo      INT,
    ItemCode    VARCHAR(30)  COLLATE DATABASE_DEFAULT,
    Qty         DECIMAL(12,2),
    Amount      DECIMAL(14,2),
    InvoiceDate DATE
);

EXEC sys.sp_executesql @sql;

/* Alternative when the linked server allows RPC OUT: run the statement on Oracle
   directly with parameters.
   EXEC (N'SELECT ... WHERE invoice_date >= ?', @FromDate) AT LEGACY_ORA;          */

-- One consolidated view of sales across both systems
SELECT  SourceSystem = 'ERP',
        so.SalesId   AS OrderNo,
        sl.ItemId    AS ItemCode,
        sl.Qty,
        sl.LineAmount AS Amount,
        so.OrderDate AS TxnDate
FROM    dbo.SalesOrders so
JOIN    dbo.SalesLines  sl ON sl.SalesId = so.SalesId
WHERE   so.OrderDate >= @FromDate
UNION ALL
SELECT  'LEGACY', OrderNo, ItemCode, Qty, Amount, InvoiceDate
FROM    #LegacySales;
