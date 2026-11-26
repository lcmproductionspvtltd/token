-- The owner's switch (Business profile › Prices): can staff and the owner change a service's price on a
-- booked token? On unless the owner turns it off; when off, the edit icon isn't shown and the server refuses.

ALTER TABLE salons ADD COLUMN IF NOT EXISTS token_price_edit boolean NOT NULL DEFAULT true;
