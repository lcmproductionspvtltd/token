-- Business owners can hide service prices from customers (booking pages, the BQuee app and token pages).
-- Owners and staff still see every price. Prices are left out of what customers are sent, not just hidden.

ALTER TABLE salons ADD COLUMN IF NOT EXISTS hide_prices boolean NOT NULL DEFAULT false;
