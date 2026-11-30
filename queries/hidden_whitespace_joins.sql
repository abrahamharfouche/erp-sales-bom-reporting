USE ErpReportingDemo;
GO
/*
    Finding join keys that look identical but don't match.

    SQL Server's '=' ignores trailing ordinary spaces, so 'ABC ' = 'ABC' is true.
    It does NOT ignore tabs, line breaks or non-breaking spaces (CHAR(160)),
    which often arrive from spreadsheets and web forms.
*/

-- 1. Order lines whose item doesn't join to the item master
SELECT  sl.SalesId, sl.LineNum, sl.ItemId,
        Len_    = LEN(sl.ItemId),
        Bytes   = DATALENGTH(sl.ItemId),
        AsHex   = CONVERT(VARCHAR(100), CAST(sl.ItemId AS VARBINARY(60)), 1)
FROM    dbo.SalesLines sl
LEFT JOIN dbo.Items i ON i.ItemId = sl.ItemId
WHERE   i.ItemId IS NULL;

-- 2. Show exactly which odd characters a key contains
WITH n AS (SELECT TOP (60) k = ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) FROM sys.all_objects)
SELECT  sl.SalesId, sl.LineNum, Position = n.k,
        CharCode = ASCII(SUBSTRING(sl.ItemId, n.k, 1))
FROM    dbo.SalesLines sl
JOIN    n ON n.k <= DATALENGTH(sl.ItemId)
WHERE   ASCII(SUBSTRING(sl.ItemId, n.k, 1)) IN (9, 10, 13, 160);

-- 3. The fix: normalise the key on both sides before joining
SELECT  sl.SalesId, sl.LineNum, i.ItemId, i.ItemName
FROM    dbo.SalesLines sl
JOIN    dbo.Items i
        ON i.ItemId = LTRIM(RTRIM(REPLACE(REPLACE(REPLACE(REPLACE(sl.ItemId,
                         CHAR(160), ' '), CHAR(9), ' '), CHAR(13), ''), CHAR(10), '')));

-- Longer term: clean the data at load time (or add a persisted computed column
-- with the cleaned key and index it) so every report doesn't repeat this.
