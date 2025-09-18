/*************************************************************
 E-COMMERCE STORE DATABASE
 - DROP if exists, CREATE database, CREATE TABLEs, FK constraints
 - Engine: InnoDB, Charset: utf8mb4
**************************************************************/

DROP DATABASE IF EXISTS ecommerce_store;
CREATE DATABASE ecommerce_store
    CHARACTER SET = 'utf8mb4'
    COLLATE = 'utf8mb4_unicode_ci';

USE ecommerce_store;

-- ------------------------------------------------------------
-- Customers: stores customer accounts (1 customer can have many addresses, orders)
-- ------------------------------------------------------------
CREATE TABLE Customers (
    CustomerID    INT AUTO_INCREMENT PRIMARY KEY,
    FirstName     VARCHAR(100) NOT NULL,
    LastName      VARCHAR(100) NOT NULL,
    Email         VARCHAR(255) NOT NULL UNIQUE,
    Phone         VARCHAR(20),
    PasswordHash  VARCHAR(255) NOT NULL, -- store salted hash, not plaintext
    CreatedAt     TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UpdatedAt     TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- Addresses: 1 customer -> many addresses (billing/shipping)
-- ------------------------------------------------------------
CREATE TABLE Addresses (
    AddressID     INT AUTO_INCREMENT PRIMARY KEY,
    CustomerID    INT NOT NULL,
    AddressLine1  VARCHAR(255) NOT NULL,
    AddressLine2  VARCHAR(255),
    City          VARCHAR(100) NOT NULL,
    StateProv     VARCHAR(100),
    PostalCode    VARCHAR(20) NOT NULL,
    Country       VARCHAR(100) NOT NULL,
    IsDefault     TINYINT(1) DEFAULT 0,
    CreatedAt     TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (CustomerID) REFERENCES Customers(CustomerID)
        ON DELETE CASCADE
        ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- Categories: product categories (self-referential for category hierarchy)
-- ------------------------------------------------------------
CREATE TABLE Categories (
    CategoryID    INT AUTO_INCREMENT PRIMARY KEY,
    Name          VARCHAR(100) NOT NULL UNIQUE,
    Slug          VARCHAR(120) NOT NULL UNIQUE,
    ParentID      INT DEFAULT NULL,
    CreatedAt     TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (ParentID) REFERENCES Categories(CategoryID)
        ON DELETE SET NULL
        ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- Suppliers: product suppliers / vendors
-- ------------------------------------------------------------
CREATE TABLE Suppliers (
    SupplierID    INT AUTO_INCREMENT PRIMARY KEY,
    Name          VARCHAR(200) NOT NULL,
    ContactName   VARCHAR(150),
    Email         VARCHAR(255),
    Phone         VARCHAR(30),
    CreatedAt     TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- Products: catalog of items
-- ------------------------------------------------------------
CREATE TABLE Products (
    ProductID     INT AUTO_INCREMENT PRIMARY KEY,
    SKU           VARCHAR(64) NOT NULL UNIQUE,
    Name          VARCHAR(255) NOT NULL,
    Description   TEXT,
    Price         DECIMAL(10,2) NOT NULL CHECK (Price >= 0),
    StockQuantity INT NOT NULL DEFAULT 0,
    IsActive      TINYINT(1) NOT NULL DEFAULT 1,
    CreatedAt     TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UpdatedAt     TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- ProductCategories: many-to-many Products <-> Categories
-- ------------------------------------------------------------
CREATE TABLE ProductCategories (
    ProductID INT NOT NULL,
    CategoryID INT NOT NULL,
    PRIMARY KEY (ProductID, CategoryID),
    FOREIGN KEY (ProductID) REFERENCES Products(ProductID)
        ON DELETE CASCADE ON UPDATE CASCADE,
    FOREIGN KEY (CategoryID) REFERENCES Categories(CategoryID)
        ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- ProductSuppliers: many-to-many Products <-> Suppliers
-- contains supplier SKU and lead time info
-- ------------------------------------------------------------
CREATE TABLE ProductSuppliers (
    ProductID     INT NOT NULL,
    SupplierID    INT NOT NULL,
    SupplierSKU   VARCHAR(128),
    LeadTimeDays  INT DEFAULT 0,
    PRIMARY KEY (ProductID, SupplierID),
    FOREIGN KEY (ProductID) REFERENCES Products(ProductID)
        ON DELETE CASCADE ON UPDATE CASCADE,
    FOREIGN KEY (SupplierID) REFERENCES Suppliers(SupplierID)
        ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- Orders: one order per customer (one-to-many: customer -> orders)
-- ------------------------------------------------------------
CREATE TABLE Orders (
    OrderID       INT AUTO_INCREMENT PRIMARY KEY,
    CustomerID    INT NOT NULL,
    BillingAddressID INT,
    ShippingAddressID INT,
    OrderDate     TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    OrderStatus   VARCHAR(30) NOT NULL DEFAULT 'Pending', -- e.g., Pending, Paid, Shipped, Completed, Cancelled
    Subtotal      DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    ShippingFee   DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    TaxAmount     DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    TotalAmount   DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    FOREIGN KEY (CustomerID) REFERENCES Customers(CustomerID)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    FOREIGN KEY (BillingAddressID) REFERENCES Addresses(AddressID)
        ON DELETE SET NULL ON UPDATE CASCADE,
    FOREIGN KEY (ShippingAddressID) REFERENCES Addresses(AddressID)
        ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- OrderItems: many-to-many Orders <-> Products with quantity and price (composite PK)
-- (This is the junction table between Orders and Products)
-- ------------------------------------------------------------
CREATE TABLE OrderItems (
    OrderID       INT NOT NULL,
    ProductID     INT NOT NULL,
    Quantity      INT NOT NULL CHECK (Quantity > 0),
    UnitPrice     DECIMAL(10,2) NOT NULL CHECK (UnitPrice >= 0),
    LineTotal     DECIMAL(10,2) GENERATED ALWAYS AS (Quantity * UnitPrice) STORED,
    PRIMARY KEY (OrderID, ProductID),
    FOREIGN KEY (OrderID) REFERENCES Orders(OrderID)
        ON DELETE CASCADE ON UPDATE CASCADE,
    FOREIGN KEY (ProductID) REFERENCES Products(ProductID)
        ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- Payments: record payment attempts / transactions (1 order -> many payments possible)
-- ------------------------------------------------------------
CREATE TABLE Payments (
    PaymentID     INT AUTO_INCREMENT PRIMARY KEY,
    OrderID       INT NOT NULL,
    PaidAt        TIMESTAMP,
    Amount        DECIMAL(10,2) NOT NULL CHECK (Amount >= 0),
    PaymentMethod VARCHAR(50) NOT NULL, -- e.g., 'card', 'paypal'
    PaymentStatus VARCHAR(30) NOT NULL, -- e.g., 'Pending', 'Completed', 'Failed', 'Refunded'
    TransactionRef VARCHAR(255),
    CreatedAt     TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (OrderID) REFERENCES Orders(OrderID)
        ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- Reviews: customers leave reviews for products (1 customer -> many reviews; 1 product -> many reviews)
-- ------------------------------------------------------------
CREATE TABLE Reviews (
    ReviewID      INT AUTO_INCREMENT PRIMARY KEY,
    ProductID     INT NOT NULL,
    CustomerID    INT NOT NULL,
    Rating        TINYINT NOT NULL CHECK (Rating BETWEEN 1 AND 5),
    Title         VARCHAR(255),
    Body          TEXT,
    CreatedAt     TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uq_product_customer (ProductID, CustomerID),
    FOREIGN KEY (ProductID) REFERENCES Products(ProductID)
        ON DELETE CASCADE ON UPDATE CASCADE,
    FOREIGN KEY (CustomerID) REFERENCES Customers(CustomerID)
        ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- InventoryAdjustments: track stock changes (audit trail)
-- ------------------------------------------------------------
CREATE TABLE InventoryAdjustments (
    AdjustmentID  INT AUTO_INCREMENT PRIMARY KEY,
    ProductID     INT NOT NULL,
    ChangeQty     INT NOT NULL, -- positive or negative
    Reason        VARCHAR(255),
    CreatedAt     TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (ProductID) REFERENCES Products(ProductID)
        ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- Indexes and extra constraints (examples)
-- ------------------------------------------------------------
CREATE INDEX idx_products_name ON Products(Name(100));
CREATE INDEX idx_orders_customer ON Orders(CustomerID);
CREATE INDEX idx_order_items_product ON OrderItems(ProductID);

-- ------------------------------------------------------------
-- Optional: trigger to maintain Products.StockQuantity when InventoryAdjustments inserted
-- (A simple trigger example - safe for demonstration; in production consider transactions/locking)
-- ------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_adjust_stock;
DELIMITER $$
CREATE TRIGGER trg_adjust_stock
AFTER INSERT ON InventoryAdjustments
FOR EACH ROW
BEGIN
    UPDATE Products
    SET StockQuantity = GREATEST(0, StockQuantity + NEW.ChangeQty)
    WHERE ProductID = NEW.ProductID;
END$$
DELIMITER ;

-- ------------------------------------------------------------
-- End of schema
-- ------------------------------------------------------------
