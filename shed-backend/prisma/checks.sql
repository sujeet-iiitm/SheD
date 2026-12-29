-- Rules Prisma cannot express; setup.sh turns this into a migration
ALTER TABLE "ItemVariant" ADD CONSTRAINT "variant_price_positive" CHECK ("pricePaise" > 0);
ALTER TABLE "OrderItem" ADD CONSTRAINT "order_item_qty_positive" CHECK ("quantity" > 0);
ALTER TABLE "Vendor" ADD CONSTRAINT "vendor_commission_range" CHECK ("commissionBps" BETWEEN 0 AND 10000);
ALTER TABLE "PlatformSetting" ADD CONSTRAINT "single_settings_row" CHECK ("id" = 1);
