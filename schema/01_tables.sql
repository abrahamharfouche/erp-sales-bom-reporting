/*
    ERP Sales & BOM Reporting - sample schema
    A simplified model of the sales, production and inventory tables found in
    ERP systems such as Microsoft Dynamics AX 2012. All names and data are fictional.
*/
SET NOCOUNT ON;
GO

IF DB_ID('ErpReportingDemo') IS NULL
    CREATE DATABASE ErpReportingDemo;
GO
USE ErpReportingDemo;
GO

DROP TABLE IF EXISTS dbo.Shipments, dbo.OrderAggregates, dbo.BomLines, dbo.BomVersions,
                     dbo.SalesLines, dbo.SalesOrders, dbo.Items, dbo.Customers;
GO

CREATE TABLE dbo.Customers (
    CustomerId      VARCHAR(20)   NOT NULL PRIMARY KEY,
    CustomerName    NVARCHAR(100) NOT NULL,
    BusinessUnit    CHAR(3)       NOT NULL          -- zero-padded, e.g. '020'
);

CREATE TABLE dbo.Items (
    ItemId          VARCHAR(30)   NOT NULL PRIMARY KEY,
    ItemName        NVARCHAR(100) NOT NULL,
    ModelGroup      VARCHAR(20)   NOT NULL,         -- FINISHED, KIT, PANEL, RAW
    UnitPrice       DECIMAL(12,2) NOT NULL,
    Uom             VARCHAR(10)   NOT NULL
);

CREATE TABLE dbo.SalesOrders (
    SalesId         VARCHAR(20)   NOT NULL PRIMARY KEY,
    CustomerId      VARCHAR(20)   NOT NULL REFERENCES dbo.Customers(CustomerId),
    CustomerRef     NVARCHAR(60)  NULL,             -- free text, often contains lot numbers
    OrderDate       DATE          NOT NULL,
    RequestedShipDate DATE        NOT NULL,
    SalesStatus     TINYINT       NOT NULL          -- 1 open, 2 delivered, 3 invoiced, 4 cancelled
);

CREATE TABLE dbo.SalesLines (
    SalesId         VARCHAR(20)   NOT NULL REFERENCES dbo.SalesOrders(SalesId),
    LineNum         INT           NOT NULL,
    ItemId          VARCHAR(30)   NOT NULL,         -- intentionally no FK: real ERP data can carry padded ids
    Qty             DECIMAL(12,2) NOT NULL,
    LineAmount      DECIMAL(14,2) NOT NULL,
    CONSTRAINT PK_SalesLines PRIMARY KEY (SalesId, LineNum)
);

CREATE TABLE dbo.BomVersions (
    BomId           VARCHAR(30)   NOT NULL PRIMARY KEY,
    ItemId          VARCHAR(30)   NOT NULL REFERENCES dbo.Items(ItemId),
    IsActive        BIT           NOT NULL,
    IsApproved      BIT           NOT NULL,
    FromDate        DATE          NOT NULL
);

CREATE TABLE dbo.BomLines (
    BomId           VARCHAR(30)   NOT NULL REFERENCES dbo.BomVersions(BomId),
    LineNum         INT           NOT NULL,
    ComponentItemId VARCHAR(30)   NOT NULL REFERENCES dbo.Items(ItemId),
    QtyPer          DECIMAL(12,4) NOT NULL,
    CONSTRAINT PK_BomLines PRIMARY KEY (BomId, LineNum)
);

/* An aggregation table that, like many real ones, has no unique key and can
   contain true duplicate rows per order line. See queries/fanout_diagnosis.sql. */
CREATE TABLE dbo.OrderAggregates (
    SalesId         VARCHAR(20)   NOT NULL,
    LineNum         INT           NOT NULL,
    ItemId          VARCHAR(30)   NOT NULL,
    AggregateId     VARCHAR(20)   NOT NULL,
    ColorGroup      VARCHAR(30)   NULL,
    CreatedAt       DATETIME2(0)  NOT NULL
);

CREATE TABLE dbo.Shipments (
    ShipmentId      INT IDENTITY(1,1) PRIMARY KEY,
    SalesId         VARCHAR(20)   NOT NULL REFERENCES dbo.SalesOrders(SalesId),
    LineNum         INT           NOT NULL,
    ShipDate        DATE          NOT NULL,
    QtyShipped      DECIMAL(12,2) NOT NULL
);
GO

CREATE INDEX IX_SalesOrders_Customer   ON dbo.SalesOrders (CustomerId, SalesStatus) INCLUDE (OrderDate, RequestedShipDate);
CREATE INDEX IX_Shipments_ShipDate     ON dbo.Shipments (ShipDate) INCLUDE (SalesId, LineNum, QtyShipped);
CREATE INDEX IX_OrderAggregates_Line   ON dbo.OrderAggregates (SalesId, LineNum, ItemId, CreatedAt DESC);
CREATE INDEX IX_BomVersions_Item       ON dbo.BomVersions (ItemId) WHERE IsActive = 1 AND IsApproved = 1;
GO
