# Entity Relationship Diagram (ERD) — Catat Laris

Diagram di bawah memetakan seluruh relasi antar 20 tabel utama PRD v1.1 dan 3 tabel pendukung (`payment_methods`, `other_incomes`, `feedback_drafts`).

```mermaid
erDiagram
    categories ||--o{ products : "has many"
    products ||--o{ product_variants : "has many"
    products ||--o{ product_modifiers : "linked via"
    modifier_groups ||--o{ product_modifiers : "linked via"
    modifier_groups ||--o{ modifier_group_items : "contains"
    products ||--o{ stock_movements : "tracks"
    product_variants ||--o{ stock_movements : "optional variant stock"

    sales ||--|{ sale_items : "contains"
    sale_items ||--o{ sale_item_modifiers : "has snapshots"
    products ||--o{ sale_items : "optional ref (snapshot)"
    product_variants ||--o{ sale_items : "optional ref (snapshot)"
    modifier_group_items ||--o{ sale_item_modifiers : "optional ref (snapshot)"

    sales ||--o{ payments : "paid via (1..N)"
    payment_methods ||--o{ payments : "optional ref"

    sales ||--o{ refunds : "adjusted/refunded by"
    refunds ||--o{ refund_items : "contains"
    sale_items ||--o{ refund_items : "references"

    expense_categories ||--o{ expenses : "categorizes"

    categories {
        text id PK
        text name
        int sort_order
        bool is_active
    }

    products {
        text id PK
        text category_id FK
        text name
        int selling_price
        int cost_price "NULLABLE"
        bool track_stock
        int current_stock
        int min_stock
        bool is_active
    }

    product_variants {
        text id PK
        text product_id FK
        text name
        int selling_price
        int cost_price "NULLABLE"
        bool is_active
    }

    modifier_groups {
        text id PK
        text name
        bool is_required
        int min_selection
        int max_selection
    }

    modifier_group_items {
        text id PK
        text modifier_group_id FK
        text name
        int price_delta
        int cost_delta "NULLABLE"
    }

    product_modifiers {
        text id PK
        text product_id FK
        text modifier_group_id FK
    }

    sales {
        text id PK
        text invoice_number UK
        int sale_date
        text order_type
        int subtotal
        int discount_amount
        int additional_fee
        int total_amount
        int paid_amount
        int refunded_sales_amount
        int refunded_cash_amount
        int remaining_balance
        text payment_status
        text sale_status
    }

    sale_items {
        text id PK
        text sale_id FK
        text product_id FK
        text variant_id FK
        text product_name_snapshot
        int unit_price
        int unit_cost "NULLABLE"
        int quantity
        int refunded_quantity
        int discount_amount
        int subtotal
    }

    sale_item_modifiers {
        text id PK
        text sale_item_id FK
        text modifier_item_id FK
        text modifier_name_snapshot
        int price_delta
        int cost_delta "NULLABLE"
        int quantity
    }

    payment_methods {
        text id PK
        text name
        text type
        bool is_default
        bool is_active
    }

    payments {
        text id PK
        text sale_id FK
        text payment_method_id FK
        text payment_method_name
        int amount
        int tendered_amount
        int change_amount
        int payment_date
        bool is_initial_payment
    }

    refunds {
        text id PK
        text sale_id FK
        text refund_number UK
        text refund_type
        int sales_adjustment_amount
        int cash_refund_amount
        text refund_method
        text reason
        int refund_date
    }

    refund_items {
        text id PK
        text refund_id FK
        text sale_item_id FK
        int quantity
        int amount
        int unit_cost_snapshot "NULLABLE"
        bool restock_item
        text item_condition
    }

    expense_categories {
        text id PK
        text name
        bool is_system
    }

    expenses {
        text id PK
        text expense_category_id FK
        text title
        int amount
        int expense_date
    }

    stock_movements {
        text id PK
        text product_id FK
        text variant_id FK
        text movement_type
        int quantity_change
        int previous_stock
        int new_stock
        text reference_id
    }
```

### Tabel Mandiri (Konfigurasi, Simulasi, & Operasional Pendukung)

| Tabel | Sifat Relasi | Fungsi |
|---|---|---|
| `store_profile` | Singleton | Identitas toko & footer struk |
| `inventory_settings` | Singleton | Kebijakan stok minimum & stok negatif |
| `app_settings` | Key-Value | Pengaturan UI, auto-lock, auto-backup (non-PIN) |
| `profit_calculations` | Standalone | Riwayat simulasi Kalkulator Laba |
| `backup_history` | Standalone | Log riwayat backup & restore |
| `other_incomes` | Standalone | Pemasukan operasional di luar POS |
| `feedback_drafts` | Standalone | Draf lokal & status pengiriman Kritik & Saran |
