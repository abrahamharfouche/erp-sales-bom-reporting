USE ErpReportingDemo;
GO
SET NOCOUNT ON;

INSERT dbo.Customers (CustomerId, CustomerName, BusinessUnit) VALUES
 ('C-1001', N'Riverside County Supply', '020'),
 ('C-1002', N'Northgate Safety Co.',    '020'),
 ('C-1003', N'Harbor Distribution',     '010');

INSERT dbo.Items (ItemId, ItemName, ModelGroup, UnitPrice, Uom) VALUES
 ('VEST-100', N'Utility vest, size M',  'FINISHED', 420.00, 'EA'),
 ('VEST-200', N'Utility vest, size L',  'FINISHED', 445.00, 'EA'),
 ('KIT-50',   N'Accessory kit',         'KIT',       85.00, 'EA'),
 ('PNL-10',   N'Insert panel',          'PANEL',    150.00, 'EA'),
 ('FAB-01',   N'Outer fabric',          'RAW',        6.50, 'YD'),
 ('THR-01',   N'Thread spool',          'RAW',        2.10, 'EA'),
 ('VEL-01',   N'Hook-and-loop strip',   'RAW',        0.80, 'FT');

INSERT dbo.BomVersions (BomId, ItemId, IsActive, IsApproved, FromDate) VALUES
 ('BOM-V100-1', 'VEST-100', 0, 1, '2024-01-01'),   -- retired version
 ('BOM-V100-2', 'VEST-100', 1, 1, '2025-06-01'),   -- current version
 ('BOM-V200-1', 'VEST-200', 1, 1, '2025-01-01'),
 ('BOM-K50-1',  'KIT-50',   1, 0, '2025-09-01');   -- not yet approved

INSERT dbo.BomLines (BomId, LineNum, ComponentItemId, QtyPer) VALUES
 ('BOM-V100-1', 1, 'FAB-01', 2.5000), ('BOM-V100-1', 2, 'THR-01', 1.0000),
 ('BOM-V100-2', 1, 'FAB-01', 2.2500), ('BOM-V100-2', 2, 'THR-01', 1.0000), ('BOM-V100-2', 3, 'VEL-01', 3.0000),
 ('BOM-V200-1', 1, 'FAB-01', 2.7500), ('BOM-V200-1', 2, 'THR-01', 1.0000), ('BOM-V200-1', 3, 'VEL-01', 3.5000),
 ('BOM-K50-1',  1, 'VEL-01', 6.0000);

DECLARE @today DATE = CAST(GETDATE() AS DATE);

INSERT dbo.SalesOrders (SalesId, CustomerId, CustomerRef, OrderDate, RequestedShipDate, SalesStatus) VALUES
 ('SO-5001', 'C-1001', N'PO 7781 LOT 24-118',  DATEADD(DAY,-20,@today), DATEADD(DAY,-3,@today), 2),
 ('SO-5002', 'C-1002', N'LOT 24-121 RUSH',     DATEADD(DAY,-15,@today), DATEADD(DAY,-1,@today), 2),
 ('SO-5003', 'C-1001', NULL,                   DATEADD(DAY,-10,@today), DATEADD(DAY, 5,@today), 1),
 ('SO-5004', 'C-1003', N'PO 9910',             DATEADD(DAY,-12,@today), DATEADD(DAY,-2,@today), 3),
 ('SO-5005', 'C-1002', N'LOT 24-130',          DATEADD(DAY,-8,@today),  DATEADD(DAY,-1,@today), 2);

INSERT dbo.SalesLines (SalesId, LineNum, ItemId, Qty, LineAmount) VALUES
 ('SO-5001', 1, 'VEST-100',  40, 16800.00),
 ('SO-5001', 2, 'KIT-50',    40,  3400.00),
 ('SO-5002', 1, 'VEST-200',  25, 11125.00),
 ('SO-5003', 1, 'VEST-100' + CHAR(160), 10, 4200.00),  -- non-breaking space from an import; '=' does NOT ignore it
 ('SO-5004', 1, 'PNL-10',    60,  9000.00),
 ('SO-5005', 1, 'VEST-100',  15,  6300.00);

/* Note the exact duplicate for SO-5001 line 1: this is what inflates totals
   when OrderAggregates is joined directly. */
INSERT dbo.OrderAggregates (SalesId, LineNum, ItemId, AggregateId, ColorGroup, CreatedAt) VALUES
 ('SO-5001', 1, 'VEST-100', 'AGG-77', 'NAVY',  DATEADD(DAY,-19,@today)),
 ('SO-5001', 1, 'VEST-100', 'AGG-77', 'NAVY',  DATEADD(DAY,-19,@today)),
 ('SO-5001', 1, 'VEST-100', 'AGG-78', 'NAVY',  DATEADD(DAY,-18,@today)),
 ('SO-5002', 1, 'VEST-200', 'AGG-80', 'BLACK', DATEADD(DAY,-14,@today)),
 ('SO-5005', 1, 'VEST-100', 'AGG-85', 'BLACK', DATEADD(DAY,-7,@today));

INSERT dbo.Shipments (SalesId, LineNum, ShipDate, QtyShipped) VALUES
 ('SO-5001', 1, DATEADD(DAY,-4,@today), 40),   -- early
 ('SO-5001', 2, DATEADD(DAY,-4,@today), 40),
 ('SO-5002', 1, DATEADD(DAY,-1,@today), 25),   -- yesterday, on time
 ('SO-5004', 1, DATEADD(DAY, 0,@today), 60),   -- late by 2 days
 ('SO-5005', 1, DATEADD(DAY,-1,@today), 10),   -- partial, yesterday
 ('SO-5005', 1, DATEADD(DAY, 0,@today),  5);   -- balance, one day late
GO
