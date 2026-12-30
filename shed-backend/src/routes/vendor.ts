import { z } from "zod";
import { assignRider } from "../domain/dispatch.js";
import { loadOrderView, moveOrder, orderInclude, orderView } from "../domain/orders.js";
import type { Category, OrderStatus, User, Vendor } from "../generated/prisma/client.js";
import type { MenuItemGetPayload, MenuItemInclude } from "../generated/prisma/models.js";
import { ApiError } from "../http/errors.js";
import { parse, text } from "../http/validate.js";
import { type IdParams, ok, type RouteDeps } from "./deps.js";

export const productInclude = {
  category: { select: { name: true } },
  variants: { where: { isDeleted: false }, orderBy: { pricePaise: "asc" } },
} satisfies MenuItemInclude;

export const productView = (p: MenuItemGetPayload<{ include: typeof productInclude }>) => ({
  id: p.id,
  vendorId: p.vendorId,
  categoryId: p.categoryId,
  categoryName: p.category.name,
  name: p.name,
  description: p.description,
  isVeg: p.isVeg,
  inStock: p.inStock,
  variants: p.variants.map((v) => ({ id: v.id, label: v.label, pricePaise: v.pricePaise, inStock: v.inStock })),
});

/** The full shop record, for its owner and the admin. */
export const vendorView = (v: Vendor) => ({
  id: v.id,
  ownerId: v.ownerId,
  type: v.type,
  name: v.name,
  tagline: v.tagline,
  address: v.address,
  contactPhone: v.contactPhone,
  lat: v.lat,
  lng: v.lng,
  fssaiNo: v.fssaiNo,
  commissionBps: v.commissionBps,
  prepTimeMins: v.prepTimeMins,
  isOpen: v.isOpen,
  isActive: v.isActive,
});

const categoryView = (c: Category) => ({ id: c.id, vendorId: c.vendorId, name: c.name, sortOrder: c.sortOrder });

const openBody = z.object({ isOpen: z.boolean() });
const categoryBody = z.object({ name: text("Category name", 1, 50) });
const itemBody = z.object({
  categoryId: z.string().min(1),
  name: text("Item name", 1, 80),
  description: z.string().trim().max(500, "Description must be 500 characters or fewer").default(""),
  isVeg: z.boolean().nullish(),
  inStock: z.boolean().default(true),
});
// Separate from itemBody.partial(), which would fill in the defaults and overwrite saved values.
const itemPatch = z.object({
  categoryId: z.string().min(1).optional(),
  name: text("Item name", 1, 80).optional(),
  description: z.string().trim().max(500, "Description must be 500 characters or fewer").optional(),
  isVeg: z.boolean().nullish(),
  inStock: z.boolean().optional(),
});
const pricePaise = z.number().int().min(1, "Price must be greater than ₹0").max(10_000_000, "Price is too high");
const variantBody = z.object({
  label: text("Variant label", 1, 40),
  pricePaise,
  inStock: z.boolean().default(true),
});
// A new item may bring its first price, so both are saved together.
const newItemBody = itemBody.extend({ variant: variantBody.optional() });
const variantPatch = z.object({
  label: text("Variant label", 1, 40).optional(),
  pricePaise: pricePaise.optional(),
  inStock: z.boolean().optional(),
});
const statusBody = z.object({
  status: z.enum(["ACCEPTED", "REJECTED", "PREPARING", "READY", "CANCELLED"]),
  reason: z.string().trim().max(200).default(""),
}).refine((b) => b.status !== "CANCELLED" || b.reason.length >= 3, "Please tell the customer why you are cancelling");

const PREVIOUS: Record<z.output<typeof statusBody>["status"], OrderStatus[]> = {
  ACCEPTED: ["PENDING"],
  REJECTED: ["PENDING"],
  PREPARING: ["ACCEPTED"],
  READY: ["PREPARING"],
  CANCELLED: ["ACCEPTED", "PREPARING", "READY"], // e.g. an item ran out; not after pickup
};

export function vendorRoutes({ app, prisma, notifier, guard }: RouteDeps) {
  const vendorOnly = { preHandler: guard("VENDOR") };

  // Every route below works on the caller's own shop; the app never chooses the shop ID.
  const myShop = async (user: User): Promise<Vendor> => {
    const shop = await prisma.vendor.findFirst({ where: { ownerId: user.id }, orderBy: { createdAt: "asc" } });
    if (!shop) throw new ApiError(404, "NOT_FOUND", "No shop is linked to this vendor account.");
    return shop;
  };
  const requireCategory = async (id: string, vendorId: string) => {
    if (!(await prisma.category.findFirst({ where: { id, vendorId } }))) {
      throw new ApiError(404, "NOT_FOUND", "Category not found for this shop.");
    }
  };
  const loadItem = async (id: string, vendorId: string) => {
    const item = await prisma.menuItem.findFirst({ where: { id, vendorId, isDeleted: false }, include: productInclude });
    if (!item) throw new ApiError(404, "NOT_FOUND", "Menu item not found.");
    return item;
  };

  app.get("/v1/vendor/me", vendorOnly, async (req) => ok(vendorView(await myShop(req.user))));

  app.patch("/v1/vendor/me/status", vendorOnly, async (req) => {
    const { isOpen } = parse(openBody, req.body);
    const shop = await myShop(req.user);
    if (isOpen && !shop.isActive) {
      throw new ApiError(403, "SHOP_DISABLED", "This shop has been switched off by SheD. Please contact support.");
    }
    return ok(vendorView(await prisma.vendor.update({ where: { id: shop.id }, data: { isOpen } })));
  });

  app.get("/v1/vendor/categories", vendorOnly, async (req) => {
    const shop = await myShop(req.user);
    const rows = await prisma.category.findMany({ where: { vendorId: shop.id }, orderBy: { sortOrder: "asc" } });
    return ok(rows.map(categoryView));
  });

  app.post("/v1/vendor/categories", vendorOnly, async (req) => {
    const { name } = parse(categoryBody, req.body);
    const shop = await myShop(req.user);
    const duplicate = () => new ApiError(409, "DUPLICATE_CATEGORY", "A category with that name already exists.");
    const same = { vendorId: shop.id, name: { equals: name, mode: "insensitive" as const } };
    if (await prisma.category.findFirst({ where: same })) throw duplicate();
    const sortOrder = (await prisma.category.count({ where: { vendorId: shop.id } })) + 1;
    try {
      return ok(categoryView(await prisma.category.create({ data: { vendorId: shop.id, name, sortOrder } })));
    } catch (err) {
      throw (err as { code?: string }).code === "P2002" ? duplicate() : err;
    }
  });

  app.post("/v1/vendor/items", vendorOnly, async (req) => {
    const { variant, ...body } = parse(newItemBody, req.body);
    const shop = await myShop(req.user);
    await requireCategory(body.categoryId, shop.id);
    if (shop.type === "FOOD" && body.isVeg == null) {
      throw new ApiError(400, "VEG_REQUIRED", "Please mark this dish as veg or non-veg.");
    }
    const item = await prisma.menuItem.create({
      data: {
        ...body,
        vendorId: shop.id,
        isVeg: shop.type === "FOOD" ? body.isVeg! : null,
        ...(variant && { variants: { create: variant } }),
      },
      include: productInclude,
    });
    return ok(productView(item));
  });

  app.patch<IdParams>("/v1/vendor/items/:id", vendorOnly, async (req) => {
    const { isVeg, ...body } = parse(itemPatch, req.body);
    const shop = await myShop(req.user);
    await loadItem(req.params.id, shop.id);
    if (body.categoryId) await requireCategory(body.categoryId, shop.id);
    const item = await prisma.menuItem.update({
      where: { id: req.params.id },
      data: { ...body, ...(shop.type === "FOOD" && isVeg != null && { isVeg }) },
      include: productInclude,
    });
    return ok(productView(item));
  });

  app.post<IdParams>("/v1/vendor/items/:id/variants", vendorOnly, async (req) => {
    const body = parse(variantBody, req.body);
    const shop = await myShop(req.user);
    const item = await loadItem(req.params.id, shop.id);
    await prisma.itemVariant.create({ data: { ...body, itemId: item.id } });
    return ok(productView(await loadItem(item.id, shop.id)));
  });

  app.patch<{ Params: { id: string; variantId: string } }>(
    "/v1/vendor/items/:id/variants/:variantId",
    vendorOnly,
    async (req) => {
      const body = parse(variantPatch, req.body);
      const shop = await myShop(req.user);
      const item = await loadItem(req.params.id, shop.id);
      const updated = await prisma.itemVariant.updateMany({
        where: { id: req.params.variantId, itemId: item.id, isDeleted: false },
        data: body,
      });
      if (updated.count === 0) throw new ApiError(404, "NOT_FOUND", "Variant not found.");
      return ok(productView(await loadItem(item.id, shop.id)));
    },
  );

  app.get("/v1/vendor/orders", vendorOnly, async (req) => {
    const shop = await myShop(req.user);
    const orders = await prisma.order.findMany({
      where: { vendorId: shop.id },
      include: orderInclude,
      orderBy: { createdAt: "desc" },
      take: 200,
    });
    return ok(orders.map((o) => orderView(o, "VENDOR")));
  });

  app.post<IdParams>("/v1/vendor/orders/:id/status", vendorOnly, async (req) => {
    const body = parse(statusBody, req.body);
    const shop = await myShop(req.user);
    const scope = { id: req.params.id, vendorId: shop.id };
    const note = body.reason || (body.status === "REJECTED" ? "Rejected by shop" : "Updated by shop");
    await prisma.$transaction((tx) =>
      moveOrder(tx, {
        scope,
        from: PREVIOUS[body.status],
        to: body.status,
        actorId: req.user.id,
        note,
        data: {
          ...((body.status === "REJECTED" || body.status === "CANCELLED") && { cancelReason: note }),
          ...(body.status === "ACCEPTED" && { acceptedAt: new Date() }),
        },
      }),
    );
    notifier.order(scope.id, body.status, req.user.id);
    if (body.status === "ACCEPTED") {
      try {
        if (await assignRider(prisma, scope.id)) notifier.order(scope.id, "ASSIGNED");
      } catch (err) {
        req.log.error(err); // the order is already accepted; the background sweep tries again
      }
    }
    return ok(await loadOrderView(prisma, scope, "VENDOR"));
  });
}
