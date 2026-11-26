-- Staff and owners can change the price of one service on one token (up or down) – not a discount,
-- just this customer's price. price stays the price that counts (totals, revenue); list_price keeps
-- the price the service had when it was put on the token (set the first time the price is changed),
-- and price_changed_by names who changed it. Other tokens and the service's own price don't change.

ALTER TABLE token_items ADD COLUMN IF NOT EXISTS list_price numeric(10, 2);
ALTER TABLE token_items ADD COLUMN IF NOT EXISTS price_changed_by text NOT NULL DEFAULT '';
